part of 'main.dart';

// ======================================================
// ORGANIZATION MODEL
// ======================================================

class OrganizationInfo {
  final String name;
  final String description;
  final String username;
  final String category;
  final List<Color> colors;

  const OrganizationInfo({
    required this.name,
    required this.description,
    required this.username,
    required this.category,
    required this.colors,
  });
}

// ======================================================
// ORGANIZATION CARD
// ======================================================

class OrgCard extends StatelessWidget {
  final String name;
  final String desc;
  final String username;
  final List<Color> colors;

  const OrgCard(
    this.name,
    this.desc, {
    super.key,
    this.username = '@unesa_community',
    this.colors = const [Color(0xFF365D7A), Color(0xFF789DB8)],
  });

  OrganizationInfo get organization => OrganizationInfo(
    name: name,
    description: desc,
    username: username,
    category: 'Komunitas UNESA',
    colors: colors,
  );

  void _openDetail(BuildContext context) {
    go(context, OrganizationDetailScreen(organization: organization));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 288,
      margin: const EdgeInsets.only(right: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: () => _openDetail(context),
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE8EDF4)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D0F2438),
                  blurRadius: 13,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      OrgLogo(name: name, colors: colors, size: 59),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF203A56),
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              desc,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF65778A),
                                fontSize: 10,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              username,
                              style: const TextStyle(
                                color: Color(0xFF98A5B3),
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 11),
                SizedBox(
                  height: 37,
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _openDetail(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'View Community',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.arrow_forward_rounded, size: 14),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ======================================================
// ORGANIZATION LOGO
// ======================================================

class OrgLogo extends StatelessWidget {
  final String name;
  final List<Color> colors;
  final double size;
  final String? asset;

  const OrgLogo({
    super.key,
    required this.name,
    this.colors = const [Color(0xFF365D7A), Color(0xFF789DB8)],
    this.size = 64,
    this.asset,
  });

  @override
  Widget build(BuildContext context) {
    final source = (asset == null || asset!.isEmpty)
        ? orgAssetFor(name)
        : asset;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0xFFE8EDF2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120F2438),
            blurRadius: 7,
            offset: Offset(0, 3),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: source == null
          ? Text(
              name.length > 4
                  ? name.substring(0, 3).toUpperCase()
                  : name.toUpperCase(),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.24,
                fontWeight: FontWeight.w900,
              ),
            )
          : ClipOval(
              child: Image.asset(
                source,
                width: size,
                height: size,
                fit: BoxFit.cover,
              ),
            ),
    );
  }
}

// ======================================================
// ORGANIZATION DIRECTORY
// ======================================================

class OrganizationDirectoryScreen extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<OrganizationInfo> organizations;

  const OrganizationDirectoryScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.organizations,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeBg,
      appBar: AppBar(
        backgroundColor: AppColors.homeBg,
        foregroundColor: AppColors.navy,
        elevation: 0,
        centerTitle: false,
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 5, 20, 30),
        children: [
          Text(
            subtitle,
            style: const TextStyle(color: Color(0xFF8499AE), fontSize: 12),
          ),
          const SizedBox(height: 22),
          ...organizations.map(
            (organization) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _OrganizationListTile(organization: organization),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrganizationListTile extends StatelessWidget {
  final OrganizationInfo organization;

  const _OrganizationListTile({required this.organization});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: () =>
            go(context, OrganizationDetailScreen(organization: organization)),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: const Color(0xFFE7EDF4)),
          ),
          child: Row(
            children: [
              OrgLogo(
                name: organization.name,
                colors: organization.colors,
                size: 57,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      organization.name,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      organization.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8295A9),
                        fontSize: 10,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      organization.username,
                      style: const TextStyle(
                        color: Color(0xFF91A5BB),
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF91A5BB)),
            ],
          ),
        ),
      ),
    );
  }
}

// ======================================================
// ORGANIZATION DETAIL
// ======================================================

class OrganizationDetailScreen extends StatelessWidget {
  final OrganizationInfo organization;

  const OrganizationDetailScreen({super.key, required this.organization});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeBg,
      appBar: AppBar(
        backgroundColor: AppColors.homeBg,
        foregroundColor: AppColors.navy,
        elevation: 0,
        title: const Text(
          'Community',
          style: TextStyle(
            color: AppColors.navy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: const Color(0xFFE7EDF4)),
              ),
              child: Column(
                children: [
                  OrgLogo(
                    name: organization.name,
                    colors: organization.colors,
                    size: 105,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    organization.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    organization.username,
                    style: const TextStyle(
                      color: Color(0xFF8A9DB1),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pale,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      organization.category,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(21),
                border: Border.all(color: const Color(0xFFE7EDF4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'About Community',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Text(
                    organization.description,
                    style: const TextStyle(
                      color: Color(0xFF71869C),
                      fontSize: 12,
                      height: 1.7,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 23),
            SizedBox(
              width: double.infinity,
              height: 49,
              child: FilledButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Kamu tertarik bergabung dengan ${organization.name}!',
                      ),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Join Community',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
