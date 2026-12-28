// lib/presentation/screens/auth/login_screen.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/theme/app_theme.dart';
import '../../../presentation/providers/app_providers.dart';
import '../../widgets/loading_overlay.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  static const _brandSignal = Color(0xFFEA580C);
  static const _primary = Color(0xFFC2410C);
  static const _surface = Color(0xFFF8FAFC);
  static const _onSurface = Color(0xFF0F172A);
  static const _onSurfaceVariant = Color(0xFF475569);
  static const _outline = Color(0xFF64748B);
  static const _outlineVariant = Color(0xFFCBD5E1);
  static const _secondaryContainer = Color(0xFFCCFBF1);
  static const _onSecondaryContainer = Color(0xFF004D46);

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _statusMessage;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _statusMessage = 'Signing in to your BidLive bidder account.';
    });

    final result = await ref.read(authRepositoryProvider).signInWithEmail(
          _emailCtrl.text.trim(),
          _passwordCtrl.text,
        );

    if (!mounted) return;
    setState(() => _isLoading = false);

    result.fold(
      (failure) {
        setState(() => _statusMessage = null);
        _showError(failure.message);
      },
      (_) {},
    );
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _statusMessage = null;
    });
    final result = await ref.read(authRepositoryProvider).signInWithGoogle();
    if (!mounted) return;
    setState(() => _isLoading = false);
    result.fold((f) => _showError(f.message), (_) {});
  }

  Future<void> _signInAsDemo() async {
    setState(() {
      _isLoading = true;
      _statusMessage = 'Demo session ready — entering live room.';
    });
    final result = await ref.read(authRepositoryProvider).signInAsDemo();
    if (!mounted) return;
    setState(() => _isLoading = false);
    result.fold(
      (f) {
        setState(() => _statusMessage = null);
        _showError(f.message);
      },
      (_) {},
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _outline, fontSize: 14),
      prefixIcon: Icon(prefixIcon, size: 18, color: _outline),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.85),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: _outlineVariant.withValues(alpha: 0.8)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: _outlineVariant.withValues(alpha: 0.8)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: _primary, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: AppTheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: AppTheme.error, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: _surface,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Atmospheric refractive backdrop
            Image.network(
              'https://lh3.googleusercontent.com/aida/ALJJyrB_nPnHPWth5Wy8_MbibNexlsmUhjgKoqteCZC61Mq0uMQzKxaN5ve4rN2sEObV_QPHxavS6dmgwEV82RvbqPssnMjXPSvyzuXuRNcUkLHw6Scy1dpfCUQTzASCkaKv9Jk7rRzsUuOj3UnAiRNnv4uRSn8qw6n1-kSufru3CyKp0byoCZSILFAg-mG00h6_CYP76ynLz83Q5jsrNNPSLoZzttMNpsgcaV384mP7GHYfWzC6WEBlF0gISAiswua2Cms',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFFEDE7),
                      Color(0xFFF1F5F9),
                      Color(0xFFCCFBF1),
                    ],
                  ),
                ),
              ),
            ),
            // Soft blur & tint over backdrop
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
              child: Container(
                color: const Color(0xFF0B1326).withValues(alpha: 0.20),
              ),
            ),

            // Centered Floating Frosted Glass Card
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                        child: Container(
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.92),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _onSurface.withValues(alpha: 0.12),
                                blurRadius: 32,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Brand Mark
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.white.withValues(alpha: 0.9),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: _outlineVariant
                                              .withValues(alpha: 0.7),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.gavel_rounded,
                                        color: _brandSignal,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'BidLive',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: _onSurface,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ],
                                ).animate().fadeIn(duration: 300.ms),

                                const SizedBox(height: 18),

                                const Text(
                                  'Welcome back',
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                    color: _onSurface,
                                    letterSpacing: -0.5,
                                    height: 1.2,
                                  ),
                                ).animate().fadeIn(delay: 80.ms),
                                const SizedBox(height: 4),
                                const Text(
                                  'Sign in to continue bidding',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: _onSurfaceVariant,
                                  ),
                                ).animate().fadeIn(delay: 120.ms),

                                const SizedBox(height: 24),

                                // Email Field
                                const Text(
                                  'Email address',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _onSurface,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  style: const TextStyle(
                                      fontSize: 14, color: _onSurface),
                                  decoration: _fieldDecoration(
                                    hint: 'Email address',
                                    prefixIcon: Icons.mail_outline_rounded,
                                  ),
                                  validator: (v) {
                                    if (v == null || v.isEmpty) {
                                      return 'Email is required';
                                    }
                                    if (!v.contains('@')) {
                                      return 'Enter a valid email';
                                    }
                                    return null;
                                  },
                                ),

                                const SizedBox(height: 16),

                                // Password Field with inline Forgot password
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Password',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _onSurface,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () =>
                                          context.push('/forgot-password'),
                                      child: const Text(
                                        'Forgot password?',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _passwordCtrl,
                                  obscureText: _obscurePassword,
                                  style: const TextStyle(
                                      fontSize: 14, color: _onSurface),
                                  decoration: _fieldDecoration(
                                    hint: 'Password',
                                    prefixIcon: Icons.lock_outline_rounded,
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 18,
                                        color: _onSurfaceVariant,
                                      ),
                                      onPressed: () => setState(() =>
                                          _obscurePassword = !_obscurePassword),
                                    ),
                                  ),
                                  validator: (v) {
                                    if (v == null || v.isEmpty) {
                                      return 'Password is required';
                                    }
                                    if (v.length < 6) {
                                      return 'Password must be at least 6 characters';
                                    }
                                    return null;
                                  },
                                ),

                                const SizedBox(height: 18),

                                // Primary Sign In Button
                                SizedBox(
                                  height: 44,
                                  child: ElevatedButton(
                                    onPressed: _signIn,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _primary,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    child: const Text('Sign In'),
                                  ),
                                ),

                                const SizedBox(height: 20),

                                // Divider
                                Row(
                                  children: [
                                    Expanded(
                                      child: Divider(
                                        color: _outlineVariant
                                            .withValues(alpha: 0.7),
                                        height: 1,
                                      ),
                                    ),
                                    const Padding(
                                      padding:
                                          EdgeInsets.symmetric(horizontal: 14),
                                      child: Text(
                                        'or',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: _outline,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Divider(
                                        color: _outlineVariant
                                            .withValues(alpha: 0.7),
                                        height: 1,
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 20),

                                // Continue with Google
                                SizedBox(
                                  height: 44,
                                  child: OutlinedButton.icon(
                                    onPressed: _signInWithGoogle,
                                    icon: Image.network(
                                      'https://www.google.com/favicon.ico',
                                      width: 18,
                                      height: 18,
                                      errorBuilder: (_, __, ___) => const Icon(
                                        Icons.g_mobiledata,
                                        size: 22,
                                        color: _onSurface,
                                      ),
                                    ),
                                    label: const Text('Continue with Google'),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.8),
                                      foregroundColor: _onSurface,
                                      side: BorderSide(
                                        color: _outlineVariant
                                            .withValues(alpha: 0.8),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 8),

                                // Try Instant Demo
                                SizedBox(
                                  height: 44,
                                  child: OutlinedButton.icon(
                                    onPressed: _signInAsDemo,
                                    icon: const Icon(
                                      Icons.bolt_rounded,
                                      size: 20,
                                      color: _brandSignal,
                                    ),
                                    label: const Text('Try Instant Demo'),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.8),
                                      foregroundColor: _onSurface,
                                      side: BorderSide(
                                        color: _outlineVariant
                                            .withValues(alpha: 0.8),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),

                                // Status Feedback Banner
                                if (_statusMessage != null) ...[
                                  const SizedBox(height: 16),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: _secondaryContainer
                                          .withValues(alpha: 0.9),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.check_circle_outline_rounded,
                                          size: 18,
                                          color: _onSecondaryContainer,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _statusMessage!,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: _onSecondaryContainer,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 20),

                                // Sign Up Prompt
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      "Don't have an account?",
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: _onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    GestureDetector(
                                      onTap: () => context.go('/register'),
                                      child: const Text(
                                        'Sign up',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: _primary,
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
                    ).animate().fadeIn(duration: 350.ms).scale(
                          begin: const Offset(0.98, 0.98),
                          end: const Offset(1, 1),
                        ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
