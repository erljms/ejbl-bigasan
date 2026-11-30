import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/input_validator.dart';
import '../../models/user_profile.dart';
import '../../providers/app_providers.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final VoidCallback onLoginSuccess;

  const LoginScreen({
    super.key,
    required this.onLoginSuccess,
  });

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  UserRole? _selectedDemoRole;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleQuickRoleSelect(UserRole role) {
    setState(() {
      _selectedDemoRole = role;
      _errorMessage = null;
    });
    ref.read(currentUserProvider.notifier).switchRole(role);
    widget.onLoginSuccess();
  }

  static final Map<String, Map<String, dynamic>> _registeredAccounts = {
    'helper@ejblbigasan.com': {'password': 'staff123', 'role': UserRole.staff},
    'manager@ejblbigasan.com': {'password': 'manager123', 'role': UserRole.manager},
    'admin@ejblbigasan.com': {'password': 'admin123', 'role': UserRole.admin},
  };

  String? _emailValidationError(String email) {
    if (email.isEmpty) return 'Email address is required.';
    if (email.contains(RegExp(r'\s'))) {
      return 'Email address must not contain spaces.';
    }
    final hasAt = email.contains('@');
    final domainPart = hasAt ? email.substring(email.indexOf('@') + 1) : '';
    final hasDot = domainPart.contains('.');
    final missing = <String>[];
    if (!hasAt) missing.add('"@"');
    if (!hasDot) missing.add('"."');
    if (missing.isNotEmpty) {
      return 'Email must include ${missing.join(' and ')} (e.g. name@domain.com).';
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Please enter a valid email address (e.g. name@domain.com).';
    }
    return null;
  }

  void _showForgotPasswordDialog() {
    final emailCtrl = TextEditingController(text: _emailController.text.trim());
    final codeCtrl = TextEditingController();
    final newPwdCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    int step = 1;
    String? sentCode;
    String? verifiedEmail;
    String? dialogError;
    String? infoMessage;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Reset Password',
              style: GoogleFonts.manrope(fontSize: 18, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (step == 1) ...[
                Text(
                  'Enter your registered email address. We will send a 6-digit confirmation code to verify your identity before changing your password.',
                  style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Registered Email',
                    hintText: 'e.g. admin@ejblbigasan.com',
                  ),
                ),
              ] else ...[
                if (infoMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F2E6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      infoMessage!,
                      style: GoogleFonts.dmSans(
                        fontSize: 11,
                        color: AppColors.greenDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: codeCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: '6-Digit Verification Code',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newPwdCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New Password (min 6 chars)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Confirm New Password'),
                ),
              ],
              if (dialogError != null) ...[
                const SizedBox(height: 10),
                Text(dialogError!,
                    style: const TextStyle(color: AppColors.red, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (step == 2) {
                  setDialogState(() {
                    step = 1;
                    dialogError = null;
                  });
                } else {
                  Navigator.pop(ctx);
                }
              },
              child: Text(step == 2 ? 'Back' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.green),
              onPressed: () {
                if (step == 1) {
                  final email = emailCtrl.text.trim().toLowerCase();
                  final emailErr =
        _emailValidationError(email) ?? InputValidator.validateEmail(email);
                  if (emailErr != null) {
                    setDialogState(() => dialogError = emailErr);
                    return;
                  }
                  final acct = _registeredAccounts[email];
                  if (acct == null) {
                    setDialogState(() => dialogError =
                        'We could not find an account associated with this email address.');
                    return;
                  }
                  final generated =
                      (100000 + (DateTime.now().millisecondsSinceEpoch % 900000))
                          .toString();
                  setDialogState(() {
                    verifiedEmail = email;
                    sentCode = generated;
                    step = 2;
                    dialogError = null;
                    infoMessage =
                        'Confirmation email sent to $email. Your 6-digit verification code is: $generated';
                  });
                  return;
                }

                final enteredCode = codeCtrl.text.trim();
                final nw = newPwdCtrl.text.trim();
                final cf = confirmCtrl.text.trim();
                if (enteredCode.isEmpty || enteredCode != sentCode) {
                  setDialogState(() => dialogError =
                      'The verification code does not match the code sent to your email.');
                  return;
                }
                if (nw.length < 6) {
                  setDialogState(() =>
                      dialogError = 'New password must be at least 6 characters.');
                  return;
                }
                if (nw != cf) {
                  setDialogState(() => dialogError = 'Passwords do not match.');
                  return;
                }
                final acct = _registeredAccounts[verifiedEmail];
                if (acct != null) {
                  acct['password'] = nw;
                }
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'Identity verified. Password updated for $verifiedEmail.'),
                    backgroundColor: AppColors.green,
                  ),
                );
              },
              child: Text(step == 1 ? 'Send Code' : 'Confirm & Reset',
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitLogin() async {
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    final emailErr =
        _emailValidationError(email) ?? InputValidator.validateEmail(email);
    if (emailErr != null) {
      setState(() => _errorMessage = emailErr);
      return;
    }

    if (password.isEmpty) {
      setState(() => _errorMessage = 'Password is required.');
      return;
    }

    final repo = ref.read(ejblRepoProvider);
    if (!repo.isSupabaseConnected) {
      final account = _registeredAccounts[email];
      if (account == null) {
        setState(() => _errorMessage =
            'We could not find an account associated with this email address. Please verify your email or contact your store administrator.');
        return;
      }
      if (account['password'] != password) {
        setState(() => _errorMessage =
            'The password you entered does not match our records. Please try again or select Forgot password to reset it.');
        return;
      }
      ref.read(currentUserProvider.notifier).switchRole(account['role'] as UserRole);
      widget.onLoginSuccess();
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(currentUserProvider.notifier).signIn(email, password);
      if (mounted) {
        widget.onLoginSuccess();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F6),
      body: SafeArea(
        child: SingleChildScrollView(
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 28),
                  // ── Brand ───────────────────────────────────────────────
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: AppColors.line),
                        ),
                        child: Image.asset(
                          'assets/icons/ejbl_logo.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'EJBL',
                            style: GoogleFonts.manrope(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.26,
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            'BIGASAN',
                            style: GoogleFonts.dmSans(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.43,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 101), // 28 brand + 55 spacer + 18 gap
                  // ── Heading ──────────────────────────────────────────────
                  const SizedBox(height: 8),
                  Text(
                    'Welcome back',
                    style: GoogleFonts.manrope(
                      fontSize: 31,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Sign in to manage today's store operations.",
                    style: GoogleFonts.dmSans(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 28),
                  // ── Form ─────────────────────────────────────────────────
                  _EjblField(
                    label: 'Email address',
                    placeholder: 'e.g. admin@ejblbigasan.com',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 18),
                  _EjblPasswordField(
                    label: 'Password',
                    placeholder: 'Enter your password',
                    controller: _passwordController,
                    obscure: _obscurePassword,
                    onToggle: () => setState(() => _obscurePassword = !_obscurePassword),
                    onSubmitted: (_) => _submitLogin(),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _showForgotPasswordDialog,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Forgot password?',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.greenDark,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // ── Error message ─────────────────────────────────────────
                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.redBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          color: AppColors.red,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  // ── Sign in button ────────────────────────────────────────
                  _EjblPrimaryButton(
                    label: 'Sign in →',
                    isLoading: _isSubmitting,
                    onPressed: _submitLogin,
                  ),
                  const SizedBox(height: 22),
                  // ── Quick demo access ─────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F7F5),
                      border: Border.all(color: const Color(0xFFE0E8E2)),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Quick demo access',
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              'Opens account instantly',
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        Row(
                          children: [
                            _buildDemoRoleTab('Staff', UserRole.staff),
                            const SizedBox(width: 5),
                            _buildDemoRoleTab('Manager', UserRole.manager),
                            const SizedBox(width: 5),
                            _buildDemoRoleTab('Owner', UserRole.admin),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  // ── Secure note ───────────────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SvgPicture.asset(
                        'assets/icons/ic_lock.svg',
                        width: 14,
                        height: 14,
                        colorFilter: const ColorFilter.mode(
                          Color(0xFF8A938E),
                          BlendMode.srcIn,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Authorized EJBL personnel only',
                        style: GoogleFonts.dmSans(
                          fontSize: 11,
                          color: const Color(0xFF8A938E),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDemoRoleTab(String title, UserRole role) {
    final isSelected = _selectedDemoRole == role;
    return Expanded(
      child: GestureDetector(
        onTap: () => _handleQuickRoleSelect(role),
        child: Container(
          height: 38,
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isSelected ? AppColors.green : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Shared design-system widgets ──────────────────────────────────────────

class _EjblField extends StatelessWidget {
  final String label;
  final String placeholder;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;

  const _EjblField({
    required this.label,
    required this.placeholder,
    required this.controller,
    this.keyboardType,
    this.textInputAction,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.dmSans(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF3C4942),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.ink),
          decoration: InputDecoration(
            hintText: placeholder,
            hintStyle: GoogleFonts.dmSans(
              fontSize: 13,
              color: const Color(0xFF8A948E),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFDDE4DF)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFDDE4DF)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.green, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

class _EjblPasswordField extends StatelessWidget {
  final String label;
  final String placeholder;
  final TextEditingController controller;
  final bool obscure;
  final VoidCallback onToggle;
  final ValueChanged<String>? onSubmitted;

  const _EjblPasswordField({
    required this.label,
    required this.placeholder,
    required this.controller,
    required this.obscure,
    required this.onToggle,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.dmSans(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF3C4942),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: obscure,
          textInputAction: TextInputAction.done,
          onSubmitted: onSubmitted,
          style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.ink),
          decoration: InputDecoration(
            hintText: placeholder,
            hintStyle: GoogleFonts.dmSans(
              fontSize: 13,
              color: const Color(0xFF8A948E),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFDDE4DF)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFDDE4DF)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.green, width: 1.5),
            ),
            suffixIcon: GestureDetector(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: SvgPicture.asset(
                  'assets/icons/ic_eye.svg',
                  width: 18,
                  height: 18,
                  colorFilter: ColorFilter.mode(
                    obscure ? const Color(0xFF8A948E) : AppColors.green,
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EjblPrimaryButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final VoidCallback onPressed;

  const _EjblPrimaryButton({
    required this.label,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onPressed,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }
}
