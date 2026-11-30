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

  // DAFTAR KAMPUS UNESA 1-11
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

  String _gender = 'Girl';
  String _preference = 'Boy';
  String _campus = 'Unesa Kampus 1, Ketintang';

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

    // Ambil kampus yang sebelumnya sudah tersimpan
    _campus = AppState.campus.isEmpty
        ? 'Unesa Kampus 1, Ketintang'
        : AppState.campus;

    // Pertahankan kampus lama jika tidak ada dalam daftar
    if (!_campusOptions.contains(_campus)) {
      _campusOptions.add(_campus);
    }

    _photoBytes = AppState.photoBytes;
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

    setState(() => _saving = true);

    try {
      // SIMPAN SEMUA DATA PROFIL
      AppState.nickname = name;
      AppState.age = age;
      AppState.gender = _gender;
      AppState.connectionPreference = _preference;

      AppState.campus = _campus;
      AppState.faculty = _faculty.text.trim();
      AppState.program = _program.text.trim();

      AppState.photoBytes = _photoBytes;
      AppState.photoAsset = null;

      // SIMPAN KE SHARED PREFERENCES
      await AppState.saveProfile();
      profilePhotoNotifier.value = AppState.photoBytes;
      profileRevision.value++;
      if (!mounted) return;

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menyimpan profil: $e')));
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _sectionLabel(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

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
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFEAF3FF) : Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF579BEF)
                  : const Color(0xFFE1E8F0),
              width: isSelected ? 1.7 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isSelected) ...[
                const Icon(
                  Icons.check_circle_rounded,
                  size: 15,
                  color: Color(0xFF579BEF),
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? const Color(0xFF579BEF)
                        : const Color(0xFF718096),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoto() {
    return Container(
      width: 126,
      height: 126,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF91C3FD), width: 2),
      ),
      child: ClipOval(
        child: _photoBytes != null
            ? Image.memory(
                _photoBytes!,
                width: 118,
                height: 118,
                fit: BoxFit.cover,
              )
            : AppState.photoAsset != null && AppState.photoAsset!.isNotEmpty
            ? Image.asset(
                AppState.photoAsset!,
                width: 118,
                height: 118,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.person,
                  size: 65,
                  color: Color(0xFF91C3FD),
                ),
              )
            : const Icon(Icons.person, size: 65, color: Color(0xFF91C3FD)),
      ),
    );
  }

  Widget _buildCampusDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE1E8F0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _campus,
          isExpanded: true,
          borderRadius: BorderRadius.circular(15),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Color(0xFF579BEF),
          ),
          hint: const Text('Pilih kampus'),
          items: _campusOptions.map((campus) {
            return DropdownMenuItem<String>(
              value: campus,
              child: Text(
                campus,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.navy,
                  fontWeight: FontWeight.w500,
                ),
              ),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _campus = value);
            }
          },
        ),
      ),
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
      backgroundColor: AppColors.pale,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Edit Profile',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // FOTO PROFIL
          Center(
            child: GestureDetector(
              onTap: _pickProfilePhoto,
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      _buildPhoto(),
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: const BoxDecoration(
                          color: Color(0xFF78B6F8),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Ubah foto profil',
                    style: TextStyle(
                      color: AppColors.blue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 28),

          // NAMA
          _sectionLabel('Nama panggilan'),
          NDField('Nama panggilan', icon: Icons.person, controller: _name),

          const SizedBox(height: 16),

          // UMUR
          _sectionLabel('Umur'),
          NDField(
            'Umur',
            icon: Icons.cake,
            controller: _age,
            keyboardType: TextInputType.number,
          ),

          const SizedBox(height: 20),

          // GENDER
          _sectionLabel('Gender'),
          Row(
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

          const SizedBox(height: 20),

          // PREFERENSI KONEKSI
          _sectionLabel('Tertarik membangun Koneksi dengan'),
          Row(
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

          const SizedBox(height: 20),

          // KAMPUS
          _sectionLabel('Kampus'),
          _buildCampusDropdown(),

          const SizedBox(height: 16),

          // FAKULTAS
          _sectionLabel('Fakultas'),
          NDField('Fakultas', controller: _faculty),

          const SizedBox(height: 16),

          // PROGRAM STUDI
          _sectionLabel('Program studi'),
          NDField('Program studi', controller: _program),

          const SizedBox(height: 30),

          // SAVE
          NDButton(
            _saving ? 'Saving...' : 'Save Changes',
            onTap: _saving ? () {} : _save,
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }
}
