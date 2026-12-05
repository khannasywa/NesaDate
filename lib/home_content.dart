part of 'main.dart';

class HomeContent extends StatelessWidget {
  const HomeContent({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.homeBg,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // HEADER
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 17),
              child: Row(
                children: [
                  const NesaMark(size: 37, color: AppColors.navy),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'NesaDate',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                          ),
                        ),
                        ValueListenableBuilder<int>(
                          valueListenable: profileRevision,
                          builder: (context, revision, child) {
                            final name = AppState.nickname.trim();
                            return Text(
                              'Hello, ${name.isEmpty ? 'there' : name} 👋',
                              style: const TextStyle(
                                color: Color(0xFF8295A9),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => go(context, const NotificationScreen()),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.notifications_none_rounded,
                          color: AppColors.navy,
                          size: 23,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // MAIN CONTENT
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 130),
                physics: const BouncingScrollPhysics(),
                children: [
                  const _WelcomeBanner(),

                  const SizedBox(height: 28),

                  // ORGANIZATION
                  _HomeSectionTitle(
                    title: 'Organisasi Luar Daerah',
                    subtitle: 'Connect beyond your campus',
                    icon: Icons.groups_rounded,
                    onTap: () => go(
                      context,
                      OrganizationDirectoryScreen(
                        title: 'Organisasi Luar Daerah',
                        subtitle: 'Meet communities from different regions',
                        organizations: _outsideOrganizations,
                      ),
                    ),
                  ),

                  const SizedBox(height: 15),

                  SizedBox(
                    height: 190,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      physics: const BouncingScrollPhysics(),
                      children: const [
                        OrgCard(
                          'Stopia',
                          'Himpunan Mahasiswa Jabodetabek UNESA',
                          username: '@stopia.unesa',
                          colors: [Color(0xFF477DA9), Color(0xFF91C3FD)],
                        ),
                        OrgCard(
                          'Nabasa',
                          'Komunitas Mahasiswa Bandung UNESA',
                          username: '@nabasa.unesa',
                          colors: [Color(0xFF6D9BB9), Color(0xFFB5D8F1)],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 30),

                  // PEOPLE
                  _HomeSectionTitle(
                    title: 'People You May Know',
                    subtitle: 'Discover students around you',
                    icon: Icons.favorite_outline_rounded,
                    onTap: () => go(context, const MainShell(initial: 2)),
                  ),

                  const SizedBox(height: 15),

                  ValueListenableBuilder<int>(
                    valueListenable: profileRevision,
                    builder: (context, revision, child) {
                      final preference = AppState.connectionPreference;

                      final List<List<String>> profiles;

                      if (preference == 'Boy') {
                        profiles = [
                          ['Evan, 20', 'UNESA Kampus 1 Ketintang'],
                          ['Dimas, 20', 'UNESA Kampus 2'],
                          ['Rei, 21', 'UNESA Kampus 1 Ketintang'],
                        ];
                      } else if (preference == 'Girl') {
                        profiles = [
                          ['Bunga, 19', 'UNESA Kampus 1 Ketintang'],
                          ['Anna, 20', 'UNESA Kampus 2'],
                          ['Hanni, 21', 'UNESA Kampus 2 Lidah Wetan'],
                        ];
                      } else {
                        profiles = [
                          ['Evan, 20', 'UNESA Kampus 1 Ketintang'],
                          ['Bunga, 19', 'UNESA Kampus 2'],
                          ['Azka, 20', 'UNESA Kampus 1 Ketintang'],
                        ];
                      }

                      return SizedBox(
                        height: 247,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          physics: const BouncingScrollPhysics(),
                          children: profiles
                              .map(
                                (profile) => PersonCard(profile[0], profile[1]),
                              )
                              .toList(),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 30),

                  // EXPLORE
                  _HomeSectionTitle(
                    title: 'Explore UNESA',
                    subtitle: 'Find communities and new interests',
                    icon: Icons.explore_outlined,
                    onTap: () => go(
                      context,
                      OrganizationDirectoryScreen(
                        title: 'Explore UNESA',
                        subtitle: 'Discover communities around UNESA',
                        organizations: _exploreOrganizations,
                      ),
                    ),
                  ),

                  const SizedBox(height: 15),

                  SizedBox(
                    height: 190,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      physics: const BouncingScrollPhysics(),
                      children: const [
                        OrgCard(
                          'SRE Unesa',
                          'Society of Renewable Energy UNESA',
                          username: '@sre_unesa',
                          colors: [Color(0xFF58A995), Color(0xFFA9D9CB)],
                        ),
                        OrgCard(
                          'BEM Unesa',
                          'Badan Eksekutif Mahasiswa UNESA',
                          username: '@bem_unesa',
                          colors: [Color(0xFFE3AD64), Color(0xFFF4D9A9)],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 37),

                  // FOOTER
                  Center(
                    child: Column(
                      children: [
                        const NesaMark(size: 29, color: AppColors.navy),
                        const SizedBox(height: 9),
                        const Text(
                          'Meet, Match, Make Memories',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Make your campus life more meaningful.',
                          style: TextStyle(
                            color: Color(0xFF91A5BB),
                            fontSize: 9,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'NesaDate © 2026',
                          style: TextStyle(
                            color: Color(0xFF9EADBD),
                            fontSize: 9,
                          ),
                        ),
                      ],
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

// ======================================================
// ORGANIZATION DATA
// ======================================================

const List<OrganizationInfo> _outsideOrganizations = [
  OrganizationInfo(
    name: 'Stopia',
    description: 'Himpunan Mahasiswa Jabodetabek UNESA',
    username: '@stopia.unesa',
    category: 'Organisasi Luar Daerah',
    colors: [Color(0xFF477DA9), Color(0xFF91C3FD)],
  ),
  OrganizationInfo(
    name: 'Nabasa',
    description: 'Komunitas Mahasiswa Bandung UNESA',
    username: '@nabasa.unesa',
    category: 'Organisasi Luar Daerah',
    colors: [Color(0xFF6D9BB9), Color(0xFFB5D8F1)],
  ),
];

const List<OrganizationInfo> _exploreOrganizations = [
  OrganizationInfo(
    name: 'SRE Unesa',
    description: 'Society of Renewable Energy UNESA',
    username: '@sre_unesa',
    category: 'Komunitas Kampus',
    colors: [Color(0xFF58A995), Color(0xFFA9D9CB)],
  ),
  OrganizationInfo(
    name: 'BEM Unesa',
    description: 'Badan Eksekutif Mahasiswa UNESA',
    username: '@bem_unesa',
    category: 'Organisasi Kampus',
    colors: [Color(0xFFE3AD64), Color(0xFFF4D9A9)],
  ),
];

// ======================================================
// WELCOME BANNER
// ======================================================

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 205,
      padding: const EdgeInsets.fromLTRB(19, 17, 8, 17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE7EFF8)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D003770),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.pale,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'YOUR CAMPUS COMPANION',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 7.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Find Your People,\nFind Your Place.',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 21,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 9),
                const Text(
                  'Temukan teman baru dan komunitas yang sesuai dengan minatmu.',
                  style: TextStyle(
                    color: Color(0xFF71869C),
                    fontSize: 9.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            flex: 5,
            child: Image.asset(
              'assets/images/illustrations/welcome_phone.png',
              fit: BoxFit.contain,
              alignment: Alignment.center,
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// SECTION TITLE
// ======================================================

class _HomeSectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _HomeSectionTitle({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: AppColors.navy, size: 20),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF8499AE), fontSize: 9),
              ),
            ],
          ),
        ),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
              child: Row(
                children: const [
                  Text(
                    'See all',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 5),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 10,
                    color: AppColors.navy,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
