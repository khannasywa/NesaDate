part of 'main.dart';

class MainShell extends StatefulWidget {
  final int initial;
  const MainShell({super.key, this.initial = 0});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int index;
  final pages = const [
    HomeContent(),
    LikesContent(),
    DiscoverContent(),
    ChatContent(),
    ProfileContent(),
  ];

  @override
  void initState() {
    super.initState();
    index = widget.initial;
  }

  Future<void> _resendVerification() async {
    try {
      await sessionController.resendVerification();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tautan verifikasi dikirim ulang. Cek email kamu.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mengirim ulang verifikasi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    body: ListenableBuilder(
      listenable: sessionController,
      builder: (context, _) {
        final currentUser = sessionController.user;
        final showVerificationBanner =
            sessionController.isAuthenticated &&
            currentUser != null &&
            !currentUser.isEmailVerified;

        return Column(
          children: [
            if (showVerificationBanner)
              Material(
                color: const Color(0xFFFFF3CD),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Email belum terverifikasi. Verifikasi untuk mengamankan akunmu.',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                      TextButton(
                        onPressed: _resendVerification,
                        child: const Text('Kirim ulang'),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: IndexedStack(index: index, children: pages),
            ),
          ],
        );
      },
    ),
    bottomNavigationBar: NesaBottomNav(
      index: index,
      onTap: (i) => setState(() => index = i),
    ),
  );
}
