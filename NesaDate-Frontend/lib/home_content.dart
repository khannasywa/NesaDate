part of 'main.dart';

class HomeContent extends StatefulWidget {
  const HomeContent({super.key});

  @override
  State<HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<HomeContent> {
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadUnreadCount();
  }

  Future<void> _loadUnreadCount() async {
    try {
      final count = await notificationService.unreadCount();
      if (mounted) setState(() => _unreadCount = count);
    } catch (_) {
      // Badge is best-effort; keep the last known count.
    }
  }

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
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const NotificationScreen(),
                          ),
                        );
                        _loadUnreadCount();
                      },
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.notifications_none_rounded,
                              color: AppColors.navy,
                              size: 23,
                            ),
                          ),
                          if (_unreadCount > 0)
                            Positioned(
                              top: 2,
                              right: 2,
                              child: Container(
                                constraints: const BoxConstraints(
                                  minWidth: 18,
                                  minHeight: 18,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE05252),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(
                                    _unreadCount > 99 ? '99+' : '$_unreadCount',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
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
                          'Komunitas Mahasiswa Batak UNESA',
                          username: '@nabasa.unesa',
                          colors: [Color(0xFF6D9BB9), Color(0xFFB5D8F1)],
                        ),
                        OrgCard(
                          'Imami',
                          'Komunitas Mahasiswa Imami UNESA',
                          username: '@imami.unesa',
                          colors: [Color(0xFF7898C8), Color(0xFFB9D2F3)],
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
                    onTap: () => go(context, const PeopleYouMayKnowScreen()),
                  ),

                  const SizedBox(height: 15),

                  ValueListenableBuilder<int>(
                    valueListenable: profileRevision,
                    builder: (context, revision, child) {
                      final profiles = _peopleYouMayKnowFor(
                        AppState.connectionPreference,
                      ).take(3).toList();

                      return SizedBox(
                        height: 247,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          physics: const BouncingScrollPhysics(),
                          children: profiles
                              .map(
                                (profile) => _HomePersonCard(person: profile),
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
                        OrgCard(
                          'Girl Up',
                          'Komunitas Girl Up UNESA',
                          username: '@girlup.unesa',
                          colors: [Color(0xFF8D87C7), Color(0xFFC9C4F0)],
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
    description: 'Komunitas Mahasiswa Batak UNESA',
    username: '@nabasa.unesa',
    category: 'Organisasi Luar Daerah',
    colors: [Color(0xFF6D9BB9), Color(0xFFB5D8F1)],
  ),
  OrganizationInfo(
    name: 'Imami',
    description: 'Komunitas Mahasiswa Imami UNESA',
    username: '@imami.unesa',
    category: 'Organisasi Luar Daerah',
    colors: [Color(0xFF7898C8), Color(0xFFB9D2F3)],
  ),
  OrganizationInfo(
    name: 'Sasak',
    description: 'Mahasiswa Lombok UNESA',
    username: '@sasak.unesa',
    category: 'Organisasi Luar Daerah',
    colors: [Color(0xFF477DA9), Color(0xFF91C3FD)],
  ),
  OrganizationInfo(
    name: 'Himawari',
    description: 'Himpunan Mahasiswa Kediri UNESA',
    username: '@nabasa.unesa',
    category: 'Organisasi Luar Daerah',
    colors: [Color(0xFF6D9BB9), Color(0xFFB5D8F1)],
  ),
  OrganizationInfo(
    name: 'Formasda',
    description: 'Forum Mahasiswa Sidoarjo UNESA',
    username: '@imami.unesa',
    category: 'Organisasi Luar Daerah',
    colors: [Color(0xFF7898C8), Color(0xFFB9D2F3)],
  ),
  OrganizationInfo(
    name: 'Image',
    description: 'Ikatan Mahasiswa Gresik UNESA',
    username: '@image_unesa',
    category: 'Organisasi Luar Daerah',
    colors: [Color(0xFF6D9BB9), Color(0xFFB5D8F1)],
  ),
  OrganizationInfo(
    name: 'Argabayu',
    description: 'Forum Mahasiswa Nganjuk UNESA',
    username: '@argabayuofficial_',
    category: 'Organisasi Luar Daerah',
    colors: [Color(0xFF7898C8), Color(0xFFB9D2F3)],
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
  OrganizationInfo(
    name: 'Girl Up',
    description: 'Komunitas Girl Up UNESA',
    username: '@girlup.unesa',
    category: 'Organisasi Kampus',
    colors: [Color(0xFF8D87C7), Color(0xFFC9C4F0)],
  ),
  OrganizationInfo(
    name: 'GDGOC',
    description: 'Google Developer Group on Campus UNESA',
    username: '@gdgoc_unesa',
    category: 'Organisasi Kampus',
    colors: [Color(0xFFE3AD64), Color(0xFFF4D9A9)],
  ),
  OrganizationInfo(
    name: 'Putra Putri',
    description: 'Paguyuban Putra Putri UNESA',
    username: '@putraputriunesa',
    category: 'Organisasi Kampus',
    colors: [Color(0xFF8D87C7), Color(0xFFC9C4F0)],
  ),
  OrganizationInfo(
    name: 'uk3p',
    description: 'UKKKP UNESA',
    username: '@uk3p',
    category: 'Organisasi Kampus',
    colors: [Color(0xFF8D87C7), Color(0xFFC9C4F0)],
  ),
];

// ======================================================
// PEOPLE YOU MAY KNOW DATA + ACTION
// ======================================================

typedef _HomePerson = (String, String, String);

List<_HomePerson> _peopleYouMayKnowFor(String preference) {
  const boys = <_HomePerson>[
    ('Evan, 20', 'Surabaya, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
    ('Dimas, 20', 'Sidoarjo, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
    ('Rei, 21', 'Surabaya, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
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
  ];

  const girls = <_HomePerson>[
    ('Bunga, 19', 'Surabaya, Jawa Timur', 'UNESA Kampus 1 Ketintang'),
    ('Anna, 20', 'Sidoarjo, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
    ('Hanni, 21', 'Malang, Jawa Timur', 'UNESA Kampus 2 Lidah Wetan'),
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

  if (preference == 'Boy') return boys;
  if (preference == 'Girl') return girls;

  // Untuk preferensi Both, tampilkan rekomendasi secara bergantian.
  final mixed = <_HomePerson>[];
  final maxLength = boys.length > girls.length ? boys.length : girls.length;
  for (var i = 0; i < maxLength; i++) {
    if (i < boys.length) mixed.add(boys[i]);
    if (i < girls.length) mixed.add(girls[i]);
  }
  return mixed;
}

void _sendHomeLike(BuildContext context, _HomePerson person) {
  final alreadyLiked = sentDiscoverLikes.any((item) => item.$1 == person.$1);

  if (!alreadyLiked) {
    sentDiscoverLikes.add(person);
    sentDiscoverLikesRevision.value++;
  }

  go(context, LikeSentScreen(person: person));
}

String _homePersonImagePath(_HomePerson person) {
  final imageName = person.$1.split(',').first.trim().toLowerCase();

  const pngImages = {'bunga', 'anna', 'hanni'};

  final extension = pngImages.contains(imageName) ? 'png' : 'jpg';

  return 'assets/images/people/$imageName.$extension';
}

// ======================================================
// PEOPLE YOU MAY KNOW - SEE ALL PAGE
// ======================================================

class PeopleYouMayKnowScreen extends StatelessWidget {
  const PeopleYouMayKnowScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 18, 16),
              child: Row(
                children: [
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.pop(context),
                      child: const SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: AppColors.navy,
                          size: 21,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'People You May Know',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Temukan mahasiswa yang mungkin kamu kenal',
                          style: TextStyle(
                            color: Color(0xFF8499AE),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ValueListenableBuilder<int>(
                valueListenable: profileRevision,
                builder: (context, revision, child) {
                  final people = _peopleYouMayKnowFor(
                    AppState.connectionPreference,
                  );

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 30),
                    physics: const BouncingScrollPhysics(),
                    itemCount: people.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _PeopleYouMayKnowTile(person: people[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeopleYouMayKnowTile extends StatelessWidget {
  final _HomePerson person;

  const _PeopleYouMayKnowTile({required this.person});

  @override
  Widget build(BuildContext context) {
    final imagePath = _homePersonImagePath(person);

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFE7EFF8)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08003770),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: Image.asset(
              imagePath,
              width: 66,
              height: 72,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                width: 66,
                height: 72,
                color: const Color(0xFFEAF4FF),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.person_rounded,
                  size: 35,
                  color: AppColors.blue,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.$1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  person.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF8499AE),
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  person.$3,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF9AAABD), fontSize: 9),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          SizedBox(
            height: 34,
            child: FilledButton.icon(
              onPressed: () => _sendHomeLike(context, person),
              icon: const Icon(Icons.favorite_rounded, size: 13),
              label: const Text(
                'Like',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// HOMEPAGE PERSON CARD
// ======================================================

class _HomePersonCard extends StatelessWidget {
  final _HomePerson person;

  const _HomePersonCard({required this.person});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 174,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: const Color(0xFFE7EFF8)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A003770),
            blurRadius: 13,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                _homePersonImagePath(person),
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: double.infinity,
                  color: const Color(0xFFEAF4FF),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.person_rounded,
                    size: 72,
                    color: AppColors.blue,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.$1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  person.$3,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF8499AE), fontSize: 9),
                ),
                const SizedBox(height: 7),
                SizedBox(
                  width: double.infinity,
                  height: 34,
                  child: FilledButton.icon(
                    onPressed: () => _sendHomeLike(context, person),
                    icon: const Icon(Icons.favorite_rounded, size: 13),
                    label: const Text(
                      'Like',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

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
