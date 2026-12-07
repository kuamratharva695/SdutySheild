import 'dart:async';
import 'dart:convert';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../core/config/app_config.dart';
import '../core/data/repository.dart';
import '../core/network/api_service.dart';

enum PaymentGateway { payu, playBilling }

/// Opens PayU hosted checkout (WebView) and returns {'status': 'success'|'failure'}.
typedef PayULauncher = Future<Map<String, dynamic>?> Function(String action, Map<String, String> fields);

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

class PayUProvider extends PaymentProvider {
  final PayULauncher? launcher;
  PayUProvider(super.repo, this.launcher);

  @override
  Future<Map<String, dynamic>> createOrder(String plan, {String? phone}) => repo.createOrder(plan, gateway: 'payu', phone: phone);

  @override
  Future<Map<String, dynamic>> checkout(Map<String, dynamic> order) async {
    final base = {'txnid': order['txnid'], 'amount': '${order['amount']}', 'plan': order['plan'], 'orderId': order['orderId']};
    if (USE_MOCK_API) {
      return {'status': 'success', ...base, 'paymentId': 'mock_payu_${DateTime.now().millisecondsSinceEpoch}', 'signature': 'mock_signature'};
    }
    // The signed request (incl. SHA512 hash) is created by the BACKEND; the salt never touches the app.
    final payu = order['payu'] as Map?;
    if (payu == null) throw ApiException('Backend did not return PayU request');
    final fields = Map<String, String>.from((payu['fields'] as Map).map((k, v) => MapEntry('$k', '$v')));
    if (launcher == null) throw ApiException('PayU checkout UI not available');
    final r = await launcher!('${payu['action']}', fields);
    if (r == null || r['status'] != 'success') throw ApiException('Payment cancelled or failed');
    // paymentId = txnid; the backend confirms the transaction with PayU before enabling PRO.
    return {'status': 'success', ...base, 'paymentId': '${order['txnid']}', 'signature': fields['hash'] ?? ''};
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

  Future<Map<String, dynamic>> pay(String plan, PaymentGateway g, {PayULauncher? launcher, String? phone}) async {
    final PaymentProvider p = g == PaymentGateway.payu ? PayUProvider(repo, launcher) : PlayBillingProvider(repo);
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
