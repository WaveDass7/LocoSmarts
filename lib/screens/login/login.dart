import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../home/HomeShell.dart';
import 'email_auth.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  String? _error;

  late AnimationController _controller;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  late AnimationController _bgController;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fade = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutExpo,
    );

    _slide = Tween<Offset>(
      begin: const Offset(0, .2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutExpo,
      ),
    );

    _controller.forward();

    /// subtle background drift
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    _bgController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ------------------
  Future<void> _login() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (!email.contains("@")) {
      setState(() {
        _error = "Enter a valid email";
        _loading = false;
      });
      return;
    }

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const HomeShell()),
      );
    } on FirebaseAuthException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      setState(() {
        _error = "Login failed. Try again.";
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          /// 🌈 HARD full-screen base gradient
          SizedBox(
            width: size.width,
            height: size.height,
            child: AnimatedBuilder(
              animation: _bgController,
              builder: (_, __) {
                final t = _bgController.value;

                return Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-1 + t * .4, -1),
                      end: Alignment(1, 1 - t * .4),
                      colors: [
                        scheme.primary.withOpacity(.35),
                        scheme.secondary.withOpacity(.22),
                        scheme.surface,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          /// glowing blobs
          Positioned(
            top: -120,
            left: -80,
            child: _GlowBlob(
              color: scheme.primary.withOpacity(.35),
              size: 280,
            ),
          ),
          Positioned(
            bottom: -140,
            right: -100,
            child: _GlowBlob(
              color: scheme.secondary.withOpacity(.28),
              size: 300,
            ),
          ),

          /// CONTENT
          FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: _slide,
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    children: [
                      const SizedBox(height: 30),

                      /// logo
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: .9, end: 1),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.elasticOut,
                        child: Image.asset(
                          "assets/images/app_logo.png",
                          height: 120,
                        ),
                        builder: (_, scale, child) =>
                            Transform.scale(
                              scale: scale,
                              child: child,
                            ),
                      ),

                      const SizedBox(height: 26),

                      Text(
                        "Welcome to Loco",
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        "Bhagat Technovations Pvt Ltd",
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),

                      const SizedBox(height: 22),

                      /// MARKETING NOTES
                      _SafetyNotesCard(scheme: scheme),

                      const SizedBox(height: 26),

                      /// LOGIN CARD
                      _LoginCard(
                        scheme: scheme,
                        emailController: _emailController,
                        passwordController: _passwordController,
                        error: _error,
                        loading: _loading,
                        onLogin: _login,
                      ),

                      const SizedBox(height: 28),

                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                              const CreateAccountScreen(),
                            ),
                          );
                        },
                        child: Text(
                          "Create an account",
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ------------------------------
/// Glow Blob Widget
/// ------------------------------
class _GlowBlob extends StatelessWidget {
  final Color color;
  final double size;

  const _GlowBlob({
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color,
            Colors.transparent,
          ],
        ),
      ),
    );
  }
}

/// ------------------------------
/// Safety Notes Card
/// ------------------------------
class _SafetyNotesCard extends StatelessWidget {
  final ColorScheme scheme;

  const _SafetyNotesCard({required this.scheme});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: scheme.surface.withOpacity(.8),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: scheme.outline.withOpacity(.15),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Smarter Child-Safety Shoes",
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _bullet("Real-time location tracking"),
              _bullet("Safe-zone alerts & geofencing"),
              _bullet("Emergency SOS triggers"),
              _bullet("Designed to help prevent child abduction"),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(Icons.check_circle,
              size: 18, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

/// ------------------------------
/// Login Card Widget
/// ------------------------------
class _LoginCard extends StatelessWidget {
  final ColorScheme scheme;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final String? error;
  final bool loading;
  final VoidCallback onLogin;

  const _LoginCard({
    required this.scheme,
    required this.emailController,
    required this.passwordController,
    required this.error,
    required this.loading,
    required this.onLogin,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: scheme.surface.withOpacity(.85),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: scheme.outline.withOpacity(.15),
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withOpacity(.2),
                blurRadius: 30,
              )
            ],
          ),
          child: Column(
            children: [
              _input("Email", emailController, scheme),
              const SizedBox(height: 16),
              _input(
                "Password",
                passwordController,
                scheme,
                obscure: true,
              ),

              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  error!,
                  style: TextStyle(color: scheme.error),
                ),
              ],

              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: AnimatedSwitcher(
                  duration:
                  const Duration(milliseconds: 300),
                  child: ElevatedButton(
                    key: ValueKey(loading),
                    onPressed: loading ? null : onLogin,
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(16),
                      ),
                    ),
                    child: loading
                        ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                      ),
                    )
                        : const Text("Login"),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _input(
      String hint,
      TextEditingController controller,
      ColorScheme scheme, {
        bool obscure = false,
      }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor:
        scheme.surfaceVariant.withOpacity(.45),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
