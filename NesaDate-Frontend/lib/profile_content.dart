part of 'main.dart';

// =====================================================
// BLOCKED ACCOUNTS
// =====================================================

final ValueNotifier<List<String>> blockedChatNames =
    ValueNotifier<List<String>>([]);

void addBlockedChat(String name) {
  final cleanName = name.trim();

  if (cleanName.isEmpty) return;

  final alreadyBlocked = blockedChatNames.value.any(
    (item) => item.toLowerCase() == cleanName.toLowerCase(),
  );

  if (!alreadyBlocked) {
    blockedChatNames.value = [...blockedChatNames.value, cleanName];
  }
}

Future<void> removeBlockedChat(String name) async {
  final updated = blockedChatNames.value
      .where((item) => item.toLowerCase() != name.toLowerCase())
      .toList();

  blockedChatNames.value = updated;

  final prefs = await SharedPreferences.getInstance();

  await prefs.setStringList('nesadate_blocked_names', updated);

  final roomId = ChatHistoryStore.roomId(name, false);

  await prefs.setBool('nesadate_blocked_$roomId', false);

  ChatHistoryStore.actionsRevision.value++;
}

class ProfileContent extends StatefulWidget {
  const ProfileContent({super.key});

  @override
  State<ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends State<ProfileContent> {
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();

    profileRevision.addListener(_onProfileChanged);
    profilePhotoNotifier.addListener(_onProfileChanged);

    _loadBlockedAccounts();
    _refreshProfileFromServer();
  }

  /// Refresh the displayed profile from the server (source of truth).
  /// Failures keep the existing local profile untouched.
  Future<void> _refreshProfileFromServer() async {
    try {
      final profile = await profileService.fetchProfile();
      await AppState.applyProfileData(profile);
    } catch (_) {
      // Offline/server error: local profile stays as-is.
    }
  }

  void _onProfileChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  // =====================================================
  // LOAD BLOCKED ACCOUNTS
  // =====================================================

  Future<void> _loadBlockedAccounts() async {
    final prefs = await SharedPreferences.getInstance();

    final names = prefs.getStringList('nesadate_blocked_names') ?? <String>[];

    if (!mounted) return;

    blockedChatNames.value = List<String>.from(names);
  }

  @override
  void dispose() {
    profileRevision.removeListener(_onProfileChanged);
    profilePhotoNotifier.removeListener(_onProfileChanged);
    super.dispose();
  }

  // =====================================================
  // GENDER
  // =====================================================

  bool get _isFemale {
    return [
      'girl',
      'female',
      'perempuan',
      'woman',
    ].contains(AppState.gender.trim().toLowerCase());
  }

  bool get _isMale {
    return [
      'boy',
      'male',
      'laki-laki',
      'lelaki',
      'man',
    ].contains(AppState.gender.trim().toLowerCase());
  }

  String get _genderLabel {
    if (_isFemale) return 'Perempuan';
    if (_isMale) return 'Laki-laki';
    return AppState.gender.isEmpty ? 'Belum diatur' : AppState.gender;
  }

  IconData get _genderIcon {
    if (_isFemale) return Icons.female_rounded;
    if (_isMale) return Icons.male_rounded;
    return Icons.person_rounded;
  }

  // =====================================================
  // PICK PROFILE PHOTO
  // =====================================================

  Future<void> _pickImage() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      imageQuality: 90,
    );

    if (file == null) return;

    final bytes = await file.readAsBytes();

    if (!mounted) return;

    setState(() {
      AppState.photoBytes = bytes;
      AppState.photoAsset = null;
    });

    profilePhotoNotifier.value = bytes;

    await AppState.saveProfile();

    profileRevision.value++;

    // Sync the picked photo to the backend avatar endpoint. The local
    // copy stays either way; a failure is reported honestly instead of
    // pretending the upload succeeded.
    try {
      await profileService.uploadAvatar(file.path);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Foto tersimpan lokal. Upload foto gagal, coba lagi nanti.',
          ),
        ),
      );
    }
  }

  // =====================================================
  // PHOTO PLACEHOLDER
  // =====================================================

  Widget _buildPhotoPlaceholder() {
    return Container(
      width: 150,
      height: 150,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [Color(0xFFD8EAFF), Color(0xFF91C3FD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(_genderIcon, color: Colors.white, size: 76),
    );
  }

  // =====================================================
  // PROFILE PHOTO
  // =====================================================

  Widget _buildProfilePhoto() {
    Widget image;

    if (AppState.photoBytes != null) {
      image = Image.memory(
        AppState.photoBytes!,
        fit: BoxFit.cover,
        width: 150,
        height: 150,
      );
    } else if (AppState.photoAsset != null && AppState.photoAsset!.isNotEmpty) {
      image = Image.asset(
        AppState.photoAsset!,
        fit: BoxFit.cover,
        width: 150,
        height: 150,
        errorBuilder: (context, error, stackTrace) {
          return _buildPhotoPlaceholder();
        },
      );
    } else {
      image = _buildPhotoPlaceholder();
    }

    return ClipOval(child: SizedBox(width: 150, height: 150, child: image));
  }

  // =====================================================
  // LOGOUT
  // =====================================================

  void _showLogoutDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Logout',
          style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy),
        ),
        content: const Text(
          'Apakah kamu yakin ingin keluar dari akun?',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              Navigator.pop(dialogContext);

              await sessionController.logout();

              navigator.pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: const Text(
              'Logout',
              style: TextStyle(color: Color(0xFFE05252)),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // DELETE ACCOUNT
  // =====================================================

  void _showDeleteAccountDialog() {
    final passwordController = TextEditingController();
    var busy = false;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Hapus Akun',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Akun kamu akan dihapus permanen dan semua sesi dicabut. Tindakan ini tidak dapat dibatalkan.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 14),
              NDField(
                'Password',
                icon: Icons.lock_outline,
                controller: passwordController,
                obscure: true,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      final password = passwordController.text;
                      if (password.isEmpty) return;
                      final navigator = Navigator.of(context);
                      setDialogState(() => busy = true);
                      try {
                        await sessionController.deleteAccount(password);
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                        if (!mounted) return;
                        navigator.pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                          (route) => false,
                        );
                      } catch (error) {
                        if (dialogContext.mounted) {
                          setDialogState(() => busy = false);
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(
                              content: Text(
                                error is ApiException
                                    ? error.message
                                    : 'Gagal menghapus akun.',
                              ),
                            ),
                          );
                        }
                      }
                    },
              child: Text(
                busy ? 'Menghapus…' : 'Hapus Akun',
                style: const TextStyle(color: Color(0xFFE05252)),
              ),
            ),
          ],
        ),
      ),
    ).whenComplete(passwordController.dispose);
  }

  // =====================================================
  // HOBBY CHIP
  // =====================================================

  Widget _buildInterest(String interest) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF5FF),
        borderRadius: BorderRadius.circular(25),
      ),
      child: Text(
        interest,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFF528FDE),
        ),
      ),
    );
  }

  // =====================================================
  // SECTION TITLE
  // =====================================================

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 5, bottom: 12, top: 5),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: AppColors.navy,
        ),
      ),
    );
  }

  // =====================================================
  // SETTINGS ITEM
  // =====================================================

  Widget _buildSettingItem({
    required IconData icon,
    required String title,
    VoidCallback? onTap,
    bool isLogout = false,
  }) {
    final color = isLogout ? const Color(0xFFE05252) : const Color(0xFF579BEF);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isLogout
                      ? const Color(0xFFFFF0F0)
                      : const Color(0xFFF0F6FF),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 21, color: color),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: isLogout
                        ? const Color(0xFFE05252)
                        : const Color(0xFF343E50),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!isLogout)
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFB4C5D9),
                  size: 23,
                ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // MAIN BUILD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final interests = AppState.interests.toList();

    final nickname = AppState.nickname.trim().isEmpty
        ? 'Your Name'
        : AppState.nickname.trim();

    final age = AppState.age.trim();

    final genderColor = _isFemale
        ? const Color(0xFFD58ACB)
        : const Color(0xFF579BEF);

    final genderBackground = _isFemale
        ? const Color(0xFFFCF0FA)
        : const Color(0xFFEAF3FF);

    return Container(
      color: const Color(0xFFF5F8FE),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // HEADER MINIMALIS
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 17, 22, 15),
              child: Row(
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5F1FF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Color(0xFF579BEF),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Profile',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Let others get to know you better!',
                          style: TextStyle(
                            color: Color(0xFF91A1B5),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // MAIN CONTENT
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(17, 12, 17, 120),
                children: [
                  // =====================================
                  // PROFILE CARD
                  // =====================================

                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF8EABD0)
                              .withValues(alpha: 0.10),
                          blurRadius: 20,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // PROFILE PHOTO
                        Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFB7D8FF),
                                  width: 2.5,
                                ),
                              ),
                              child: _buildProfilePhoto(),
                            ),

                            // CAMERA BUTTON
                            GestureDetector(
                              onTap: _pickImage,
                              child: Container(
                                width: 43,
                                height: 43,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF78B6F8),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.12,
                                      ),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 13),

                        GestureDetector(
                          onTap: _pickImage,
                          child: const Text(
                            'Change profile photo',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF579BEF),
                            ),
                          ),
                        ),

                        const SizedBox(height: 19),

                        // NAME AND GENDER
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                age.isEmpty ? nickname : '$nickname, $age',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // GENDER BADGE
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: genderBackground,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _genderIcon,
                                    color: genderColor,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _genderLabel,
                                    style: TextStyle(
                                      color: genderColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 9),

                        // CAMPUS
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              color: Color(0xFF8FA5BF),
                              size: 16,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                AppState.campus.isEmpty
                                    ? 'Universitas Negeri Surabaya'
                                    : AppState.campus,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF8997A9),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 23),

                        // MY HOBBIES
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'My Hobbies',
                            style: TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        if (interests.isNotEmpty)
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 9,
                            runSpacing: 10,
                            children: interests
                                .map((interest) => _buildInterest(interest))
                                .toList(),
                          )
                        else
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Belum ada hobi yang dipilih',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF9AA6B5),
                              ),
                            ),
                          ),

                        const SizedBox(height: 25),

                        // EDIT PROFILE
                        SizedBox(
                          width: double.infinity,
                          height: 49,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              go(context, const EditProfileScreen());
                            },
                            icon: const Icon(Icons.edit_rounded, size: 17),
                            label: const Text(
                              'Edit Profile',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF78B6F8),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // =====================================
                  // SETTINGS
                  // =====================================
                  _buildSectionTitle('Account & Settings'),

                  Container(
                    padding: const EdgeInsets.fromLTRB(15, 10, 15, 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF8EABD0)
                              .withValues(alpha: 0.08),
                          blurRadius: 15,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        _buildSettingItem(
                          icon: Icons.accessibility_new_rounded,
                          title: 'Your activity',
                          onTap: () => go(
                            context,
                            const SettingsDetailScreen(title: 'Your activity'),
                          ),
                        ),
                        _buildSettingItem(
                          icon: Icons.access_time_rounded,
                          title: 'Time management',
                          onTap: () => go(
                            context,
                            const SettingsDetailScreen(
                              title: 'Time management',
                            ),
                          ),
                        ),
                        _buildSettingItem(
                          icon: Icons.lock_outline_rounded,
                          title: 'Profile privacy',
                          onTap: () => go(
                            context,
                            const SettingsDetailScreen(
                              title: 'Profile privacy',
                            ),
                          ),
                        ),
                        _buildSettingItem(
                          icon: Icons.block_rounded,
                          title: 'Blocked',
                          onTap: () => go(
                            context,
                            const SettingsDetailScreen(title: 'Blocked'),
                          ),
                        ),
                        _buildSettingItem(
                          icon: Icons.favorite_border_rounded,
                          title: 'Favorite',
                          onTap: () => go(
                            context,
                            const SettingsDetailScreen(title: 'Favorite'),
                          ),
                        ),
                        _buildSettingItem(
                          icon: Icons.volume_off_rounded,
                          title: 'Muted',
                          onTap: () => go(
                            context,
                            const SettingsDetailScreen(title: 'Muted'),
                          ),
                        ),
                        _buildSettingItem(
                          icon: Icons.devices_rounded,
                          title: 'Device Permissions',
                          onTap: () => go(
                            context,
                            const SettingsDetailScreen(
                              title: 'Device Permissions',
                            ),
                          ),
                        ),
                        _buildSettingItem(
                          icon: Icons.info_outline_rounded,
                          title: 'About NesaDate',
                          onTap: () => go(
                            context,
                            const SettingsDetailScreen(title: 'About NesaDate'),
                          ),
                        ),

                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 7),
                          child: Divider(color: Color(0xFFEEF2F7), height: 1),
                        ),

                        _buildSettingItem(
                          icon: Icons.logout_rounded,
                          title: 'Logout',
                          isLogout: true,
                          onTap: _showLogoutDialog,
                        ),
                        _buildSettingItem(
                          icon: Icons.delete_forever_rounded,
                          title: 'Hapus Akun',
                          isLogout: true,
                          onTap: _showDeleteAccountDialog,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  const Center(
                    child: Text(
                      'Made with love for NesaDate 💙',
                      style: TextStyle(
                        color: Color(0xFFA5B5C9),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// SETTINGS DETAIL SCREEN
// =====================================================

// =====================================================
// SETTINGS DETAIL SCREEN
// =====================================================

class SettingsDetailScreen extends StatelessWidget {
  final String title;

  const SettingsDetailScreen({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FE),
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: AppColors.navy,
        elevation: 0,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: title == 'Blocked'
          ? const _ServerBlockedAccountsContent()
          : title == 'Profile privacy'
          ? const _ProfilePrivacySettings()
          : title == 'Your activity'
          ? const _NotificationSettings()
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Text(
                  'Halaman $title',
                  style: const TextStyle(fontSize: 20, color: AppColors.navy),
                ),
              ),
            ),
    );
  }
}

// =====================================================
// BLOCKED ACCOUNTS CONTENT
// =====================================================

class _BlockedAccountsContent extends StatelessWidget {
  const _BlockedAccountsContent();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<String>>(
      valueListenable: blockedChatNames,
      builder: (context, blockedNames, child) {
        if (blockedNames.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5F1FF),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Icon(
                      Icons.block_rounded,
                      size: 45,
                      color: Color(0xFF78B6F8),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'No Blocked Accounts',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Accounts you block will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Color(0xFF91A1B5)),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(18),
          itemCount: blockedNames.length,
          separatorBuilder: (_, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final name = blockedNames[index];

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF8EABD0).withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: const Color(0xFFE5F1FF),
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: const TextStyle(
                        color: Color(0xFF579BEF),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Blocked account',
                          style: TextStyle(
                            color: Color(0xFF91A1B5),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await removeBlockedChat(name);

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('$name has been unblocked.'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF579BEF),
                    ),
                    child: const Text(
                      'Unblock',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// =====================================================
// SERVER-BACKED SETTINGS (Profile privacy / notifications)
// =====================================================

class _SettingsToggleTile extends StatelessWidget {
  const _SettingsToggleTile({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(title, style: const TextStyle(fontSize: 14)),
      value: value,
      onChanged: onChanged,
      activeThumbColor: AppColors.blue,
    );
  }
}

class _ServerSettingsScaffold extends StatelessWidget {
  const _ServerSettingsScaffold({
    required this.loading,
    required this.failed,
    required this.onRetry,
    required this.child,
  });

  final bool loading;
  final bool failed;
  final VoidCallback onRetry;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Tidak dapat memuat pengaturan. Periksa koneksi kamu.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.navy),
              ),
              const SizedBox(height: 14),
              FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    }
    return child;
  }
}

class _ProfilePrivacySettings extends StatefulWidget {
  const _ProfilePrivacySettings();

  @override
  State<_ProfilePrivacySettings> createState() =>
      _ProfilePrivacySettingsState();
}

class _ProfilePrivacySettingsState extends State<_ProfilePrivacySettings> {
  AppSettings? _settings;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final settings = await settingsService.fetch();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _update(Map<String, dynamic> payload) async {
    final previous = _settings;
    try {
      final updated = await settingsService.update(payload);
      if (!mounted) return;
      setState(() => _settings = updated);
    } catch (error) {
      if (!mounted) return;
      setState(() => _settings = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException
                ? error.message
                : 'Gagal menyimpan pengaturan.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    return _ServerSettingsScaffold(
      loading: _loading,
      failed: _failed,
      onRetry: _load,
      child: settings == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                ListTile(
                  title: const Text('Visibilitas profil'),
                  trailing: DropdownButton<String>(
                    value: settings.profileVisibility ?? 'public',
                    items: const [
                      DropdownMenuItem(value: 'public', child: Text('Publik')),
                      DropdownMenuItem(value: 'campus', child: Text('Kampus')),
                      DropdownMenuItem(
                        value: 'matches',
                        child: Text('Matches'),
                      ),
                      DropdownMenuItem(value: 'private', child: Text('Privat')),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(
                        () => _settings = AppSettings(
                          profileVisibility: value,
                          showAge: settings.showAge,
                          showCampus: settings.showCampus,
                          showOnlineStatus: settings.showOnlineStatus,
                          allowMessages: settings.allowMessages,
                          allowStoryReplies: settings.allowStoryReplies,
                        ),
                      );
                      _update({'profile_visibility': value});
                    },
                  ),
                ),
                _SettingsToggleTile(
                  title: 'Tampilkan umur',
                  value: settings.showAge ?? true,
                  onChanged: (value) {
                    setState(
                      () => _settings = AppSettings(
                        profileVisibility: settings.profileVisibility,
                        showAge: value,
                        showCampus: settings.showCampus,
                        showOnlineStatus: settings.showOnlineStatus,
                        allowMessages: settings.allowMessages,
                        allowStoryReplies: settings.allowStoryReplies,
                      ),
                    );
                    _update({'show_age': value});
                  },
                ),
                _SettingsToggleTile(
                  title: 'Tampilkan kampus',
                  value: settings.showCampus ?? true,
                  onChanged: (value) {
                    setState(
                      () => _settings = AppSettings(
                        profileVisibility: settings.profileVisibility,
                        showAge: settings.showAge,
                        showCampus: value,
                        showOnlineStatus: settings.showOnlineStatus,
                        allowMessages: settings.allowMessages,
                        allowStoryReplies: settings.allowStoryReplies,
                      ),
                    );
                    _update({'show_campus': value});
                  },
                ),
                _SettingsToggleTile(
                  title: 'Tampilkan status online',
                  value: settings.showOnlineStatus ?? true,
                  onChanged: (value) {
                    setState(
                      () => _settings = AppSettings(
                        profileVisibility: settings.profileVisibility,
                        showAge: settings.showAge,
                        showCampus: settings.showCampus,
                        showOnlineStatus: value,
                        allowMessages: settings.allowMessages,
                        allowStoryReplies: settings.allowStoryReplies,
                      ),
                    );
                    _update({'show_online_status': value});
                  },
                ),
                ListTile(
                  title: const Text('Siapa yang bisa mengirim pesan'),
                  trailing: DropdownButton<String>(
                    value: settings.allowMessages ?? 'everyone',
                    items: const [
                      DropdownMenuItem(value: 'everyone', child: Text('Semua')),
                      DropdownMenuItem(
                        value: 'matches',
                        child: Text('Matches'),
                      ),
                      DropdownMenuItem(
                        value: 'nobody',
                        child: Text('Tidak ada'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      _update({'allow_messages': value});
                    },
                  ),
                ),
                _SettingsToggleTile(
                  title: 'Izinkan balasan story',
                  value: settings.allowStoryReplies ?? true,
                  onChanged: (value) => _update({'allow_story_replies': value}),
                ),
              ],
            ),
    );
  }
}

class _NotificationSettings extends StatefulWidget {
  const _NotificationSettings();

  @override
  State<_NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<_NotificationSettings> {
  AppSettings? _settings;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final settings = await settingsService.fetch();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _update(Map<String, dynamic> payload) async {
    final previous = _settings;
    try {
      final updated = await settingsService.update(payload);
      if (!mounted) return;
      setState(() => _settings = updated);
    } catch (error) {
      if (!mounted) return;
      setState(() => _settings = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException
                ? error.message
                : 'Gagal menyimpan pengaturan.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    return _ServerSettingsScaffold(
      loading: _loading,
      failed: _failed,
      onRetry: _load,
      child: settings == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                _SettingsToggleTile(
                  title: 'Notifikasi like',
                  value: settings.notifyLikes ?? true,
                  onChanged: (value) => _update({'notify_likes': value}),
                ),
                _SettingsToggleTile(
                  title: 'Notifikasi match',
                  value: settings.notifyMatches ?? true,
                  onChanged: (value) => _update({'notify_matches': value}),
                ),
                _SettingsToggleTile(
                  title: 'Notifikasi pesan',
                  value: settings.notifyMessages ?? true,
                  onChanged: (value) => _update({'notify_messages': value}),
                ),
                _SettingsToggleTile(
                  title: 'Notifikasi komunitas',
                  value: settings.notifyCommunity ?? true,
                  onChanged: (value) => _update({'notify_community': value}),
                ),
              ],
            ),
    );
  }
}

// =====================================================
// SERVER-BACKED BLOCKED ACCOUNTS
// =====================================================

class _ServerBlockedAccountsContent extends StatefulWidget {
  const _ServerBlockedAccountsContent();

  @override
  State<_ServerBlockedAccountsContent> createState() =>
      _ServerBlockedAccountsContentState();
}

class _ServerBlockedAccountsContentState
    extends State<_ServerBlockedAccountsContent> {
  List<BlockedUserEntry> _entries = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final result = await socialService.blockedUsers(perPage: 50);
      if (!mounted) return;
      setState(() {
        _entries = result.items;
        _loading = false;
      });
      // Unify the legacy name-based list with the server list.
      blockedChatNames.value = result.items
          .map((entry) => entry.nickname)
          .whereType<String>()
          .where((name) => name.isNotEmpty)
          .toList();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _unblock(BlockedUserEntry entry) async {
    try {
      await socialService.unblockUser(entry.userId);
      if (!mounted) return;
      setState(
        () => _entries = _entries
            .where((item) => item.userId != entry.userId)
            .toList(),
      );
      final name = entry.nickname;
      if (name != null && name.isNotEmpty) {
        await removeBlockedChat(name);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${name ?? 'Pengguna'} telah dibuka blokirnya.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException ? error.message : 'Gagal membuka blokir.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      // Server unavailable: fall back to the legacy local list untouched.
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Daftar server tidak dapat dimuat. Menampilkan daftar lokal.',
                    style: TextStyle(color: Color(0xFF91A1B5), fontSize: 12),
                  ),
                ),
                TextButton(onPressed: _load, child: const Text('Coba lagi')),
              ],
            ),
          ),
          const Expanded(child: _BlockedAccountsContent()),
        ],
      );
    }
    if (_entries.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No Blocked Accounts',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Accounts you block will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF91A1B5)),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(18),
      itemCount: _entries.length,
      separatorBuilder: (_, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final entry = _entries[index];
        final name = entry.nickname ?? 'Pengguna';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF8EABD0).withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFFE5F1FF),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: const TextStyle(
                    color: Color(0xFF579BEF),
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.reason ?? 'Blocked account',
                      style: const TextStyle(
                        color: Color(0xFF91A1B5),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _unblock(entry),
                child: const Text(
                  'Unblock',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
