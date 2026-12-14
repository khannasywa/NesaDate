part of 'main.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    try {
      final user = await sessionController.login(
        _email.text.trim(),
        _password.text,
      );
      if (!mounted) return;

      if (!user.isEmailVerified) {
        final resend = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Verifikasi email'),
            content: const Text(
              'Email kamu belum terverifikasi. Kirim ulang tautan verifikasi?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Nanti'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Kirim ulang'),
              ),
            ],
          ),
        );
        if (resend == true) {
          try {
            await sessionController.resendVerification();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Tautan verifikasi dikirim ulang. Cek email kamu.',
                  ),
                ),
              );
            }
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Gagal mengirim ulang verifikasi.'),
                ),
              );
            }
          }
        }
      }

      if (!mounted) return;

      // Returning users with a completed onboarding profile go straight to
      // the main shell; only incomplete profiles continue onboarding.
      final profileCompletedAt = user.profile?['profile_completed_at'];
      final hasCompletedProfile =
          profileCompletedAt != null &&
          profileCompletedAt.toString().isNotEmpty;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) =>
              hasCompletedProfile ? const MainShell() : const BasicInfoScreen(),
        ),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiException
          ? error.message
          : 'Login gagal. Silakan coba lagi.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;

    return Scaffold(
      backgroundColor: AppColors.pale,
      body: Stack(
        children: [
          // BACKGROUND
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: height * .62,
            child: NesaHeaderBackdrop(
              height: height * .62,
              bottomLeftFactor: .76,
              bottomRightFactor: .88,
            ),
          ),

          // CENTERED LOGIN CONTENT
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // LOGO
                        const Padding(
                          padding: EdgeInsets.only(top: 10, bottom: 18),
                          child: BrandLogo(size: 150),
                        ),

                        // LOGIN CARD
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 26),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(22, 36, 22, 24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(32),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x1A003770),
                                  blurRadius: 24,
                                  offset: Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                children: [
                                  const Text(
                                    'Login to join',
                                    style: TextStyle(
                                      fontSize: 24,
                                      color: Color(0xFFC4C4C4),
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                    ),
                                  ),

                                  const SizedBox(height: 28),

                                  // EMAIL
                                  NDField(
                                    'Email Address',
                                    icon: Icons.mail_outline,
                                    controller: _email,
                                    keyboardType: TextInputType.emailAddress,
                                    validator: (v) {
                                      final value =
                                          v?.trim().toLowerCase() ?? '';

                                      if (value.isEmpty) {
                                        return 'Email wajib diisi';
                                      }

                                      if (!RegExp(
                                        r'^[a-zA-Z0-9._%+-]+@mhs\.unesa\.ac\.id$',
                                      ).hasMatch(value)) {
                                        return 'Gunakan email mahasiswa @mhs.unesa.ac.id';
                                      }

                                      return null;
                                    },
                                  ),

                                  const SizedBox(height: 15),

                                  // PASSWORD
                                  NDField(
                                    'Password',
                                    icon: Icons.lock,
                                    controller: _password,
                                    obscure: _obscure,
                                    suffix: IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _obscure = !_obscure;
                                        });
                                      },
                                      icon: Icon(
                                        _obscure
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        color: const Color(0xFFB9B9B9),
                                        size: 20,
                                      ),
                                    ),
                                    validator: (v) {
                                      if (v == null || v.isEmpty) {
                                        return 'Password wajib diisi';
                                      }

                                      return null;
                                    },
                                  ),

                                  const SizedBox(height: 10),

                                  // LOGIN BUTTON
                                  NDButton(
                                    _busy ? 'Memproses…' : 'Login',
                                    onTap: _login,
                                    height: 53,
                                    textSize: 14,
                                  ),

                                  const SizedBox(height: 24),

                                  // DIVIDER
                                  const _LoginOrDivider(),

                                  const SizedBox(height: 20),

                                  // GOOGLE
                                  const _GoogleButton(),

                                  const SizedBox(height: 20),

                                  // REGISTER LINK
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      const Text(
                                        'Belum punya akun? ',
                                        style: TextStyle(
                                          color: Color(0xFF8FA3B8),
                                          fontSize: 14,
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const RegisterScreen(),
                                            ),
                                          );
                                        },
                                        child: const Text(
                                          'Register',
                                          style: TextStyle(
                                            color: AppColors.blue,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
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

                        // TAGLINE
                        const SizedBox(height: 20),

                        RichText(
                          text: const TextSpan(
                            style: TextStyle(
                              color: Color(0xFFC4C4C4),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'PlusJakartaSans',
                            ),
                            children: [
                              TextSpan(text: 'Meet, Match, '),
                              TextSpan(
                                text: 'Make Memories',
                                style: TextStyle(color: AppColors.blue),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// LOGIN DIVIDER
class _LoginOrDivider extends StatelessWidget {
  const _LoginOrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: Color(0xFFDCE5EF), height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'OR',
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const Expanded(child: Divider(color: Color(0xFFDCE5EF), height: 1)),
      ],
    );
  }
}

// GOOGLE BUTTON
class _GoogleButton extends StatelessWidget {
  const _GoogleButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCE8F5), width: 1.2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            'assets/images/icons/google.png',
            width: 23,
            height: 23,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: 12),
          const Text(
            'Continue with Google',
            style: TextStyle(
              color: Color(0xFF45617F),
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFamily: 'PlusJakartaSans',
            ),
          ),
        ],
      ),
    );
  }
}
