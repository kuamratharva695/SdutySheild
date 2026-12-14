import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../core/config/app_config.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/payment_service.dart';

// 14 PRO: Rs.1 for 1 month, NO auto-pay
class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key});
  @override
  ConsumerState<PaywallScreen> createState() => _Pw();
}

class _Pw extends ConsumerState<PaywallScreen> {
  PaymentGateway _gw = PaymentGateway.payu;
  bool _busy = false;

  Future<String?> _askPhone() async {
    final prefs = ref.read(prefsProvider);
    final c = TextEditingController(text: prefs.getString('phone') ?? '');
    final v = await showDialog<String>(context: context, builder: (d) => AlertDialog(title: const Text('Mobile number'), content: TextField(controller: c, keyboardType: TextInputType.phone, maxLength: 10, decoration: const InputDecoration(hintText: '10-digit mobile (required by PayU)')), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Continue'))]));
    if (v == null) return null;
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(v)) {
      if (mounted) toast(context, 'Enter a valid 10-digit Indian mobile number');
      return null;
    }
    await prefs.setString('phone', v);
    return v;
  }

  Future<void> _pay() async {
    String? phone;
    if (_gw == PaymentGateway.payu && !USE_MOCK_API) {
      phone = await _askPhone();
      if (phone == null) return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(paymentProvider).pay(kProPlan['id'] as String, _gw, phone: phone, launcher: (action, fields) => Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => PayUCheckoutPage(action: action, fields: fields))));
      ref.invalidate(subscriptionProvider);
      if (mounted) {
        toast(context, 'Study Shield PRO is active for 1 month. No auto-pay.');
        context.go('/home');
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
      body: AppBg(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(8, 4, 16, 0), child: Row(children: [
          IconButton(tooltip: 'Close', onPressed: () => context.go('/home'), icon: const Icon(Icons.close)),
          const Spacer(),
          ActionChip(label: const Text('Need help?'), backgroundColor: const Color(0xFF17211A), side: BorderSide.none, onPressed: () => showDialog(context: context, builder: (d) => AlertDialog(title: const Text('Need help?'), content: const Text('Study Shield PRO costs Rs.1 for 1 month. It is a one-time payment: no auto-pay and no auto-renew is ever set. You can pay with GPay (UPI) or Google Play, or ask a parent to pay.'), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))]))),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 20), children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Text('Study Shield', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700)), const SizedBox(width: 8), Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3), decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(14)), child: const Text('PRO', style: TextStyle(color: Color(0xFF2B2200), fontWeight: FontWeight.w800, fontSize: 18)))]),
          const Text('Start your PRO for', textAlign: TextAlign.center, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600)),
          Text('₹1', textAlign: TextAlign.center, style: TextStyle(fontSize: 118, height: 1.05, fontWeight: FontWeight.w800, color: C.gold, shadows: [Shadow(color: C.gold.withOpacity(.5), blurRadius: 30)])),
          const Text('Only ₹1 for 1 Month', textAlign: TextAlign.center, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          Container(padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8), decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(30), boxShadow: [BoxShadow(color: C.green.withOpacity(.6), blurRadius: 30)]), child: const Text("DON'T AUTO PAY SET -\nNo Auto-Pay, No Auto Renew", textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF052008), fontSize: 18, fontWeight: FontWeight.w800, height: 1.2))),
          const SizedBox(height: 10),
          const Text('After that you can choose to continue', textAlign: TextAlign.center, style: TextStyle(fontSize: 14)),
          const SizedBox(height: 8),
          Center(child: Chip(avatar: const Icon(Icons.shield_outlined, size: 16, color: C.muted), label: const Text('Cancel Anytime', style: TextStyle(color: C.muted)), backgroundColor: const Color(0xFF1A2A1E), side: BorderSide.none)),
          if (t != null) Container(margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFF0F1A12), borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.transparent)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [CircleAvatar(backgroundColor: const Color(0xFF7A5A4A), child: Text(t['name']![0])), const SizedBox(width: 12), Expanded(child: Text(t['name']!, style: const TextStyle(fontWeight: FontWeight.w700))), const Text('★★★★★', style: TextStyle(color: C.gold, letterSpacing: 2))]),
            const SizedBox(height: 10),
            Text(t['text']!, style: const TextStyle(color: C.muted, height: 1.35)),
          ])),
          const SizedBox(height: 16),
        ])),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
          decoration: const BoxDecoration(color: Color(0xFF161716), borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              InkWell(onTap: () => showModalBottomSheet(context: context, backgroundColor: const Color(0xFF161716), builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
                ListTile(title: const Text('GPay / UPI (PayU)'), trailing: _gw == PaymentGateway.payu ? const Icon(Icons.check, color: C.green) : null, onTap: () { setState(() => _gw = PaymentGateway.payu); Navigator.pop(c); }),
                ListTile(title: const Text('Google Play'), trailing: _gw == PaymentGateway.playBilling ? const Icon(Icons.check, color: C.green) : null, onTap: () { setState(() => _gw = PaymentGateway.playBilling); Navigator.pop(c); }),
              ])), child: Padding(padding: const EdgeInsets.all(4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Pay Using ▾', style: TextStyle(fontSize: 13, color: Color(0xFFAAAAAA))), Text(_gw == PaymentGateway.payu ? 'GPay' : 'Google Play', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))]))),
              const SizedBox(width: 16),
              Expanded(child: SizedBox(height: 54, child: FilledButton(onPressed: _busy ? null : _pay, style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black), child: Text(_busy ? 'Please wait...' : 'Try for ₹1', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))))),
            ]),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, height: 48, child: OutlinedButton(onPressed: () => Share.share('Please pay Rs.1 so I can start Study Shield PRO for 1 month (no auto-pay, no auto renew). It helps me focus on my studies.'), style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF555555)), shape: const StadiumBorder()), child: const Text('Ask Parent to Pay'))),
          ]),
        ),
      ])),
    );
  }
}

class PayUCheckoutPage extends StatefulWidget {
  final String action;
  final Map<String, String> fields;
  const PayUCheckoutPage({super.key, required this.action, required this.fields});
  @override
  State<PayUCheckoutPage> createState() => _Pc();
}

class _Pc extends State<PayUCheckoutPage> {
  late final WebViewController _c;
  @override
  void initState() {
    super.initState();
    final inputs = widget.fields.entries.map((e) => '<input type="hidden" name="${e.key}" value="${const HtmlEscape().convert(e.value)}">').join();
    final html = '<html><body onload="document.forms[0].submit()"><p>Redirecting to PayU...</p><form method="post" action="${widget.action}">$inputs</form></body></html>';
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(onNavigationRequest: (r) {
        if (r.url.startsWith(widget.fields['surl'] ?? '__none__')) {
          Navigator.pop(context, {'status': 'success'});
          return NavigationDecision.prevent;
        }
        if (r.url.startsWith(widget.fields['furl'] ?? '__none__')) {
          Navigator.pop(context, {'status': 'failure'});
          return NavigationDecision.prevent;
        }
        return NavigationDecision.navigate;
      }))
      ..loadHtmlString(html);
  }

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('PayU Checkout')), body: WebViewWidget(controller: _c));
}
