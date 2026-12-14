part of 'main.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _faculty = TextEditingController();
  final _program = TextEditingController();

  final Color _blue = const Color(0xFF579BEF);
  final Color _navy = const Color(0xFF19365D);
  final Color _background = const Color(0xFFF7F9FD);

  final List<String> _campusOptions = [
    'Unesa Kampus 1, Ketintang',
    'Unesa Kampus 2, Lidah Wetan',
    'Unesa Kampus 3, Magetan',
    'Unesa Kampus 4, Gedangan',
    'Unesa Kampus 5, Magetan',
    'Unesa Kampus 6, Pacet',
    'Unesa Kampus 7, IKN',
    'Unesa Kampus 8, Manyar',
    'Unesa Kampus 9, Kawung',
    'Unesa Kampus 10, Teratai',
    'Unesa Kampus 11, Prigen',
  ];

  String? _photoPath;

  String _gender = 'Girl';
  String _preference = 'Boy';
  String _campus = 'Unesa Kampus 1, Ketintang';
  List<CampusRef> _serverCampuses = const [];
  int? _selectedCampusId;

  List<String> get _displayCampuses => _serverCampuses.isNotEmpty
      ? _serverCampuses.map((c) => c.name).toList()
      : _campusOptions;
  final List<String> _hobbyOptions = const [
    'Music',
    'Movies & Series',
    'Gaming',
    'Photography',
    'Traveling',
    'Sports',
    'Reading',
    'Cooking',
    'Art & Design',
    'Fitness',
    'Technology',
    'Cafe Hopping',
    'Dancing',
    'Singing',
  ];

  late Set<String> _selectedHobbies;
  Uint8List? _photoBytes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();

    _name.text = AppState.nickname;
    _age.text = AppState.age;
    _faculty.text = AppState.faculty;
    _program.text = AppState.program;

    _gender = AppState.gender;
    _preference = AppState.connectionPreference;

    _campus = AppState.campus.isEmpty
        ? 'Unesa Kampus 1, Ketintang'
        : AppState.campus;

    if (!_campusOptions.contains(_campus)) {
      _campusOptions.add(_campus);
    }

    _photoBytes = AppState.photoBytes;
    _selectedHobbies = AppState.interests.toSet();
    _selectedCampusId = AppState.campusId;

    _loadCampuses();
  }

  Future<void> _loadCampuses() async {
    try {
      final campuses = await profileService.getCampuses();
      if (!mounted || campuses.isEmpty) return;

      setState(() {
        _serverCampuses = campuses;
        CampusRef? match;
        if (AppState.campusId != null) {
          final byId = campuses.where((c) => c.id == AppState.campusId);
          if (byId.isNotEmpty) match = byId.first;
        }
        match ??= campuses.where((c) => c.name == _campus).firstOrNull;
        if (match != null) {
          _campus = match.name;
          _selectedCampusId = match.id;
        }
      });
    } catch (_) {
      // Keep the local campus list; saving then omits campus_id.
    }
  }

  Future<void> _pickProfilePhoto() async {
    final picker = ImagePicker();

    final image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      imageQuality: 90,
    );

    if (image == null) return;

    final bytes = await image.readAsBytes();

    if (!mounted) return;

    setState(() {
      _photoBytes = bytes;
      _photoPath = image.path;
    });
  }

  Future<void> _save() async {
    if (_saving) return;

    final name = _name.text.trim();
    final age = _age.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama panggilan tidak boleh kosong.')),
      );
      return;
    }

    final parsedAge = int.tryParse(age);

    if (age.isNotEmpty &&
        (parsedAge == null || parsedAge < 1 || parsedAge > 120)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan umur yang valid.')),
      );
      return;
    }
    if (_selectedHobbies.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih minimal 2 hobi terlebih dahulu.')),
      );
      return;
    }

    setState(() => _saving = true);

    String? serverGender(String local) => switch (local) {
      'Boy' || 'male' => 'male',
      'Girl' || 'female' => 'female',
      _ => null,
    };

    String? serverPreference(String local) => switch (local) {
      'Boy' || 'male' => 'male',
      'Girl' || 'female' => 'female',
      'Both' || 'Everyone' || 'everyone' => 'everyone',
      _ => null,
    };

    void saveLocalProfile() {
      AppState.nickname = name;
      AppState.age = age;
      AppState.gender = _gender;
      AppState.connectionPreference = _preference;
      AppState.campus = _campus;
      AppState.campusId = _selectedCampusId;
      AppState.faculty = _faculty.text.trim();
      AppState.program = _program.text.trim();
      AppState.interests = _hobbyOptions
          .where((hobby) => _selectedHobbies.contains(hobby))
          .toList();
      AppState.photoBytes = _photoBytes;
      AppState.photoAsset = null;
    }

    try {
      // Server profile fields. campus_id is sent only when the selection
      // resolved to a real server campus (never guessed from local names).
      // A newly picked photo is uploaded via POST /profile/avatar below.
      final payload = <String, dynamic>{
        'nickname': name,
        'age': parsedAge,
        'faculty': _faculty.text.trim().isEmpty ? null : _faculty.text.trim(),
        'study_program': _program.text.trim().isEmpty
            ? null
            : _program.text.trim(),
      };
      final mappedGender = serverGender(_gender);
      if (mappedGender != null) payload['gender'] = mappedGender;
      final mappedPreference = serverPreference(_preference);
      if (mappedPreference != null) {
        payload['connection_preference'] = mappedPreference;
      }
      if (_selectedCampusId != null) {
        payload['campus_id'] = _selectedCampusId;
      }

      final updated = await profileService.updateProfile(payload);
      await AppState.applyProfileData(updated);

      // Avatar upload for a newly picked photo (best-effort: the local
      // photo is kept either way, but only a successful upload is
      // reported as synced).
      var avatarUploaded = _photoPath == null;
      if (_photoPath != null) {
        try {
          await profileService.uploadAvatar(_photoPath!);
          avatarUploaded = true;
        } catch (_) {
          avatarUploaded = false;
        }
      }

      // Interests sync is best-effort on top of the profile update.
      try {
        final refs = await profileService.getInterests();
        final ids = refs
            .where((ref) => _selectedHobbies.contains(ref.name))
            .map((ref) => ref.id)
            .toList();
        final afterInterests = await profileService.updateInterests(ids);
        await AppState.applyProfileData(afterInterests);
      } catch (_) {
        AppState.interests = _hobbyOptions
            .where((hobby) => _selectedHobbies.contains(hobby))
            .toList();
      }

      AppState.campus = _campus;
      AppState.photoBytes = _photoBytes;
      AppState.photoAsset = null;

      await AppState.saveProfile();

      profilePhotoNotifier.value = AppState.photoBytes;
      profileRevision.value++;

      if (!mounted) return;

      if (!avatarUploaded) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Profil tersimpan. Foto tetap di perangkat ini (upload foto gagal).',
            ),
          ),
        );
        return;
      }

      Navigator.pop(context);
    } on ApiException catch (error) {
      if (!mounted) return;

      if (error.isValidation) {
        final details = error.fieldErrors.values
            .expand((messages) => messages)
            .join(' ');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              details.isNotEmpty
                  ? details
                  : 'Gagal menyimpan profil: ${error.message}',
            ),
          ),
        );
        return;
      }

      // Network/server failure: persist locally, never wipe the edits.
      saveLocalProfile();
      await AppState.saveProfile();
      profilePhotoNotifier.value = AppState.photoBytes;
      profileRevision.value++;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tersimpan lokal. Sinkronisasi server gagal, coba lagi nanti.',
          ),
        ),
      );
      Navigator.pop(context);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // HEADER SECTION
  Widget_sectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: _navy,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(color: Color(0xFF929EAE), fontSize: 11),
          ),
        ],
      ),
    );
  }

  // CARD CONTAINER
  Widget _sectionCard({
    required String title,
    required String subtitle,
    required Widget child,
    IconData? icon,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: const Color(0xFFEDF1F7)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF19365D).withOpacity(.035),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 35,
                  height: 35,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF3FF),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: _blue, size: 18),
                ),
                const SizedBox(width: 11),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: _navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFF9AA5B4),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          child,
        ],
      ),
    );
  }

  // MODERN TEXT FIELD
  Widget _inputField({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: _navy,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: TextStyle(
            color: _navy,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFFB2BBC8), fontSize: 12),
            prefixIcon: Icon(icon, color: _blue, size: 19),
            filled: true,
            fillColor: const Color(0xFFF8FAFD),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: Color(0xFFEDF1F7)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: BorderSide(color: _blue, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  // PROFILE PHOTO
  Widget _buildPhoto() {
    return Container(
      width: 126,
      height: 126,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [_blue, const Color(0xFFFFB8D2)]),
        boxShadow: [
          BoxShadow(
            color: _blue.withOpacity(.20),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipOval(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(3),
          child: ClipOval(
            child: _photoBytes != null
                ? Image.memory(
                    _photoBytes!,
                    fit: BoxFit.cover,
                    width: 118,
                    height: 118,
                  )
                : AppState.photoAsset != null && AppState.photoAsset!.isNotEmpty
                ? Image.asset(
                    AppState.photoAsset!,
                    fit: BoxFit.cover,
                    width: 118,
                    height: 118,
                    errorBuilder: (_, __, ___) =>
                        Icon(Icons.person, size: 65, color: _blue),
                  )
                : Icon(Icons.person, size: 65, color: _blue),
          ),
        ),
      ),
    );
  }

  Widget _photoSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 23),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: const Color(0xFFEDF1F7)),
      ),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              _buildPhoto(),
              GestureDetector(
                onTap: _pickProfilePhoto,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _blue,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.white,
                    size: 17,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            _name.text.isEmpty ? 'Your Profile' : _name.text,
            style: TextStyle(
              color: _navy,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Make your profile more interesting!',
            style: TextStyle(color: Color(0xFF929EAE), fontSize: 11),
          ),
          const SizedBox(height: 13),
          GestureDetector(
            onTap: _pickProfilePhoto,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3FF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.edit_rounded, size: 13, color: _blue),
                  const SizedBox(width: 6),
                  Text(
                    'Change Photo',
                    style: TextStyle(
                      color: _blue,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // SELECTABLE OPTIONS
  Widget _choiceItem({
    required String title,
    required String value,
    required String selected,
    required ValueChanged<String> onSelected,
  }) {
    final isSelected = selected == value;

    return Expanded(
      child: GestureDetector(
        onTap: () => onSelected(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 3),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFFEAF3FF)
                : const Color(0xFFF9FAFC),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: isSelected ? _blue : const Color(0xFFEDF1F7),
              width: isSelected ? 1.4 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 17,
                color: isSelected ? _blue : const Color(0xFFB8C1CD),
              ),
              const SizedBox(height: 5),
              Text(
                title,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? _blue : const Color(0xFF718096),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // CAMPUS DROPDOWN
  Widget _buildCampusDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFEDF1F7)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _campus,
          isExpanded: true,
          borderRadius: BorderRadius.circular(15),
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: _blue),
          items: _displayCampuses.map((campus) {
            return DropdownMenuItem<String>(
              value: campus,
              child: Text(
                campus,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: _navy,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _campus = value;
                _selectedCampusId = _serverCampuses
                    .where((c) => c.name == value)
                    .map((c) => c.id)
                    .firstOrNull;
              });
            }
          },
        ),
      ),
    );
  }

  // HOBBIES SELECTION
  Widget _buildHobbyChoices() {
    return Wrap(
      spacing: 9,
      runSpacing: 10,
      children: _hobbyOptions.map((hobby) {
        final isSelected = _selectedHobbies.contains(hobby);

        return GestureDetector(
          onTap: () {
            setState(() {
              if (isSelected) {
                _selectedHobbies.remove(hobby);
              } else {
                _selectedHobbies.add(hobby);
              }
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFFEAF3FF)
                  : const Color(0xFFF8FAFD),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isSelected ? _blue : const Color(0xFFEDF1F7),
                width: isSelected ? 1.4 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isSelected) ...[
                  Icon(Icons.check_rounded, size: 14, color: _blue),
                  const SizedBox(width: 5),
                ],
                Text(
                  hobby,
                  style: TextStyle(
                    color: isSelected ? _blue : const Color(0xFF718096),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _faculty.dispose();
    _program.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _navy,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: Text(
          'Edit Profile',
          style: TextStyle(
            color: _navy,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 5, 18, 25),
        children: [
          // PROFILE
          _photoSection(),

          const SizedBox(height: 20),

          // PERSONAL INFORMATION
          _sectionCard(
            title: 'Personal Information',
            subtitle: 'Tell us a little about yourself',
            icon: Icons.person_outline_rounded,
            child: Column(
              children: [
                _inputField(
                  label: 'Nama panggilan',
                  hint: 'Masukkan nama panggilan',
                  icon: Icons.person_outline_rounded,
                  controller: _name,
                ),
                const SizedBox(height: 17),
                _inputField(
                  label: 'Umur',
                  hint: 'Masukkan umur',
                  icon: Icons.cake_outlined,
                  controller: _age,
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),

          const SizedBox(height: 15),

          // GENDER
          _sectionCard(
            title: 'Gender',
            subtitle: 'Pilih identitas gender kamu',
            icon: Icons.wc_rounded,
            child: Row(
              children: [
                _choiceItem(
                  title: 'Laki-laki',
                  value: 'Boy',
                  selected: _gender,
                  onSelected: (v) => setState(() => _gender = v),
                ),
                const SizedBox(width: 10),
                _choiceItem(
                  title: 'Perempuan',
                  value: 'Girl',
                  selected: _gender,
                  onSelected: (v) => setState(() => _gender = v),
                ),
              ],
            ),
          ),

          const SizedBox(height: 15),

          // CONNECTION PREFERENCE
          _sectionCard(
            title: 'Connection Preference',
            subtitle: 'Kamu tertarik membangun koneksi dengan siapa?',
            icon: Icons.favorite_border_rounded,
            child: Row(
              children: [
                _choiceItem(
                  title: 'Laki-laki',
                  value: 'Boy',
                  selected: _preference,
                  onSelected: (v) => setState(() => _preference = v),
                ),
                const SizedBox(width: 7),
                _choiceItem(
                  title: 'Perempuan',
                  value: 'Girl',
                  selected: _preference,
                  onSelected: (v) => setState(() => _preference = v),
                ),
                const SizedBox(width: 7),
                _choiceItem(
                  title: 'Everyone',
                  value: 'Everyone',
                  selected: _preference,
                  onSelected: (v) => setState(() => _preference = v),
                ),
              ],
            ),
          ),

          const SizedBox(height: 15),

          // CAMPUS INFORMATION
          _sectionCard(
            title: 'Campus Information',
            subtitle: 'Your university information',
            icon: Icons.school_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kampus',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                _buildCampusDropdown(),
                const SizedBox(height: 17),
                _inputField(
                  label: 'Fakultas',
                  hint: 'Masukkan fakultas',
                  icon: Icons.account_balance_outlined,
                  controller: _faculty,
                ),
                const SizedBox(height: 17),
                _inputField(
                  label: 'Program Studi',
                  hint: 'Masukkan program studi',
                  icon: Icons.menu_book_rounded,
                  controller: _program,
                ),
              ],
            ),
          ),

          const SizedBox(height: 15),

          // HOBBIES & INTERESTS
          _sectionCard(
            title: 'Hobbies & Interests',
            subtitle: 'Pilih minimal 2 hobi yang kamu sukai',
            icon: Icons.favorite_border_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHobbyChoices(),

                const SizedBox(height: 13),

                Text(
                  '${_selectedHobbies.length} hobi dipilih',
                  style: TextStyle(
                    color: _blue,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),

      // FIXED SAVE BUTTON
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: _navy.withOpacity(.06),
              blurRadius: 15,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 53,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: _blue,
                disabledBackgroundColor: const Color(0xFFB8D5F5),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_rounded, size: 19),
                        SizedBox(width: 8),
                        Text(
                          'Save Changes',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
