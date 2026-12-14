part of 'main.dart';

class PhotoProfileScreen extends StatefulWidget {
  const PhotoProfileScreen({super.key});

  @override
  State<PhotoProfileScreen> createState() => _PhotoProfileScreenState();
}

class _PhotoProfileScreenState extends State<PhotoProfileScreen> {
  final ImagePicker _picker = ImagePicker();

  Uint8List? _bytes;
  String? _pickedPath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _bytes = AppState.photoBytes;
  }

  Future<void> _pickImage() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 900,
        imageQuality: 85,
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();

      if (!mounted) return;

      setState(() {
        _bytes = bytes;
        _pickedPath = file.path;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memilih foto. Silakan coba lagi.')),
      );
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);

    AppState.photoBytes = _bytes;

    if (_bytes != null) {
      AppState.photoAsset = null;
    }

    // Simpan foto secara permanen (lokal dulu, tidak pernah hilang).
    await AppState.saveProfile();

    // Upload the picked photo as the server avatar (best-effort; the
    // local copy above remains authoritative on failure).
    var avatarUploaded = _pickedPath == null;
    if (_pickedPath != null) {
      try {
        await profileService.uploadAvatar(_pickedPath!);
        avatarUploaded = true;
      } catch (_) {
        avatarUploaded = false;
      }
    }

    if (!mounted) return;

    try {
      // Final onboarding step: the backend only stamps
      // profile_completed_at when this endpoint is called with a complete
      // profile; login routing relies on that timestamp.
      final completed = await profileService.completeOnboarding();
      await AppState.applyProfileData(completed);
      if (!avatarUploaded && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profil tersimpan. Foto tetap lokal (upload gagal).'),
          ),
        );
      }
    } on ApiException catch (error) {
      if (!mounted) return;

      if (error.isValidation) {
        final details = error.fieldErrors.entries
            .map((entry) => '${entry.key}: ${entry.value.join(' ')}')
            .join('\n');
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Profil belum lengkap'),
            content: SingleChildScrollView(
              child: Text(
                details.isNotEmpty ? details : error.message,
                style: const TextStyle(fontSize: 14),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Kembali'),
              ),
            ],
          ),
        );
        if (mounted) setState(() => _saving = false);
        return;
      }

      // Network/server failure: local profile (incl. photo) is already
      // saved; warn and continue instead of trapping the user here.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Profil tersimpan lokal. Penyelesaian onboarding di server gagal, coba lagi nanti.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) => OnboardScaffold(
    title: 'Photo Profile',
    subtitle: 'Pilih foto profil yang ingin kamu\ntampilkan di Discover.',
    step: 4,
    action: 'save',
    onNext: _save,
    content: Column(
      children: [
        const SizedBox(height: 34),
        LayoutBuilder(
          builder: (context, constraints) {
            final size = math.min(336.0, constraints.maxWidth);

            return SizedBox(
              height: size,
              child: Center(
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.blue, width: 4),
                        color: const Color(0xFFF2F8FF),
                      ),
                      child: ClipOval(
                        child: _bytes != null
                            ? Image.memory(_bytes!, fit: BoxFit.cover)
                            : Container(
                                color: const Color(0xFFF2F8FF),
                                child: const Icon(
                                  Icons.person_rounded,
                                  size: 120,
                                  color: AppColors.blue,
                                ),
                              ),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: AppColors.blue,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x22000000),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 26),
        _step(4),
      ],
    ),
  );
}
