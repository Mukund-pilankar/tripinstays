import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/router.dart';

/// Phone OTP login (mock: any 6-digit OTP).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _S();
}

class _S extends ConsumerState<LoginScreen> {
  bool otpSent = false;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('TripInStays Owner', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 24),
              const TextField(decoration: InputDecoration(labelText: 'Mobile number', prefixText: '+91 '), keyboardType: TextInputType.phone),
              if (otpSent) const TextField(decoration: InputDecoration(labelText: 'OTP'), keyboardType: TextInputType.number),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => otpSent ? ref.read(authProvider.notifier).state = true : setState(() => otpSent = true),
                child: Text(otpSent ? 'Verify' : 'Send OTP'),
              ),
            ]),
          ),
        ),
      );
}
