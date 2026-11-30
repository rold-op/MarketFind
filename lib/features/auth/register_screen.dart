import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../models/app_enums.dart';
import '../../providers/app_providers.dart';
import '../../util/validators.dart';
import '../../widgets/marketfind_logo.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  late final AnimationController _entranceController;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpNodes = List.generate(6, (_) => FocusNode());

  UserRole _selectedRole = UserRole.shopper;
  bool _obscurePassword = true;
  bool _submitting = false;
  int _currentStep =
      0; // 0 = Details, 1 = 6-Digit OTP Verification, 2 = Verified
  String? _bannerMessage;
  bool _bannerIsError = false;

  Timer? _resendTimer;
  int _resendSeconds = 0;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    final curved = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutQuart,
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
  void dispose() {
    _entranceController.dispose();
    _resendTimer?.cancel();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    for (final c in _otpCtrls) {
      c.dispose();
    }
    for (final n in _otpNodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  double _computePasswordStrength(String pwd) {
    if (pwd.isEmpty) return 0;
    double score = 0;
    if (pwd.length >= 6) score += 0.35;
    if (pwd.length >= 10) score += 0.2;
    if (RegExp(r'[A-Z]').hasMatch(pwd)) score += 0.15;
    if (RegExp(r'[0-9]').hasMatch(pwd)) score += 0.15;
    if (RegExp(r'[!@#\$&*~%^()_\-+=]').hasMatch(pwd)) score += 0.15;
    return score.clamp(0.0, 1.0);
  }

  String _passwordStrengthLabel(double score) {
    if (score == 0) return '';
    if (score < 0.45) return 'Weak';
    if (score < 0.8) return 'Good';
    return 'Strong';
  }

  Color _passwordStrengthColor(double score) {
    if (score < 0.45) return AppColors.outOfStockRed;
    if (score < 0.8) return AppColors.lowStockAmber;
    return AppColors.inStockGreen;
  }

  String get _fullOtpCode => _otpCtrls.map((c) => c.text.trim()).join();

  void _clearOtpInputs() {
    for (final c in _otpCtrls) {
      c.clear();
    }
    if (_otpNodes.isNotEmpty) {
      _otpNodes.first.requestFocus();
    }
  }

  Future<void> _handleSignUp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _bannerMessage = null;
    });

    // Hold router auto-redirect if Supabase returns an immediate session
    ref.read(isCompletingRegistrationProvider.notifier).state = true;

    try {
      final client = ref.read(supabaseClientProvider);
      final email = _emailCtrl.text.trim().toLowerCase();
      final fullName = _nameCtrl.text.trim();
      final phone = _phoneCtrl.text.trim();

      final res = await client.auth.signUp(
        email: email,
        password: _passwordCtrl.text,
        data: {
          'full_name': fullName,
          'phone': phone,
          'role': _selectedRole.name,
        },
      );

      if (!mounted) {
        ref.read(isCompletingRegistrationProvider.notifier).state = false;
        return;
      }

      // Supabase returns empty identities for already-registered emails when confirmation is enabled
      if (res.session == null &&
          res.user != null &&
          res.user!.identities != null &&
          res.user!.identities!.isEmpty) {
        ref.read(isCompletingRegistrationProvider.notifier).state = false;
        setState(() {
          _submitting = false;
          _bannerIsError = true;
          _bannerMessage =
              'An account with this email already exists. Please sign in instead.';
        });
        return;
      }

      if (res.session == null || res.user == null) {
        ref.read(isCompletingRegistrationProvider.notifier).state = false;
        _startResendCooldown();
        setState(() {
          _submitting = false;
          _currentStep = 1;
          _bannerIsError = false;
          _bannerMessage = null;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _otpNodes.isNotEmpty) {
            _otpNodes.first.requestFocus();
          }
        });
        return;
      }

      await _finalizeProfileAndNavigate(res.user!);
    } on AuthException catch (e) {
      ref.read(isCompletingRegistrationProvider.notifier).state = false;
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _bannerIsError = true;
        _bannerMessage = e.message;
      });
    } catch (e) {
      ref.read(isCompletingRegistrationProvider.notifier).state = false;
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _bannerIsError = true;
        _bannerMessage = 'Unable to create account: $e';
      });
    }
  }

  Future<void> _verifyOtpCode() async {
    final code = _fullOtpCode;
    if (code.length < 6) {
      setState(() {
        _bannerIsError = true;
        _bannerMessage = 'Please enter all 6 digits sent to your email.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _bannerMessage = null;
    });

    // Lock router redirect while verifying OTP and saving profile/merchant records
    ref.read(isCompletingRegistrationProvider.notifier).state = true;

    try {
      final client = ref.read(supabaseClientProvider);
      final res = await client.auth.verifyOTP(
        email: _emailCtrl.text.trim().toLowerCase(),
        token: code,
        type: OtpType.signup,
      );

      if (res.session == null || res.user == null) {
        ref.read(isCompletingRegistrationProvider.notifier).state = false;
        if (!mounted) return;
        setState(() {
          _submitting = false;
          _bannerIsError = true;
          _bannerMessage = 'Invalid or expired 6-digit code. Please try again.';
        });
        _clearOtpInputs();
        return;
      }

      await _finalizeProfileAndNavigate(res.user!);
    } on AuthException catch (e) {
      ref.read(isCompletingRegistrationProvider.notifier).state = false;
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _bannerIsError = true;
        _bannerMessage = e.message;
      });
      _clearOtpInputs();
    } catch (e) {
      ref.read(isCompletingRegistrationProvider.notifier).state = false;
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _bannerIsError = true;
        _bannerMessage = 'Verification error: $e';
      });
    }
  }

  Future<void> _resendCode() async {
    if (_resendSeconds > 0 || _submitting) return;

    setState(() {
      _submitting = true;
      _bannerMessage = null;
    });

    try {
      final email = _emailCtrl.text.trim().toLowerCase();
      await ref.read(supabaseClientProvider).auth.resend(
            type: OtpType.signup,
            email: email,
          );
      if (!mounted) return;
      _startResendCooldown();
      _clearOtpInputs();
      setState(() {
        _submitting = false;
        _bannerIsError = false;
        _bannerMessage = 'A new 6-digit code was sent to $email.';
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _bannerIsError = true;
        _bannerMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _bannerIsError = true;
        _bannerMessage = 'Unable to resend code: $e';
      });
    }
  }

  Future<void> _finalizeProfileAndNavigate(User user) async {
    final client = ref.read(supabaseClientProvider);
    final registeredEmail = _emailCtrl.text.trim().toLowerCase();

    try {
      try {
        await client.from('profiles').upsert({
          'id': user.id,
          'full_name': _nameCtrl.text.trim(),
          'email': registeredEmail,
          'phone': _phoneCtrl.text.trim(),
          'role': _selectedRole.name,
          'status': 'active',
        });
      } catch (e) {
        debugPrint('Profile upsert skipped: $e');
      }

      if (_selectedRole == UserRole.merchant) {
        try {
          await client.from('merchants').upsert({
            'id': user.id,
            'user_id': user.id,
            'business_name': '${_nameCtrl.text.trim()} Store',
            'owner_full_name': _nameCtrl.text.trim(),
            'contact_email': registeredEmail,
            'contact_phone': _phoneCtrl.text.trim(),
          });
        } catch (e) {
          debugPrint('Merchant upsert skipped: $e');
        }
      }

      ref.invalidate(currentProfileProvider);
    } finally {
      ref.read(isCompletingRegistrationProvider.notifier).state = false;
    }

    if (!mounted) return;

    setState(() {
      _submitting = false;
      _currentStep = 2;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Account verified! Welcome to MARKETFind.'),
        backgroundColor: AppColors.inStockGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );

    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;

    if (_selectedRole == UserRole.merchant) {
      context.go('/merchant/dashboard');
    } else {
      context.go('/shopper/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pwdStrength = _computePasswordStrength(_passwordCtrl.text);
    final info = ResponsiveInfo.of(context);
    final isUltra = info.isUltraCompact;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppColors.pureWhite,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 58,
        leading: Padding(
          padding: const EdgeInsets.only(left: 14),
          child: IconButton(
            onPressed: () {
              if (_currentStep == 1) {
                setState(() {
                  _currentStep = 0;
                  _bannerMessage = null;
                });
              } else {
                context.go('/login');
              }
            },
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.softSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        title: MarketFindLogo(iconSize: isUltra ? 20 : 22),
        centerTitle: true,
      ),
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
                    isUltra ? 8 : 12,
                    info.horizontalPadding,
                    isUltra ? 16 : 32,
                  ),
                  children: [
                    _StepProgressHeader(currentStep: _currentStep),
                    SizedBox(height: isUltra ? 12 : 20),
                    Container(
                      padding: EdgeInsets.all(isUltra ? 16 : 24),
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(isUltra ? 20 : 28),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.darkNavy.withValues(alpha: 0.06),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        child: _currentStep == 2
                            ? _buildVerifiedSuccessView()
                            : _currentStep == 1
                                ? _buildOtpVerificationStep()
                                : _buildAccountDetailsStep(pwdStrength),
                      ),
                    ),
                    if (_currentStep == 0) ...[
                      const SizedBox(height: 18),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          Text(
                            'Already have an account?',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: AppColors.mutedSlate,
                                ),
                          ),
                          GestureDetector(
                            onTap: () => context.go('/login'),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                'Sign In',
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountDetailsStep(double pwdStrength) {
    return Form(
      key: _formKey,
      child: Column(
        key: const ValueKey('step-details'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Create your account',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Choose how you want to use MARKETFind in Marawi & MSU.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.mutedSlate,
                ),
          ),
          const SizedBox(height: 18),
          if (_bannerMessage != null) ...[
            _StatusAlertBanner(
              message: _bannerMessage!,
              isError: _bannerIsError,
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              Expanded(
                child: _RoleSelectorCard(
                  icon: Icons.shopping_bag_outlined,
                  title: 'Shopper',
                  subtitle: 'Compare prices',
                  selected: _selectedRole == UserRole.shopper,
                  onTap: () => setState(() => _selectedRole = UserRole.shopper),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _RoleSelectorCard(
                  icon: Icons.storefront_outlined,
                  title: 'Merchant',
                  subtitle: 'List store & GPS',
                  selected: _selectedRole == UserRole.merchant,
                  onTap: () =>
                      setState(() => _selectedRole = UserRole.merchant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _nameCtrl,
            textInputAction: TextInputAction.next,
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Full name is required'
                : null,
            decoration: const InputDecoration(
              labelText: 'Full Name',
              hintText: 'Juan Dela Cruz',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 12),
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
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Mobile Number (Optional)',
              hintText: '0917 123 4567',
              prefixIcon: Icon(Icons.phone_iphone_rounded),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() {}),
            validator: (v) => (v == null || v.length < 6)
                ? 'Use at least 6 characters'
                : null,
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          if (_passwordCtrl.text.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: pwdStrength,
                      minHeight: 5,
                      backgroundColor: AppColors.lightGrey,
                      color: _passwordStrengthColor(pwdStrength),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  _passwordStrengthLabel(pwdStrength),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _passwordStrengthColor(pwdStrength),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 22),
          ElevatedButton(
            onPressed: _submitting ? null : _handleSignUp,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: _submitting
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.pureWhite,
                    ),
                  )
                : const Text('Send 6-Digit Verification Code'),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpVerificationStep() {
    return Column(
      key: const ValueKey('step-otp'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.lightPinkBlush,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.mark_email_unread_rounded,
              color: AppColors.primaryMaroon,
              size: 32,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Enter 6-digit code',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 6),
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.mutedSlate,
                  height: 1.4,
                ),
            children: [
              const TextSpan(text: 'We sent a 6-digit verification code to\n'),
              TextSpan(
                text: _emailCtrl.text.trim(),
                style: const TextStyle(
                  color: AppColors.darkNavy,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (_bannerMessage != null) ...[
          _StatusAlertBanner(
            message: _bannerMessage!,
            isError: _bannerIsError,
          ),
          const SizedBox(height: 16),
        ],
        Row(
          children: List.generate(6, (index) {
            return Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: ResponsiveInfo.of(context).isUltraCompact ? 2 : 4,
                ),
                child: SizedBox(
                  height: ResponsiveInfo.of(context).isUltraCompact ? 48 : 56,
                  child: TextField(
                    controller: _otpCtrls[index],
                    focusNode: _otpNodes[index],
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    maxLength: 1,
                    style: TextStyle(
                      fontSize:
                          ResponsiveInfo.of(context).isUltraCompact ? 17 : 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkNavy,
                    ),
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      counterText: '',
                      contentPadding: EdgeInsets.zero,
                      filled: true,
                      fillColor: AppColors.lightGrey,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: AppColors.primaryMaroon,
                          width: 2,
                        ),
                      ),
                    ),
                    onChanged: (val) {
                      if (val.isNotEmpty && index < 5) {
                        _otpNodes[index + 1].requestFocus();
                      } else if (val.isEmpty && index > 0) {
                        _otpNodes[index - 1].requestFocus();
                      }
                      if (_fullOtpCode.length == 6 && !_submitting) {
                        _verifyOtpCode();
                      }
                    },
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _submitting ? null : _verifyOtpCode,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: _submitting
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.pureWhite,
                  ),
                )
              : const Text(
                  'Verify & Activate Account',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          runSpacing: 4,
          children: [
            Text(
              "Didn't receive the code?",
              style: Theme.of(context).textTheme.bodySmall,
            ),
            GestureDetector(
              onTap: _resendSeconds == 0 ? _resendCode : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  _resendSeconds > 0
                      ? 'Resend in ${_resendSeconds}s'
                      : 'Resend Code',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _resendSeconds > 0
                        ? AppColors.mutedSlate
                        : AppColors.primaryMaroon,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildVerifiedSuccessView() {
    return Padding(
      key: const ValueKey('step-verified'),
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.inStockBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: AppColors.inStockGreen,
              size: 40,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Account registered successfully!',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Entering MARKETFind...',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.mutedSlate,
                ),
          ),
        ],
      ),
    );
  }
}

class _StepProgressHeader extends StatelessWidget {
  final int currentStep;
  const _StepProgressHeader({required this.currentStep});

  @override
  Widget build(BuildContext context) {
    final labels = ['Account', 'Verify Email', 'Done'];
    return Row(
      children: List.generate(labels.length, (i) {
        final active = i <= currentStep;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < labels.length - 1 ? 8 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  height: 5,
                  decoration: BoxDecoration(
                    color:
                        active ? AppColors.primaryMaroon : AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? AppColors.darkNavy : AppColors.mutedSlate,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _RoleSelectorCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _RoleSelectorCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.lightPinkBlush.withValues(alpha: 0.55)
              : AppColors.lightGrey,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.primaryMaroon : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 22,
                  color:
                      selected ? AppColors.primaryMaroon : AppColors.mutedSlate,
                ),
                const Spacer(),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: AppColors.primaryMaroon,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: selected ? AppColors.primaryMaroon : AppColors.darkNavy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.mutedSlate,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusAlertBanner extends StatelessWidget {
  final String message;
  final bool isError;

  const _StatusAlertBanner({
    required this.message,
    required this.isError,
  });

  @override
  Widget build(BuildContext context) {
    final accentColor =
        isError ? AppColors.outOfStockRed : AppColors.inStockGreen;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? AppColors.outOfStockBg : AppColors.inStockBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            size: 18,
            color: accentColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.darkNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
