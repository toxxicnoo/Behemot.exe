import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_theme.dart';
import 'auth_service.dart';
import 'auth_validators.dart';
import 'widgets/auth_widgets.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, required this.auth});

  final AuthService auth;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _agreedToTerms = false;
  bool _confirmationSent = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;

    if (!_agreedToTerms) {
      setState(() => _errorMessage =
          'Please agree to the terms of use and privacy policy.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final isSignedIn = await widget.auth.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        displayName: _nameController.text.trim(),
      );
      if (!mounted) return;
      if (isSignedIn) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        setState(() => _confirmationSent = true);
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _errorMessage = describeAuthError(error));
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_confirmationSent) {
      return _buildConfirmation(context);
    }

    return AuthScaffold(
      title: 'Sign up',
      subtitle: 'Please create a new account',
      onBack: _isLoading ? null : () => Navigator.of(context).pop(),
      child: _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthTextField(
            label: 'Name',
            hint: 'Type your name',
            controller: _nameController,
            enabled: !_isLoading,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: AuthValidators.name,
          ),
          const SizedBox(height: 20),
          AuthTextField(
            label: 'Email',
            hint: 'Enter your email',
            controller: _emailController,
            enabled: !_isLoading,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            validator: AuthValidators.email,
          ),
          const SizedBox(height: 20),
          AuthTextField(
            label: 'Password',
            hint: 'At least 8 characters',
            controller: _passwordController,
            enabled: !_isLoading,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            suffix: PasswordVisibilityToggle(
              isObscured: _obscurePassword,
              onToggle: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
            validator: AuthValidators.newPassword,
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          CheckboxListTile(
            value: _agreedToTerms,
            onChanged: _isLoading
                ? null
                : (value) => setState(() {
                      _agreedToTerms = value ?? false;
                      _errorMessage = null;
                    }),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            activeColor: AppColors.primary,
            title: Text(
              'Agree the terms of use and privacy policy',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: 8),
          AuthErrorText(message: _errorMessage),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Sign up',
            isLoading: _isLoading,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmation(BuildContext context) {
    return AuthScaffold(
      title: 'Check your email',
      subtitle:
          'We sent a confirmation link to ${_emailController.text.trim()}. '
          'Open it to activate your account, then sign in.',
      onBack: () => Navigator.of(context).pop(),
      child: PrimaryButton(
        label: 'Back to sign in',
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}
