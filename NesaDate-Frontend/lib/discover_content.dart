part of 'main.dart';

final List<(String, String, String)> sentDiscoverLikes = [];

final ValueNotifier<int> sentDiscoverLikesRevision = ValueNotifier<int>(0);

// ======================================================
// LIKES SENT SCREEN
//
class LikeSentScreen extends StatelessWidget {
  final (String, String, String) person;

  const LikeSentScreen({super.key, required this.person});

  @override
  Widget build(BuildContext context) {
    final name = person.$1.split(',').first.trim();
    final imageName = name.toLowerCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      body: Stack(
        children: [
          // BACKGROUND DECORATION
          Positioned(
            top: -95,
            right: -75,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                color: const Color(0xFFDCEBFF).withValues(alpha: .65),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: 80,
            left: -110,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                color: const Color(0xFFE3F0FF).withValues(alpha: .8),
                shape: BoxShape.circle,
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 25),
              child: Column(
                children: [
                  // TOP BAR
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.navy.withValues(alpha: .06),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.navy,
                              size: 21,
                            ),
                          ),
                        ),
                        const Spacer(),
                        const Text(
                          'NESADATE',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.5,
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(width: 42),
                      ],
                    ),
                  ),

                  const Spacer(flex: 2),

                  // SMALL LABEL
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: const Color(0xFFE2EDFF)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          color: AppColors.blue,
                          size: 14,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'A LITTLE SPARK',
                          style: TextStyle(
                            color: AppColors.blue,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  // PROFILE PHOTO
                  SizedBox(
                    width: 255,
                    height: 325,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // PHOTO FRAME
                        Positioned.fill(
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF3979C4)
                                      .withValues(alpha: .17),
                                  blurRadius: 30,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(25),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.asset(
                                    'assets/images/people/$imageName.jpg',
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return const ColoredBox(
                                        color: Color(0xFFE5EAF0),
                                        child: Center(
                                          child: Icon(
                                            Icons.person_rounded,
                                            size: 90,
                                            color: Colors.white,
                                          ),
                                        ),
                                      );
                                    },
                                  ),

                                  // PHOTO GRADIENT
                                  const Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    height: 145,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.transparent,
                                            Color(0xCC071C3B),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  // PROFILE DETAILS
                                  Positioned(
                                    left: 19,
                                    right: 15,
                                    bottom: 19,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          person.$1,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 24,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -.4,
                                          ),
                                        ),
                                        const SizedBox(height: 7),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.location_on_rounded,
                                              color: Colors.white70,
                                              size: 14,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                person.$2,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // FLOATING HEART
                        Positioned(
                          top: -19,
                          right: -17,
                          child: Container(
                            width: 59,
                            height: 59,
                            decoration: BoxDecoration(
                              color: AppColors.blue,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFF4F8FF),
                                width: 5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.blue.withValues(alpha: .3),
                                  blurRadius: 15,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.favorite_rounded,
                              color: Colors.white,
                              size: 25,
                            ),
                          ),
                        ),

                        // SMALL DECORATIVE HEART
                        const Positioned(
                          left: -18,
                          top: 55,
                          child: Icon(
                            Icons.favorite_rounded,
                            color: Color(0xFF94C7FF),
                            size: 23,
                          ),
                        ),

                        const Positioned(
                          right: -13,
                          bottom: 68,
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            color: Color(0xFF80B9F8),
                            size: 24,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 36),

                  // SUCCESS TITLE
                  const Text(
                    'LIKE SENT!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 29,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text.rich(
                    TextSpan(
                      style: const TextStyle(
                        color: AppColors.grey,
                        fontSize: 13,
                        height: 1.6,
                      ),
                      children: [
                        const TextSpan(text: 'You just showed interest in '),
                        TextSpan(
                          text: name,
                          style: const TextStyle(
                            color: AppColors.blue,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const TextSpan(text: '.'),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Hopefully, this is the beginning of a\n'
                    'beautiful connection. 💙',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF8995A8),
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),

                  const Spacer(flex: 2),

                  // BUTTON
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Continue Discovering',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(width: 9),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 13),

                  const Text(
                    'One like could be the start of something special.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFA1AAB8), fontSize: 10),
                  ),

                  const SizedBox(height: 22),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DiscoverContent extends StatefulWidget {
  const DiscoverContent({super.key});
  @override
  State<DiscoverContent> createState() => _DiscoverContentState();
}

class _DiscoverContentState extends State<DiscoverContent> {
  int person = 0;

  List<PublicProfileData> _profiles = const [];
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _page = 1;
  int _lastPage = 1;
  final Set<int> _likedIds = {};

  @override
  void initState() {
    super.initState();
    profileRevision.addListener(_onProfileChanged);
    _loadDiscover();
  }

  Future<void> _loadDiscover({bool append = false}) async {
    if (!append) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      if (_loadingMore || _page >= _lastPage) return;
      _loadingMore = true;
    }

    try {
      final result = await socialService.discover(
        page: append ? _page + 1 : 1,
        perPage: 15,
      );
      if (!mounted) return;

      final visible = result.items
          .where((profile) => !profile.profileHidden)
          .toList();
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = null;
        _page = result.currentPage;
        _lastPage = result.lastPage;
        if (append) {
          final knownIds = _profiles.map((p) => p.userId).toSet();
          _profiles = [
            ..._profiles,
            ...visible.where((p) => !knownIds.contains(p.userId)),
          ];
        } else {
          _profiles = visible;
          person = 0;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (_profiles.isEmpty) {
          _error = error is ApiException
              ? error.message
              : 'Tidak dapat memuat Discover. Coba lagi.';
        }
      });
    }
  }

  void _advance() {
    setState(() => person++);
    final currentPeople = people;
    if (currentPeople.isNotEmpty &&
        person >= currentPeople.length - 2 &&
        _page < _lastPage) {
      _loadDiscover(append: true);
    }
  }

  PublicProfileData? get _currentProfile {
    if (_profiles.isEmpty) return null;
    return _profiles[person % _profiles.length];
  }

  void _openDetail() {
    final profile = _currentProfile;
    if (profile == null) return;
    showPublicProfileDetail(
      context,
      profile,
      onBlocked: () {
        if (!mounted) return;
        setState(() {
          _profiles = _profiles
              .where((candidate) => candidate.userId != profile.userId)
              .toList();
          if (_profiles.isNotEmpty && person >= _profiles.length) {
            person = 0;
          }
        });
      },
    );
  }

  Future<void> _likeCurrent() async {
    final profile = _currentProfile;
    if (profile == null) return;

    final messenger = ScaffoldMessenger.of(context);

    if (_likedIds.contains(profile.userId)) {
      messenger.showSnackBar(const SnackBar(content: Text('Sudah disukai.')));
      _advance();
      return;
    }

    try {
      final result = await socialService.likeUser(profile.userId);
      _likedIds.add(profile.userId);

      final likedPerson = (
        profile.displayName,
        profile.locationLabel,
        profile.campusName ?? '',
      );
      final alreadyLiked = sentDiscoverLikes.any(
        (item) => item.$1 == likedPerson.$1,
      );
      if (!alreadyLiked) {
        sentDiscoverLikes.add(likedPerson);
        sentDiscoverLikesRevision.value++;
      }

      if (!mounted) return;
      if (result.matched) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Match! Kalian saling menyukai.')),
        );
      }
      _advance();
      go(context, LikeSentScreen(person: likedPerson));
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Tidak dapat mengirim suka. Coba lagi.')),
      );
    }
  }

  Future<void> _passCurrent() async {
    final profile = _currentProfile;
    if (profile == null) return;

    final messenger = ScaffoldMessenger.of(context);
    var passed = true;
    try {
      await socialService.passUser(profile.userId);
    } catch (_) {
      passed = false;
    }

    if (!mounted) return;
    setState(() {
      _profiles = _profiles
          .where((candidate) => candidate.userId != profile.userId)
          .toList();
      if (_profiles.isNotEmpty && person >= _profiles.length) {
        person = 0;
      }
    });

    if (!passed) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Pass gagal disimpan di server.')),
      );
    }
  }

  void _onProfileChanged() {
    if (mounted) {
      setState(() {
        person = 0;
      });
    }
  }

  @override
  void dispose() {
    profileRevision.removeListener(_onProfileChanged);
    super.dispose();
  }

  List<(String, String, String)> get people {
    return _profiles
        .map(
          (profile) => (
            profile.displayName,
            profile.locationLabel,
            profile.campusName ?? '',
          ),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final currentPeople = people;

    if (currentPeople.isEmpty) {
      if (_loading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (_error != null) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => _loadDiscover(),
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        );
      }
      return const Center(child: Text('Belum ada profil tersedia'));
    }
    final data = currentPeople[person % currentPeople.length];
    final height = MediaQuery.sizeOf(context).height;
    return Container(
      color: AppColors.discoverBg,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: height * .67,
            child: const ColoredBox(color: AppColors.blue),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 26, 18, 8),
                  child: Center(
                    child: Text(
                      'Discover',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(26, 8, 26, 10),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          left: -18,
                          top: 24,
                          bottom: 24,
                          child: Container(
                            width: 42,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .55),
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                        ),
                        Positioned(
                          right: -18,
                          top: 24,
                          bottom: 24,
                          child: Container(
                            width: 42,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .55),
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(color: Colors.white, width: 4),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x26003770),
                                blurRadius: 18,
                                offset: Offset(0, 10),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Builder(
                                  builder: (context) {
                                    final imageName = data.$1
                                        .split(',')
                                        .first
                                        .trim()
                                        .toLowerCase();

                                    return Image.asset(
                                      'assets/images/people/$imageName.jpg',
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      height: double.infinity,
                                      errorBuilder:
                                          (context, error, stackTrace) {
                                            return const ColoredBox(
                                              color: Color(0xFFE5EAF0),
                                              child: Center(
                                                child: Icon(
                                                  Icons.person,
                                                  size: 90,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            );
                                          },
                                    );
                                  },
                                ),

                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    padding: const EdgeInsets.fromLTRB(
                                      22,
                                      80,
                                      22,
                                      24,
                                    ),
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.transparent,
                                          Color(0xB3000000),
                                        ],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        GestureDetector(
                                          onTap: _openDetail,
                                          child: Text(
                                            data.$1,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 32,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.4,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          data.$2,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 13,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: .22,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color: Colors.white.withValues(
                                                alpha: .6,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            data.$3,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 112),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _action(Icons.close_rounded, _passCurrent),

                      _action(Icons.favorite_rounded, _likeCurrent),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 72,
      height: 72,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x22003770),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Icon(icon, color: AppColors.blue, size: 42),
    ),
  );
}
