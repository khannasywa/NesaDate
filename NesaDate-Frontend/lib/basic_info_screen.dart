part of 'main.dart';

class BasicInfoScreen extends StatefulWidget {
  const BasicInfoScreen({super.key});

  @override
  State<BasicInfoScreen> createState() => _BasicInfoScreenState();
}

class _BasicInfoScreenState extends State<BasicInfoScreen> {
  final _nickname = TextEditingController();
  final _age = TextEditingController();

  String? gender;
  String? interest;

  @override
  void initState() {
    super.initState();

    _nickname.text = AppState.nickname;
    _age.text = AppState.age;

    gender = AppState.gender.isEmpty ? null : AppState.gender;
    interest = AppState.connectionPreference.isEmpty
        ? null
        : AppState.connectionPreference;
  }

  @override
  void dispose() {
    _nickname.dispose();
    _age.dispose();
    super.dispose();
  }

  bool _saving = false;

  String? _serverGender(String? local) => switch (local) {
    'Boy' || 'male' => 'male',
    'Girl' || 'female' => 'female',
    _ => null,
  };

  String? _serverPreference(String? local) => switch (local) {
    'Boy' || 'male' => 'male',
    'Girl' || 'female' => 'female',
    'Both' || 'Everyone' || 'everyone' => 'everyone',
    _ => null,
  };

  Future<bool> _save() async {
    if (_saving) return false;

    final nickname = _nickname.text.trim();
    final ageText = _age.text.trim();
    final parsedAge = int.tryParse(ageText);

    if (nickname.isEmpty ||
        parsedAge == null ||
        parsedAge <= 0 ||
        gender == null ||
        interest == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please complete all Basic Information fields correctly.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }

    setState(() => _saving = true);
    try {
      final updated = await profileService.updateProfile({
        'nickname': nickname,
        'age': parsedAge,
        'gender': _serverGender(gender),
        'connection_preference': _serverPreference(interest),
      });
      await AppState.applyProfileData(updated);
      return true;
    } on ApiException catch (error) {
      if (!mounted) return false;

      if (error.isValidation) {
        final details = error.fieldErrors.values
            .expand((messages) => messages)
            .join(' ');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(details.isNotEmpty ? details : error.message),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return false;
      }

      // Network/server failure: keep the entered values locally so the
      // onboarding flow is not blocked, and warn that sync failed.
      AppState.nickname = nickname;
      AppState.age = ageText;
      AppState.gender = gender!;
      AppState.connectionPreference = interest!;
      await AppState.saveProfile();

      if (!mounted) return true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tersimpan lokal. Sinkronisasi server gagal, coba lagi nanti.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return true;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _next() async {
    if (!await _save()) return;

    if (!mounted) return;

    go(context, const CampusScreen());
  }

  @override
  Widget build(BuildContext context) => OnboardScaffold(
    title: 'Basic Information',
    subtitle: 'Tell us a little about yourself',
    step: 1,
    action: 'next',
    onNext: _next,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 2),

        // NAMA PANGGILAN
        _sectionLabel('01', 'Nama panggilan'),
        const SizedBox(height: 10),

        NDField(
          'Enter your nickname...',
          controller: _nickname,
          compact: true,
          icon: Icons.person_outline_rounded,
        ),

        const SizedBox(height: 23),

        // UMUR
        _sectionLabel('02', 'Berapa umurmu?'),
        const SizedBox(height: 10),

        NDField(
          'Enter your age...',
          controller: _age,
          compact: true,
          keyboardType: TextInputType.number,
          icon: Icons.cake_outlined,
        ),
        const SizedBox(height: 25),

        _sectionLabel('03', 'Apa jenis kelaminmu?'),
        const SizedBox(height: 10),
        const Text(
          'Pilih salah satu yang sesuai dengan dirimu.',
          style: TextStyle(color: Color(0xFF929EAD), fontSize: 11, height: 1.5),
        ),
        const SizedBox(height: 13),

        Row(
          children: [
            Expanded(
              child: _genderOption(
                label: 'Boy',
                subtitle: 'Male',
                icon: Icons.male_rounded,
                selectedColor: const Color(0xFF559CF0),
                selectedBg: const Color(0xFFEAF3FF),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _genderOption(
                label: 'Girl',
                subtitle: 'Female',
                icon: Icons.female_rounded,
                selectedColor: const Color(0xFFD58ACB),
                selectedBg: const Color(0xFFFCF0FA),
              ),
            ),
          ],
        ),

        const SizedBox(height: 26),

        _sectionLabel('04', 'Kamu tertarik menemukan koneksi dengan siapa?'),
        const SizedBox(height: 11),

        DropdownButtonFormField<String>(
          initialValue: interest,
          isExpanded: true,
          hint: const Text('Select your preference'),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.blue,
          ),
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.navy,
            fontWeight: FontWeight.w600,
          ),
          items: const [
            DropdownMenuItem(value: 'Both', child: Text('Everyone')),
            DropdownMenuItem(value: 'Boy', child: Text('Boy')),
            DropdownMenuItem(value: 'Girl', child: Text('Girl')),
          ],
          onChanged: (value) {
            setState(() => interest = value);
          },
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFFF8FAFD),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: Color(0xFFE2EAF4)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: AppColors.blue, width: 1.4),
            ),
          ),
        ),

        const SizedBox(height: 25),

        _step(1),
      ],
    ),
  );

  Widget _sectionLabel(String number, String title) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 25,
          height: 25,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF3FF),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: AppColors.blue,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _genderOption({
    required String label,
    required String subtitle,
    required IconData icon,
    required Color selectedColor,
    required Color selectedBg,
  }) {
    final isSelected = gender == label;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () {
          setState(() => gender = label);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
          decoration: BoxDecoration(
            color: isSelected ? selectedBg : Colors.white,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: isSelected ? selectedColor : const Color(0xFFE6EAF0),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    color: isSelected ? selectedColor : const Color(0xFFABB4C0),
                    size: 24,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    label,
                    style: TextStyle(
                      color: isSelected
                          ? selectedColor
                          : const Color(0xFF929EAD),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: TextStyle(
                  color: isSelected ? selectedColor : const Color(0xFFABB4C0),
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 10),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 19,
                height: 19,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? selectedColor : Colors.transparent,
                  border: Border.all(
                    color: isSelected ? selectedColor : const Color(0xFFD6DDE6),
                    width: 1.3,
                  ),
                ),
                child: isSelected
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 13,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
