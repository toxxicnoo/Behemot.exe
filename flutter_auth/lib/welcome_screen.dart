import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'auth_service.dart';
import 'login_screen.dart';
import 'sign_up_screen.dart';
import 'widgets/auth_widgets.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.auth});

  final AuthService auth;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final mutedStyle = textTheme.bodyMedium?.copyWith(color: AppColors.mutedText);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 48),
                  Text(
                    'Welcome',
                    style: textTheme.displayMedium?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text("Let's get started", style: mutedStyle),
                  const Spacer(),
                  Text('Existing customer / Get started', style: mutedStyle),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: 'Sign in',
                    onPressed: () => _open(context, LoginScreen(auth: auth)),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('New customer?', style: mutedStyle),
                      TextButton(
                        onPressed: () =>
                            _open(context, SignUpScreen(auth: auth)),
                        child: const Text('Create new account'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
