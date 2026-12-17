import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/api/http_api.dart';

/// Phone OTP login (mock: any 6-digit OTP), styled like the tripinstays.com hero.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _S();
}

class _S extends ConsumerState<LoginScreen> {
  bool otpSent = false, busy = false;
  String? error;
  final phone = TextEditingController(), otp = TextEditingController();

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (useRealApi) {
        otpSent ? await AuthApi.verify(phone.text, otp.text) : await AuthApi.requestOtp(phone.text);
      }
      if (otpSent) {
        ref.read(authProvider.notifier).state = true;
      } else {
        setState(() => otpSent = true);
      }
    } catch (e) {
      setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Brand.navy,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 48, 24, 24), children: [
          const BrandMark(size: 30, onDark: true),
          const SizedBox(height: 32),
          Text('Grow direct bookings for your stay', style: t.headlineMedium?.copyWith(color: Brand.onNavy)),
          const SizedBox(height: 10),
          Text('Leads, WhatsApp, bookings and guests in one app. No commission, ever.', style: t.bodyLarge?.copyWith(color: Brand.onNavy.withValues(alpha: .8))),
          const SizedBox(height: 32),
          BrandCard(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Owner sign in', style: t.titleLarge),
              const SizedBox(height: 16),
              TextField(controller: phone, decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 '), keyboardType: TextInputType.phone),
              if (otpSent) ...[
                const SizedBox(height: 12),
                TextField(controller: otp, decoration: const InputDecoration(labelText: 'OTP'), keyboardType: TextInputType.number),
              ],
              const SizedBox(height: 20),
              if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: Colors.red))),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(otpSent ? 'Verify and continue' : 'Send OTP'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
