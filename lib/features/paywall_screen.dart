import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../core/config/app_config.dart';
import '../core/providers.dart';
import '../services/blocker_service.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/payment_service.dart';

// 14 PRO: Rs.1 for 1 month, NO auto-pay
class PaywallScreen extends ConsumerStatefulWidget {
  /// true when opened from the gift/onboarding flow: after pay / redeem / close the user picks the apps to block first.
  final bool onboarding;
  const PaywallScreen({super.key, this.onboarding = false});
  @override
  ConsumerState<PaywallScreen> createState() => _Pw();
}

class _Pw extends ConsumerState<PaywallScreen> {
  PaymentGateway _gw = PaymentGateway.cashfree;
  bool _busy = false;
  String get _after => widget.onboarding ? '/pickapps' : '/home';

  Future<void> _pay() async {
    // No mobile-number question: the payment screen opens straight away.
    const String? phone = null;
    setState(() => _busy = true);
    try {
      await ref.read(paymentProvider).pay(kProPlan['id'] as String, _gw, phone: phone, launcher: (checkoutUrl, returnUrl) => Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => CashfreeCheckoutPage(checkoutUrl: checkoutUrl, returnUrl: returnUrl))));
      ref.invalidate(subscriptionProvider);
      if (mounted) {
        toast(context, 'Study Shield PRO is active for 1 month. No auto-pay.');
        context.go(_after);
      }
    } catch (e) {
      if (mounted) toast(context, e.toString().contains('verification failed') ? 'Payment was not completed. If money was cut, it will be added to PRO within a few minutes.' : e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Redeem code: the server checks it and turns PRO on.
  Future<void> _redeem() async {
    final c = TextEditingController();
    final code = await showDialog<String>(context: context, builder: (d) => AlertDialog(
      backgroundColor: const Color(0xFF1A1B1A),
      title: const Text('Redeem code'),
      content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.characters, inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_-]')), LengthLimitingTextInputFormatter(40)], decoration: const InputDecoration(hintText: 'Enter your code')),
      actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Redeem'))],
    ));
    if (code == null || code.length < 3 || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await ref.read(repoProvider).redeemCode(code);
      ref.invalidate(subscriptionProvider);
      if (mounted) {
        toast(context, 'Code applied! Study Shield PRO is active for ${r['days']} days.');
        context.go(_after);
      }
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = kTestimonials.isEmpty ? null : kTestimonials.first;
    return Scaffold(
      body: AppBg(plain: true, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(8, 4, 16, 0), child: Row(children: [
          IconButton(tooltip: 'Close', onPressed: () => context.go(_after), icon: const Icon(Icons.close)),
          const Spacer(),
          ActionChip(label: const Text('Need help?'), backgroundColor: const Color(0xFF17211A), side: BorderSide.none, onPressed: () => showDialog(context: context, builder: (d) => AlertDialog(title: const Text('Need help?'), content: const Text('Study Shield PRO costs Rs.1 for 1 month. It is a one-time payment: no auto-pay and no auto-renew is ever set. You can pay with GPay (UPI) or Google Play, ask a parent to pay, or use a redeem code.'), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))]))),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 18), children: [
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Text('Study Shield', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)), const SizedBox(width: 10), Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3), decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(14)), child: const Text('PRO', style: TextStyle(color: Color(0xFF2B2200), fontWeight: FontWeight.w800, fontSize: 20)))]),
          const SizedBox(height: 8),
          const Text('Start your PRO for', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, color: Color(0xFFAAAAAA))),
          const SizedBox(height: 14),
          Text('₹1', textAlign: TextAlign.center, style: TextStyle(fontSize: 56, height: 1.1, fontWeight: FontWeight.w800, color: C.gold, shadows: [Shadow(color: C.gold.withValues(alpha: .35), blurRadius: 14)])),
          const SizedBox(height: 18),
          const Text('Only ₹1 for 1 Month', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          Container(padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8), decoration: BoxDecoration(color: const Color(0xFF6EE86E), borderRadius: BorderRadius.circular(40)), child: const Column(children: [
            Text("DON'T AUTO PAY SET -", textAlign: TextAlign.center, style: TextStyle(color: Colors.black, fontSize: 20, fontWeight: FontWeight.w800, height: 1.2)),
            Text('No Auto-Pay, No Auto Renew', textAlign: TextAlign.center, style: TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.w700, height: 1.2)),
          ])),
          const SizedBox(height: 14),
          const Text('After that you can choose to continue', textAlign: TextAlign.center, style: TextStyle(fontSize: 15)),
          const SizedBox(height: 10),
          Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), decoration: BoxDecoration(color: const Color(0xFF17251A), borderRadius: BorderRadius.circular(10)), child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.shield_outlined, size: 17, color: Color(0xFFA8E6A1)), SizedBox(width: 8), Text('Cancel Anytime', style: TextStyle(color: Color(0xFFA8E6A1), fontSize: 15))]))),
          if (t != null) Container(margin: const EdgeInsets.only(top: 14), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFF0F1A12), borderRadius: BorderRadius.circular(20)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [CircleAvatar(backgroundColor: const Color(0xFFA9806E), child: Text(t['name']![0].toUpperCase(), style: const TextStyle(color: Color(0xFFFFF3B0), fontWeight: FontWeight.w800, fontSize: 20))), const SizedBox(width: 12), Expanded(child: Text(t['name']!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))), const SizedBox(width: 8), const Text('★★★★★', style: TextStyle(color: C.gold, letterSpacing: 1))]),
            const SizedBox(height: 12),
            Text(t['text']!, style: const TextStyle(color: Color(0xFFA6ACA4), height: 1.35)),
          ])),
          const SizedBox(height: 16),
        ])),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              InkWell(onTap: () => showModalBottomSheet(context: context, backgroundColor: const Color(0xFF161716), builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
                ListTile(title: const Text('GPay / UPI / Card'), trailing: _gw == PaymentGateway.cashfree ? const Icon(Icons.check, color: C.green) : null, onTap: () { setState(() => _gw = PaymentGateway.cashfree); Navigator.pop(c); }),
                ListTile(title: const Text('Google Play'), trailing: _gw == PaymentGateway.playBilling ? const Icon(Icons.check, color: C.green) : null, onTap: () { setState(() => _gw = PaymentGateway.playBilling); Navigator.pop(c); }),
              ])), child: Padding(padding: const EdgeInsets.all(4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Pay Using ▾', style: TextStyle(fontSize: 13, color: Color(0xFFAAAAAA))), const SizedBox(height: 2), Text(_gw == PaymentGateway.cashfree ? 'GPay' : 'Google Play', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19))]))),
              const SizedBox(width: 16),
              Expanded(child: SizedBox(height: 56, child: FilledButton(onPressed: _busy ? null : _pay, style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black, disabledBackgroundColor: Colors.white70, disabledForegroundColor: Colors.black54), child: Text(_busy ? 'Please wait...' : 'Try for ₹1', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))))),
            ]),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, height: 50, child: OutlinedButton(onPressed: () => Share.share('Please pay Rs.1 so I can start Study Shield PRO for 1 month (no auto-pay, no auto renew). It helps me focus on my studies.'), style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF666666)), shape: const StadiumBorder()), child: const Text('Ask Parent to Pay', style: TextStyle(fontSize: 16)))),
            const SizedBox(height: 2),
            TextButton.icon(onPressed: _busy ? null : _redeem, icon: const Icon(Icons.card_giftcard, size: 19, color: C.gold), label: const Text('Redeem code', style: TextStyle(color: C.gold, fontSize: 16, fontWeight: FontWeight.w700))),
          ]),
        ),
      ])),
    );
  }
}

/// Cashfree payment page inside the app. UPI apps (GPay, PhonePe, Paytm) are opened outside the WebView.
class CashfreeCheckoutPage extends StatefulWidget {
  final String checkoutUrl, returnUrl;
  const CashfreeCheckoutPage({super.key, required this.checkoutUrl, required this.returnUrl});
  @override
  State<CashfreeCheckoutPage> createState() => _Pc();
}

class _Pc extends State<CashfreeCheckoutPage> {
  late final WebViewController _c;
  bool _loading = true, _closed = false;

  void _close(String status) {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.pop(context, {'status': status});
  }

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
        onNavigationRequest: (r) {
          final u = r.url;
          // Cashfree sends the customer back to our return page when the payment is done (paid or not)
          if (u.startsWith(widget.returnUrl) || u.contains('/cashfree/return')) {
            _close('return');
            return NavigationDecision.prevent;
          }
          final uri = Uri.tryParse(u);
          final scheme = uri?.scheme ?? '';
          if (scheme != 'http' && scheme != 'https' && scheme != 'about' && scheme != 'data' && scheme != 'javascript' && scheme.isNotEmpty) {
            Blocker.openExternal(u); // upi://, intent://, phonepe:// ... open the real app
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ))
      ..loadRequest(Uri.parse(widget.checkoutUrl));
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) _close('closed'); // the app still asks the server whether the order was paid
        },
        child: Scaffold(
          appBar: AppBar(title: const Text('Secure payment'), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => _close('closed'))),
          body: Stack(children: [WebViewWidget(controller: _c), if (_loading) const Center(child: CircularProgressIndicator())]),
        ),
      );
}
