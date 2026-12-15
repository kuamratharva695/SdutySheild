import 'dart:async';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../core/config/app_config.dart';
import '../core/data/repository.dart';
import '../core/network/api_service.dart';

enum PaymentGateway { cashfree, playBilling }

/// Opens the Cashfree checkout page (WebView) and returns {'status': 'success'|'failure'}.
/// [checkoutUrl] is served by our backend, [returnUrl] is where Cashfree sends the user after paying.
typedef CashfreeLauncher = Future<Map<String, dynamic>?> Function(String checkoutUrl, String returnUrl);

abstract class PaymentProvider {
  final Repository repo;
  PaymentProvider(this.repo);
  Future<Map<String, dynamic>> createOrder(String plan, {String? phone}) => repo.createOrder(plan, gateway: 'play');
  Future<Map<String, dynamic>> checkout(Map<String, dynamic> order);
  Future<Map<String, dynamic>> verifyPayment(Map<String, dynamic> paymentData) => repo.verifyPayment({
        'paymentId': paymentData['paymentId'],
        'orderId': paymentData['orderId'],
        'signature': paymentData['signature'] ?? '',
        'plan': paymentData['plan'],
      });
  Future<Map<String, dynamic>> getProStatus() => repo.subscriptionStatus();
}

class CashfreeProvider extends PaymentProvider {
  final CashfreeLauncher? launcher;
  CashfreeProvider(super.repo, this.launcher);

  @override
  Future<Map<String, dynamic>> createOrder(String plan, {String? phone}) => repo.createOrder(plan, gateway: 'cashfree', phone: phone);

  @override
  Future<Map<String, dynamic>> checkout(Map<String, dynamic> order) async {
    final base = {'txnid': order['txnid'], 'amount': '${order['amount']}', 'plan': order['plan'], 'orderId': order['orderId']};
    if (USE_MOCK_API) {
      return {'status': 'success', ...base, 'paymentId': 'mock_cashfree_${DateTime.now().millisecondsSinceEpoch}', 'signature': 'mock_signature'};
    }
    // The order is created by the BACKEND with the Cashfree secret key; the app only opens the checkout page.
    final cf = order['cashfree'] as Map?;
    if (cf == null) throw ApiException('Backend did not return a Cashfree order');
    if (launcher == null) throw ApiException('Payment screen not available');
    final r = await launcher!('${cf['checkoutUrl']}', '${cf['returnUrl']}');
    if (r == null || r['status'] != 'success') throw ApiException('Payment cancelled or failed');
    // paymentId = txnid (the Cashfree order id); the backend asks Cashfree if it is really PAID before enabling PRO.
    return {'status': 'success', ...base, 'paymentId': '${order['txnid']}', 'signature': ''};
  }
}

class PlayBillingProvider extends PaymentProvider {
  PlayBillingProvider(super.repo);

  @override
  Future<Map<String, dynamic>> checkout(Map<String, dynamic> order) async {
    final base = {'txnid': order['txnid'], 'amount': '${order['amount']}', 'plan': order['plan'], 'orderId': order['orderId']};
    if (USE_MOCK_API) {
      return {'status': 'success', ...base, 'paymentId': 'mock_play_${DateTime.now().millisecondsSinceEpoch}', 'signature': 'mock_signature'};
    }
    final iap = InAppPurchase.instance;
    if (!await iap.isAvailable()) throw ApiException('Google Play Billing not available on this device');
    final pid = 'studylock_${order['plan']}';
    final resp = await iap.queryProductDetails({pid});
    if (resp.productDetails.isEmpty) throw ApiException('Product "$pid" not found in Play Console');
    final c = Completer<Map<String, dynamic>>();
    final sub = iap.purchaseStream.listen((list) async {
      for (final p in list) {
        if (p.productID != pid) continue;
        if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
          if (p.pendingCompletePurchase) await iap.completePurchase(p);
          if (!c.isCompleted) c.complete({'status': 'success', ...base, 'paymentId': p.purchaseID ?? pid, 'signature': p.verificationData.serverVerificationData});
        } else if (p.status == PurchaseStatus.error || p.status == PurchaseStatus.canceled) {
          if (!c.isCompleted) c.completeError(ApiException('Purchase cancelled or failed'));
        }
      }
    });
    try {
      await iap.buyConsumable(purchaseParam: PurchaseParam(productDetails: resp.productDetails.first));
      return await c.future.timeout(const Duration(minutes: 5));
    } finally {
      await sub.cancel();
    }
  }
}

/// UI talks ONLY to this class.
class PaymentService {
  final Repository repo;
  PaymentService(this.repo);

  Future<Map<String, dynamic>> pay(String plan, PaymentGateway g, {CashfreeLauncher? launcher, String? phone}) async {
    final PaymentProvider p = g == PaymentGateway.cashfree ? CashfreeProvider(repo, launcher) : PlayBillingProvider(repo);
    final order = await p.createOrder(plan, phone: phone);
    final data = await p.checkout(order);
    if (data['status'] != 'success') throw ApiException('Payment failed');
    return p.verifyPayment(data);
  }

  Future<Map<String, dynamic>> getProStatus() => repo.subscriptionStatus();

  Future<Map<String, dynamic>> restore() async {
    if (!USE_MOCK_API) {
      try {
        await InAppPurchase.instance.restorePurchases();
      } catch (_) {}
    }
    return getProStatus();
  }
}
