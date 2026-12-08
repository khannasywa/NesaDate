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

  @override
  void initState() {
    super.initState();
    profileRevision.addListener(_onProfileChanged);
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
    final preference = AppState.connectionPreference;

    final boys = <(String, String, String)>[
      ('Evan, 20', 'Surabaya, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
      ('Elvano, 21', 'Sidoarjo, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
      ('Rafka, 20', 'Malang, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
      ('Alvaro, 21', 'Surabaya, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
      ('Arsen, 20', 'Gresik, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
      ('Keanu, 22', 'Surabaya, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
      ('Naufal, 20', 'Sidoarjo, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
      ('Rayhan, 21', 'Malang, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
      ('Farel, 20', 'Mojokerto, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
      ('Davin, 21', 'Surabaya, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
      ('Rafael, 22', 'Gresik, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
      ('Adrian, 20', 'Sidoarjo, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
      ('Zayyan, 21', 'Surabaya, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
      ('Axcel, 20', 'Malang, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
      ('Revan, 21', 'Surabaya, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
    ];
    final girls = <(String, String, String)>[
      ('Nabila, 21', 'Cimahi, Jawa Barat', 'UNESA Kampus 1 Ketintang'),
      ('Juliana, 20', 'Bandung, Jawa Barat', 'UNESA Kampus 2 Lidah Wetan'),
      ('Aurel, 19', 'Surabaya, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
      ('Keisha, 20', 'Malang, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
      ('Anindya, 21', 'Sidoarjo, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
      ('Celine, 19', 'Gresik, Jawa Timur', 'UNESA Kampus 3 Moestopo'),
      ('Safira, 20', 'Yogyakarta, DI Yogyakarta', 'UNESA Kampus 2 Lidah Wetan'),
      ('Nadine, 21', 'Semarang, Jawa Tengah', 'UNESA Kampus 1 Ketintang'),
      ('Clarissa, 20', 'Malang, Jawa Timur', 'UNESA Kampus 3 Moestopo'),
      ('Tiara, 19', 'Mojokerto, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
    ];

    if (preference == 'Boy') {
      return boys;
    }

    if (preference == 'Girl') {
      return girls;
    }

    return [...boys, ...girls];
  }

  @override
  Widget build(BuildContext context) {
    final currentPeople = people;
    if (currentPeople.isEmpty) {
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
                                        Text(
                                          data.$1,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 32,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.4,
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
                      _action(
                        Icons.close_rounded,
                        () => setState(() => person++),
                      ),

                      _action(Icons.favorite_rounded, () {
                        final likedPerson = data;

                        final alreadyLiked = sentDiscoverLikes.any(
                          (item) => item.$1 == likedPerson.$1,
                        );

                        if (!alreadyLiked) {
                          sentDiscoverLikes.add(likedPerson);
                          sentDiscoverLikesRevision.value++;
                        }

                        setState(() => person++);

                        go(context, LikeSentScreen(person: likedPerson));
                      }),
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
