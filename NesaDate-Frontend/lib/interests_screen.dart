part of 'main.dart';

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  late Set<String> selected;

  final List<String> hobbies = const [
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

  List<InterestRef> _serverInterests = const [];
  final Set<int> _selectedIds = {};
  bool _loading = true;
  bool _saving = false;

  List<String> get _displayHobbies => _serverInterests.isNotEmpty
      ? _serverInterests.map((interest) => interest.name).toList()
      : hobbies;

  @override
  void initState() {
    super.initState();
    selected = AppState.interests.toSet();
    _loadInterests();
  }

  Future<void> _loadInterests() async {
    try {
      final interests = await profileService.getInterests();
      if (!mounted || interests.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      setState(() {
        _serverInterests = interests;
        _selectedIds
          ..clear()
          ..addAll(
            interests
                .where((interest) => selected.contains(interest.name))
                .map((interest) => interest.id),
          );
        _loading = false;
      });
    } catch (_) {
      // Keep the local fallback list; saving then stays local-only.
      if (mounted) setState(() => _loading = false);
    }
  }

  void _saveLocal() {
    AppState.interests = _displayHobbies
        .where((hobby) => selected.contains(hobby))
        .toList();
  }

  Future<void> _next() async {
    if (_saving) return;

    if (selected.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih minimal 2 hobi terlebih dahulu'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_serverInterests.isEmpty) {
      _saveLocal();
      await AppState.saveProfile();
      if (mounted) go(context, const PhotoProfileScreen());
      return;
    }

    setState(() => _saving = true);
    try {
      final updated = await profileService.updateInterests(
        _selectedIds.toList(),
      );
      await AppState.applyProfileData(updated);
      if (mounted) go(context, const PhotoProfileScreen());
    } on ApiException catch (error) {
      if (!mounted) return;

      if (error.isValidation) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
        return;
      }

      _saveLocal();
      await AppState.saveProfile();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tersimpan lokal. Sinkronisasi server gagal, coba lagi nanti.',
          ),
        ),
      );
      go(context, const PhotoProfileScreen());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _skip() {
    _saveLocal();
    go(context, const PhotoProfileScreen());
  }

  @override
  Widget build(BuildContext context) => OnboardScaffold(
    title: 'Your Interests',
    subtitle: 'Temukan kesamaan dengan orang lain',
    step: 3,
    action: 'next',
    onNext: _next,
    onSkip: _skip,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        const Text(
          'Pilih minimal 2 hobi yang kamu sukai:',
          style: TextStyle(
            color: AppColors.navy,
            fontWeight: FontWeight.w700,
            fontSize: 18,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 18),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else
          Wrap(
            spacing: 12,
            runSpacing: 11,
            children: [
              for (final hobby in _displayHobbies)
                _hobbyChip(
                  hobby,
                  active: selected.contains(hobby),
                  onTap: () {
                    setState(() {
                      if (selected.contains(hobby)) {
                        selected.remove(hobby);
                      } else {
                        selected.add(hobby);
                      }
                      _selectedIds
                        ..clear()
                        ..addAll(
                          _serverInterests
                              .where(
                                (interest) => selected.contains(interest.name),
                              )
                              .map((interest) => interest.id),
                        );
                    });
                  },
                ),
            ],
          ),
        _step(3),
      ],
    ),
  );

  Widget _hobbyChip(
    String label, {
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 30),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.chipBg : AppColors.chipIdleBg,
          borderRadius: BorderRadius.circular(21),
          border: Border.all(
            color: active ? AppColors.chipBorder : AppColors.chipIdleBorder,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            color: active ? AppColors.chipText : AppColors.grey,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}
