part of 'main.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    try {
      // Backend registration returns no token; the user logs in next.
      // Password must be at least 8 characters (backend rule).
      await sessionController.register(
        name: _name.text.trim(),
        email: _email.text.trim().toLowerCase(),
        password: _password.text,
        passwordConfirmation: _confirm.text,
      );
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Registrasi berhasil. Silakan login dan verifikasi email kamu.',
          ),
        ),
      );
      _goToLogin();
    } catch (error) {
      if (!mounted) return;
      final message = error is ApiException
          ? error.message
          : 'Registrasi gagal. Silakan coba lagi.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _goToLogin() {
    final navigator = Navigator.of(context);

    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;

    return Scaffold(
      backgroundColor: AppColors.blue,
      body: Column(
        children: [
          // HEADER
          SizedBox(
            height: height * .29,
            child: Stack(
              children: [
                Positioned.fill(
                  child: NesaHeaderBackdrop(
                    height: height * .29,
                    bottomLeftFactor: 1,
                    bottomRightFactor: 1,
                  ),
                ),
                const SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(24, 0, 24, 18),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        BrandLogo(size: 150),
                        SizedBox(height: 8),
                        Text(
                          'Create your account',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // FORM
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(46)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(26, 32, 26, 28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      const Text(
                        'Create your account',
                        style: TextStyle(
                          fontSize: 24,
                          color: Color(0xFFC4C4C4),
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),

                      const SizedBox(height: 24),

                      // FULL NAME
                      NDField(
                        'Full Name',
                        icon: Icons.person_outline,
                        controller: _name,
                        validator: (v) {
                          final value = v?.trim() ?? '';

                          if (value.isEmpty) {
                            return 'Nama wajib diisi';
                          }

                          if (value.length < 2) {
                            return 'Nama minimal 2 karakter';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 15),

                      // EMAIL
                      NDField(
                        'Email Address',
                        icon: Icons.mail_outline,
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) {
                          final value = v?.trim().toLowerCase() ?? '';

                          if (value.isEmpty) {
                            return 'Email wajib diisi';
                          }

                          if (!RegExp(r'^[a-zA-Z0-9._%+-]+@mhs\.unesa\.ac\.id$')
                              .hasMatch(value)) {
                            return 'Gunakan email @mhs.unesa.ac.id';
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
                        obscure: _obscurePassword,
                        suffix: IconButton(
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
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

                          if (v.length < 8) {
                            return 'Password minimal 8 karakter';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 15),

                      // CONFIRM PASSWORD
                      NDField(
                        'Re enter Password',
                        icon: Icons.lock,
                        controller: _confirm,
                        obscure: _obscureConfirm,
                        suffix: IconButton(
                          onPressed: () {
                            setState(() {
                              _obscureConfirm = !_obscureConfirm;
                            });
                          },
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: const Color(0xFFB9B9B9),
                            size: 20,
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Konfirmasi password wajib diisi';
                          }

                          if (v != _password.text) {
                            return 'Password tidak cocok';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 28),

                      // SIGN UP BUTTON
                      NDButton(
                        _busy ? 'Memproses…' : 'Sign up',
                        onTap: _register,
                        height: 53,
                        textSize: 14,
                      ),

                      const SizedBox(height: 24),

                      const _SignupOrDivider(),

                      const SizedBox(height: 20),

                      // GOOGLE BUTTON
                      const _SignupGoogleButton(),

                      const SizedBox(height: 26),

                      // LOGIN LINK
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Have an account? ',
                            style: TextStyle(
                              color: Color(0xFFC4C4C4),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          GestureDetector(
                            onTap: _goToLogin,
                            child: const Text(
                              'Login',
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
          ),
        ],
      ),
    );
  }
}

// DIVIDER
class _SignupOrDivider extends StatelessWidget {
  const _SignupOrDivider();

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
class _SignupGoogleButton extends StatelessWidget {
  const _SignupGoogleButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 53,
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
