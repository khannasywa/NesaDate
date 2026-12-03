part of 'main.dart';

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
      ('Nathan, 20', 'Surabaya, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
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
                        final matchedName = data.$1;

                        setState(() => person++);

                        go(context, MatchedScreen(matchedName: matchedName));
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
