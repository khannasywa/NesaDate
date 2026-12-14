part of 'main.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _restoreFailed = false;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final startedAt = DateTime.now();
    await sessionController.restoreSession();

    final elapsed = DateTime.now().difference(startedAt);
    const minimumSplash = Duration(milliseconds: 1600);
    if (elapsed < minimumSplash) {
      await Future.delayed(minimumSplash - elapsed);
    }

    if (!mounted) return;

    // Network/server failure during restore is not a sign-out: the token
    // is kept, so offer a retry instead of dropping the user at login.
    if (sessionController.status == SessionStatus.restoreFailed) {
      setState(() => _restoreFailed = true);
      return;
    }
    setState(() => _restoreFailed = false);

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => sessionController.isAuthenticated
            ? const MainShell()
            : const LoginScreen(),
      ),
    );
  }

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    await _restoreSession();
    if (mounted) setState(() => _retrying = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_restoreFailed) {
      return const Scaffold(
        backgroundColor: AppColors.blue,
        body: ColoredBox(
          color: AppColors.blue,
          child: Center(child: BrandLogo(size: 188)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.blue,
      body: ColoredBox(
        color: AppColors.blue,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandLogo(size: 150),
                const SizedBox(height: 24),
                const Text(
                  'Tidak dapat terhubung ke server. Sesi kamu tetap tersimpan — coba lagi.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _retrying ? null : _retry,
                  child: Text(_retrying ? 'Mencoba…' : 'Coba lagi'),
                ),
                TextButton(
                  onPressed: _retrying
                      ? null
                      : () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                        ),
                  child: const Text(
                    'Ke login',
                    style: TextStyle(color: Colors.white),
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
