import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/locale_controller.dart';
import '../../providers/app_providers.dart';
import '../../util/validators.dart';
import '../../widgets/app_loader.dart';
import '../../widgets/marketfind_logo.dart';
import '../../widgets/app_icon.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  late final AnimationController _entranceController;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  bool _obscurePassword = true;
  bool _loading = false;
  bool _showResendVerification = false;
  String? _statusMessage;
  bool _isError = true;
  bool _checkedRouteExtra = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 540),
    );

    final curved = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(curved);

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(curved);

    _entranceController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_checkedRouteExtra) return;
    _checkedRouteExtra = true;

    final extra = GoRouterState.of(context).extra;
    if (extra is Map && extra['registered'] == true) {
      final email = extra['email'] as String?;
      if (email != null && email.isNotEmpty) {
        _emailCtrl.text = email;
      }
      _isError = false;
      _statusMessage = 'Account registered successfully! Please sign in.';
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _loading = true;
      _statusMessage = null;
      _showResendVerification = false;
    });

    try {
      final client = ref.read(supabaseClientProvider);
      final email = _emailCtrl.text.trim().toLowerCase();

      final res = await client.auth.signInWithPassword(
        email: email,
        password: _passwordCtrl.text,
      );

      final user = res.user;
      if (user == null || user.emailConfirmedAt == null) {
        await client.auth.signOut();
        if (!mounted) return;
        setState(() {
          _loading = false;
          _isError = true;
          _showResendVerification = true;
          _statusMessage =
              'Your email ($email) is not verified yet. Please confirm your email before signing in.';
        });
        return;
      }

      Map<String, dynamic>? profileRow;
      try {
        profileRow = await client
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .maybeSingle();
      } catch (e) {
        debugPrint('Profile role lookup failed during sign-in: $e');
      }

      final role = ((profileRow?['role'] as String?) ??
              (user.userMetadata?['role'] as String?) ??
              'shopper')
          .trim()
          .toLowerCase();

      ref.invalidate(currentProfileProvider);
      if (!mounted) return;
      setState(() => _loading = false);

      if (role == 'merchant') {
        context.go('/merchant/dashboard');
      } else {
        context.go('/shopper/home');
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      final lowerMsg = e.message.toLowerCase();
      final unconfirmed = e.code == 'email_not_confirmed' ||
          lowerMsg.contains('email not confirmed');
      final invalidCreds = e.code == 'invalid_credentials' ||
          lowerMsg.contains('invalid login credentials');
      setState(() {
        _loading = false;
        _isError = true;
        _showResendVerification = unconfirmed;
        _statusMessage = unconfirmed
            ? 'Email not confirmed yet. Check your inbox to verify your account.'
            : invalidCreds
                ? 'Invalid email or password. Double-check your credentials, tap "Forgot Password?" to reset it, or create a new account.'
                : e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _isError = true;
        _statusMessage = 'Unable to sign in: $e';
      });
    }
  }

  Future<void> _resendConfirmation() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    if (email.isEmpty) return;

    setState(() => _loading = true);
    try {
      await ref.read(supabaseClientProvider).auth.resend(
            type: OtpType.signup,
            email: email,
          );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _isError = false;
        _showResendVerification = false;
        _statusMessage = 'Verification email resent to $email.';
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _isError = true;
        _statusMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _isError = true;
        _statusMessage = 'Unable to resend verification email: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = ResponsiveInfo.of(context);
    final isUltra = info.isUltraCompact;
    final cardPadding = isUltra ? 16.0 : 24.0;
    final vPad = (isUltra || info.isShortViewport) ? 14.0 : 32.0;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppColors.pureWhite,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: info.maxFormWidth),
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.fromLTRB(
                    info.horizontalPadding,
                    vPad,
                    info.horizontalPadding,
                    vPad,
                  ),
                  children: [
                    Center(
                      child: MarketFindLogo(iconSize: isUltra ? 24 : 30),
                    ),
                    SizedBox(height: isUltra ? 14 : 24),
                    Container(
                      padding: EdgeInsets.all(cardPadding),
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(isUltra ? 20 : 28),
                        border: Border.all(
                          color: AppColors.hairlineBorder,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Welcome back',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Sign in with your verified email to compare prices across Marawi & MSU.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: AppColors.mutedSlate,
                                  ),
                            ),
                            const SizedBox(height: 20),
                            if (_statusMessage != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _isError
                                      ? AppColors.outOfStockBg
                                      : AppColors.inStockBg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: (_isError
                                            ? AppColors.outOfStockRed
                                            : AppColors.inStockGreen)
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _statusMessage!,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.darkNavy,
                                      ),
                                    ),
                                    if (_showResendVerification) ...[
                                      const SizedBox(height: 8),
                                      GestureDetector(
                                        onTap: _loading
                                            ? null
                                            : _resendConfirmation,
                                        child: const Text(
                                          'Resend Verification Email →',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primaryMaroon,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            TextFormField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              autocorrect: false,
                              enableSuggestions: false,
                              textInputAction: TextInputAction.next,
                              validator: Validators.email,
                              decoration: const InputDecoration(
                                labelText: 'Email Address',
                                hintText: 'you@domain.com',
                                prefixIcon: AppIcon(AppIconGlyph.mail),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              autocorrect: false,
                              enableSuggestions: false,
                              onFieldSubmitted: (_) => _signIn(),
                              validator: (v) => (v == null || v.isEmpty)
                                  ? 'Please enter your password'
                                  : null,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon:
                                    const AppIcon(AppIconGlyph.lock),
                                suffixIcon: IconButton(
                                  icon: AppIcon(
                                    _obscurePassword
                                        ? AppIconGlyph.visibility
                                        : AppIconGlyph.visibilityOff,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () =>
                                    context.push('/forgot-password'),
                                child: Text(
                                  ref
                                      .watch(appStringsProvider)
                                      .get('forgot_password'),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            ElevatedButton(
                              onPressed: _loading ? null : _signIn,
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size.fromHeight(52),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: _loading
                                  ? const AppLoader(
                                      size: 24,
                                      color: AppColors.pureWhite,
                                    )
                                  : Text(
                                      ref.watch(appStringsProvider).get('sign_in'),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        Text(
                          "Don't have an account?",
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.mutedSlate,
                                  ),
                        ),
                        GestureDetector(
                          onTap: () => context.go('/register'),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              'Create Account',
                              style: TextStyle(
                                color: AppColors.primaryMaroon,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
