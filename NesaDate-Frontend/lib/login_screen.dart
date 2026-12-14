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

  Future<void> _showForgotDialog() async {
    final emailController = TextEditingController(text: _email.text.trim());
    var sending = false;

    final resetRequested = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Lupa Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Masukkan email akun kamu. Jika terdaftar, tautan reset akan dikirim.',
              ),
              const SizedBox(height: 14),
              NDField(
                'Email Address',
                icon: Icons.mail_outline,
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: sending
                  ? null
                  : () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () async {
                final email = emailController.text.trim();
                if (email.isEmpty) return;
                setDialogState(() => sending = true);
                try {
                  await sessionController.forgotPassword(email);
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext, true);
                  }
                } catch (error) {
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(
                        content: Text(
                          error is ApiException
                              ? error.message
                              : 'Gagal mengirim permintaan reset.',
                        ),
                      ),
                    );
                  }
                } finally {
                  if (dialogContext.mounted) {
                    setDialogState(() => sending = false);
                  }
                }
              },
              child: Text(sending ? 'Mengirim…' : 'Kirim tautan'),
            ),
          ],
        ),
      ),
    );

    emailController.dispose();

    if (!mounted) return;
    if (resetRequested == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Jika email terdaftar, tautan reset password telah dikirim. Cek email kamu.',
          ),
        ),
      );
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResetPasswordScreen(initialEmail: _email.text.trim()),
        ),
      );
    }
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

                                  const SizedBox(height: 6),

                                  // FORGOT PASSWORD
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _showForgotDialog(),
                                      child: const Text(
                                        'Lupa password?',
                                        style: TextStyle(
                                          color: AppColors.blue,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 4),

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

/// Password reset with the broker token from the reset email. The email
/// link's token can be pasted here (no deep-link handling is configured);
/// the backend revokes all sessions on success, so the user logs in again.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _token.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await sessionController.resetPassword(
        token: _token.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
        passwordConfirmation: _confirmation.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password berhasil diubah. Silakan login kembali.'),
        ),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException
                ? error.message
                : 'Reset password gagal. Coba lagi.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pale,
      appBar: AppBar(
        backgroundColor: AppColors.pale,
        foregroundColor: AppColors.navy,
        elevation: 0,
        title: const Text('Reset Password'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(26, 12, 26, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Masukkan token dari email reset, email akun, dan password baru kamu.',
                  style: TextStyle(color: Color(0xFF8FA3B8), fontSize: 14),
                ),
                const SizedBox(height: 22),
                NDField(
                  'Email Address',
                  icon: Icons.mail_outline,
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Email wajib diisi'
                      : null,
                ),
                const SizedBox(height: 15),
                NDField(
                  'Token reset',
                  icon: Icons.key_outlined,
                  controller: _token,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Token wajib diisi'
                      : null,
                ),
                const SizedBox(height: 15),
                NDField(
                  'Password baru',
                  icon: Icons.lock_outline,
                  controller: _password,
                  obscure: true,
                  validator: (v) {
                    if (v == null || v.length < 8) {
                      return 'Password minimal 8 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 15),
                NDField(
                  'Konfirmasi password',
                  icon: Icons.lock_outline,
                  controller: _confirmation,
                  obscure: true,
                  validator: (v) =>
                      v != _password.text ? 'Konfirmasi tidak sama' : null,
                ),
                const SizedBox(height: 24),
                NDButton(
                  _busy ? 'Memproses…' : 'Reset Password',
                  onTap: _submit,
                  height: 53,
                  textSize: 14,
                ),
              ],
            ),
          ),
        ),
      ),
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
