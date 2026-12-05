import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../auth_service.dart';
import '../models/course.dart';
import '../widgets/course_map.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.onAuthenticated,
    required this.showToast,
    this.gateway,
  });

  /// Poziva se kada je korisnik prijavljen (Supabase nalog ili demo režim).
  final ValueChanged<AppProfile> onAuthenticated;
  final void Function(String message) showToast;

  /// Podrazumevano Supabase; testovi ubacuju svoju implementaciju.
  final AuthGateway? gateway;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  late final AuthGateway _auth = widget.gateway ?? SupabaseAuthGateway();

  String _role = kRoleRunner;
  bool _register = false;
  bool _loading = false;
  bool _obscurePassword = true;
  RaceCourse _course = kHalfMarathon;
  String? _error;
  String? _notice;

  final _formKey = GlobalKey<FormState>();
  final _bibController = TextEditingController(text: '4072');
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _followController = TextEditingController();

  bool get _isRunner => _role == kRoleRunner;

  @override
  void dispose() {
    _bibController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _followController.dispose();
    super.dispose();
  }

  void _setRole(String role) {
    if (_role == role) return;
    setState(() {
      _role = role;
      _error = null;
      _notice = null;
    });
    _formKey.currentState?.reset();
  }

  void _toggleMode() {
    setState(() {
      _register = !_register;
      _error = null;
      _notice = null;
    });
    _formKey.currentState?.reset();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Unesi email';
    if (!_emailPattern.hasMatch(email)) return 'Email nije ispravan';
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Unesi lozinku';
    if (_register && password.length < 8) return 'Najmanje 8 karaktera';
    return null;
  }

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Unesi ime ili nadimak';
    if (name.length > 50) return 'Najviše 50 karaktera';
    return null;
  }

  String? _validateBib(String? value) =>
      (value?.trim().isEmpty ?? true) ? 'Unesi BIB broj' : null;

  Future<void> _submit() async {
    if (_loading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();

    if (!_auth.isSupabase) {
      setState(() => _error = 'Nalog nije povezan — koristi demo režim ispod.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _notice = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final followedBib = _followController.text.trim();

    // BIB validation is handled by Supabase (UNIQUE constraint in profiles table)
    // No need for hardcoded client-side checks

    try {
      if (_register) {
        final result = await _auth.signUp(
          role: _role,
          displayName: _nameController.text.trim(),
          email: email,
          password: password,
          bib: _isRunner ? _bibController.text.trim() : null,
          followedBibs: !_isRunner && followedBib.isNotEmpty
              ? <String>[followedBib]
              : const <String>[],
        );
        if (!mounted) return;

        if (result.state == SignUpState.pendingConfirmation) {
          setState(() {
            _register = false;
            _notice =
                'Nalog je napravljen. Otvori link iz mejla ($email) i prijavi se.';
            _loading = false;
          });
          return;
        }

        final profile = result.profile;
        if (profile == null) {
          setState(() {
            _error = 'Nalog je napravljen, ali profil nije pročitan.';
            _loading = false;
          });
          return;
        }
        widget.showToast('Nalog napravljen — dobro došao');
        widget.onAuthenticated(profile);
        return;
      }

      var profile = await _auth.signIn(email: email, password: password);
      if (!_isRunner &&
          followedBib.isNotEmpty &&
          !profile.followedBibs.contains(followedBib)) {
        await _auth.follow(followedBib);
        profile = profile.copyWith(
          followedBibs: <String>[...profile.followedBibs, followedBib],
        );
      }
      widget.onAuthenticated(profile);
    } catch (error) {
      if (mounted) setState(() => _error = authErrorSr(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Demo tok bez naloga — radi i kada nema internet veze.
  void _continueAsDemo() {
    final bib = _bibController.text.trim();
    final followed = _followController.text.trim();
    widget.showToast('Demo režim — bez naloga');
    widget.onAuthenticated(
      AppProfile.demo(
        role: _role,
        bib: _isRunner ? (bib.isEmpty ? '4072' : bib) : null,
        displayName: _isRunner ? 'Demo trkač' : 'Gost',
        followedBibs: !_isRunner && followed.isNotEmpty
            ? <String>[followed]
            : const <String>[],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 26),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(alignment: Alignment.centerLeft, child: _BrandTag()),
            const SizedBox(height: 14),
            const HeroHeading(),
            const SizedBox(height: 16),
            _RoleGrid(role: _role, onRole: _setRole),
            const SizedBox(height: 16),
            if (_register && !_isRunner) ...[
              _SignupMap(
                course: _course,
                onCourse: (course) => setState(() => _course = course),
                pickedBib: _followController.text.trim(),
                onPickBib: (bib) => setState(() => _followController.text = bib),
              ),
              const SizedBox(height: 14),
            ],
            ..._fields(context),
            const SizedBox(height: 6),
            _Feedback(error: _error, notice: _notice),
            PrimaryLimeButton(
              label: _register ? 'Napravi nalog' : 'Prijavi se →',
              onPressed: _submit,
              loading: _loading,
            ),
            const SizedBox(height: 10),
            _ModeSwitch(register: _register, onTap: _toggleMode),
            const SizedBox(height: 6),
            _DemoLink(enabled: !_loading, onTap: _continueAsDemo),
          ],
        ),
      ),
    );
  }

  List<Widget> _fields(BuildContext context) {
    return [
      if (_register) ...[
        _Field(
          label: _isRunner ? 'Ime i prezime' : 'Ime ili nadimak',
          controller: _nameController,
          hint: _isRunner ? 'npr. Marko Petrović' : 'Tvoje ime',
          validator: _validateName,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 14),
      ],
      _Field(
        label: 'Email',
        controller: _emailController,
        hint: _isRunner ? 'trkac@primer.rs' : 'navijac@primer.rs',
        keyboardType: TextInputType.emailAddress,
        validator: _validateEmail,
        textInputAction: TextInputAction.next,
      ),
      const SizedBox(height: 14),
      _Field(
        label: 'Lozinka',
        controller: _passwordController,
        hint: _register ? 'Najmanje 8 karaktera' : 'Tvoja lozinka',
        obscure: _obscurePassword,
        validator: _validatePassword,
        suffix: _visibilityToggle(),
        textInputAction: TextInputAction.next,
      ),
      const SizedBox(height: 14),
      if (_isRunner && _register)
        _Field(
          label: 'Startni broj (BIB)',
          controller: _bibController,
          hint: 'npr. 4072',
          mono: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          validator: _validateBib,
          textInputAction: TextInputAction.done,
        ),
      if (!_isRunner) ...[
        _Field(
          label: 'Dodaj trkača kog pratiš (BIB)',
          controller: _followController,
          hint: 'npr. 4072',
          mono: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: 4),
        Text(
          'Opciono — ostale trkače dodaješ kasnije na ekranu Trkači (BIB).',
          style: TextStyle(fontSize: 11, color: context.textMuted, height: 1.4),
        ),
      ],
    ];
  }

  Widget _visibilityToggle() {
    return IconButton(
      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
      tooltip: _obscurePassword ? 'Prikaži lozinku' : 'Sakrij lozinku',
      icon: Icon(
        _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        size: 18,
      ),
    );
  }
}

/// Greška (crveno) ili obaveštenje (lime) ispod polja.
class _Feedback extends StatelessWidget {
  const _Feedback({this.error, this.notice});

  final String? error;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final message = error ?? notice;
    if (message == null) return const SizedBox(height: 8);

    final isError = error != null;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isError
              ? AppColors.dangerSoft
              : AppColors.lime.withValues(alpha: 0.12),
          border: Border.all(
            color: isError
                ? AppColors.danger.withValues(alpha: 0.4)
                : AppColors.borderStrong,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.mark_email_read_outlined,
              size: 14,
              color: isError ? AppColors.danger : AppColors.lime,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                  color: isError ? AppColors.danger : context.textMain,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoLink extends StatelessWidget {
  const _DemoLink({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: enabled ? onTap : null,
      style: TextButton.styleFrom(
        foregroundColor: context.textMuted,
        textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
      child: const Text('Pregledaj demo bez naloga'),
    );
  }
}

/// Mapa staze koja se prikazuje tokom registracije navijača.
class _SignupMap extends StatelessWidget {
  const _SignupMap({
    required this.course,
    required this.onCourse,
    required this.pickedBib,
    required this.onPickBib,
  });

  final RaceCourse course;
  final ValueChanged<RaceCourse> onCourse;
  final String pickedBib;
  final ValueChanged<String> onPickBib;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'MAPE STAZE I TRKAČI',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.05,
                  color: context.textMuted,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.lime.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Izaberi stazu',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lime,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        CourseChips(selected: course, onSelect: onCourse),
        const SizedBox(height: 10),
        CourseMap(
          course: course,
          height: 232,
          runners: [
            // Demo runners for the signup map visualization
            MapRunner(
              bib: '4072',
              position: pointAlongRoute(course, 0.22),
              label: '#4072',
            ),
            MapRunner(
              bib: '892',
              position: pointAlongRoute(course, 0.48),
              label: '#892',
            ),
            MapRunner(
              bib: '1184',
              position: pointAlongRoute(course, 0.74),
              label: '#1184',
            ),
          ],
          selectedBib: pickedBib,
          onRunnerTap: (runner) => onPickBib(runner.bib),
        ),
        const SizedBox(height: 6),
        Text(
          'Klikni na trkača na mapi da mu popuniš BIB ispod.',
          style: TextStyle(fontSize: 11, color: context.textMuted, height: 1.4),
        ),
      ],
    );
  }
}

class _BrandTag extends StatelessWidget {
  const _BrandTag();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}

class HeroHeading extends StatelessWidget {
  const HeroHeading({super.key});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: TextStyle(
          fontSize: 36,
          fontWeight: FontWeight.w700,
          height: 1.05,
          letterSpacing: -0.03,
          fontFamily: 'Plus Jakarta Sans',
          color: context.textMain,
        ),
        children: const [
          TextSpan(text: 'Prati svaku trku.\n'),
          TextSpan(
            text: 'Stigni do cilja.',
            style: TextStyle(color: AppColors.lime),
          ),
        ],
      ),
    );
  }
}

class _RoleGrid extends StatelessWidget {
  const _RoleGrid({required this.role, required this.onRole});

  final String role;
  final ValueChanged<String> onRole;

  @override
  Widget build(BuildContext context) {
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 2.0,
      ),
      children: [
        _RoleBox(
          label: 'Učesnik',
          title: 'Trkač',
          active: role == kRoleRunner,
          onTap: () => onRole(kRoleRunner),
        ),
        _RoleBox(
          label: 'Publika',
          title: 'Navijač',
          active: role == kRoleFan,
          onTap: () => onRole(kRoleFan),
        ),
      ],
    );
  }
}

class _RoleBox extends StatelessWidget {
  const _RoleBox({
    required this.label,
    required this.title,
    required this.active,
    required this.onTap,
  });

  final String label;
  final String title;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: '$label $title',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: active ? AppColors.lime : context.bgCard,
            border: Border.all(
              color: active ? AppColors.lime : context.border,
              width: 1,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.05,
                  color: active ? AppColors.limeDark : context.textMuted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: active ? AppColors.limeDark : context.textMain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    required this.hint,
    this.mono = false,
    this.obscure = false,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.suffix,
    this.textInputAction,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final bool mono;
  final bool obscure;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final FormFieldValidator<String>? validator;
  final Widget? suffix;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: context.textMuted,
            letterSpacing: 0.03,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          validator: validator,
          textInputAction: textInputAction,
          style: TextStyle(
            fontSize: 14,
            fontFamily: mono ? 'JetBrains Mono' : 'Plus Jakarta Sans',
            color: context.textMain,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: context.textMuted),
            suffixIcon: suffix,
            filled: true,
            fillColor: context.bgCard,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: context.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: context.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.lime, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.danger),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.register, required this.onTap});

  final bool register;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: context.border),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text.rich(
            TextSpan(
              style: TextStyle(fontSize: 12, color: context.textMuted),
              children: [
                TextSpan(text: register ? 'Već imaš nalog?  ' : 'Nemaš nalog?  '),
                TextSpan(
                  text: register ? 'Prijavi se' : 'Registruj se',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.lime,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PrimaryLimeButton extends StatelessWidget {
  const PrimaryLimeButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.lime,
          foregroundColor: AppColors.limeDark,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          elevation: 0,
        ),
        child: loading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.limeDark,
                ),
              )
            : Text(label),
      ),
    );
  }
}
