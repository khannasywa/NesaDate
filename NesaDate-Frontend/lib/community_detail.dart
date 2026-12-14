part of 'main.dart';

class OrganizationDetailScreen extends StatelessWidget {
  final OrganizationInfo organization;

  const OrganizationDetailScreen({super.key, required this.organization});

  String get _initials {
    final name = organization.name.trim();

    if (name.length <= 3) {
      return name.toUpperCase();
    }

    return name.substring(0, 3).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = organization.colors.length >= 2
        ? organization.colors
        : const [AppColors.blue, AppColors.navy];

    return Scaffold(
      backgroundColor: AppColors.homeBg,

      body: SafeArea(
        child: Column(
          children: [
            // =====================================
            // HEADER
            // =====================================

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
              child: Row(
                children: [
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),

                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),

                      onTap: () => Navigator.pop(context),

                      child: const SizedBox(
                        width: 43,
                        height: 43,

                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: AppColors.navy,
                          size: 22,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 13),

                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Community',

                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),

                        SizedBox(height: 3),

                        Text(
                          'Discover your campus community',

                          style: TextStyle(
                            color: Color(0xFF8295A9),
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Container(
                    width: 39,
                    height: 39,

                    decoration: BoxDecoration(
                      color: const Color(0xFFDCEBFC),
                      borderRadius: BorderRadius.circular(13),
                    ),

                    child: const Icon(
                      Icons.groups_rounded,
                      color: AppColors.navy,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),

            // =====================================
            // CONTENT
            // =====================================
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),

                padding: const EdgeInsets.fromLTRB(20, 0, 20, 25),

                child: Column(
                  children: [
                    // =================================
                    // COMMUNITY PROFILE CARD
                    // =================================

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(20, 32, 20, 28),

                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(27),

                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x08003770),
                            blurRadius: 18,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),

                      child: Column(
                        children: [
                          // COMMUNITY LOGO

                          Container(
                            width: 108,
                            height: 108,

                            padding: const EdgeInsets.all(4),

                            decoration: BoxDecoration(
                              shape: BoxShape.circle,

                              gradient: LinearGradient(
                                colors: colors,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),

                              boxShadow: [
                                BoxShadow(
                                  color: colors.first.withValues(alpha: 0.22),
                                  blurRadius: 18,
                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),

                            child: Container(
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),

                              child: Container(
                                margin: const EdgeInsets.all(3),

                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,

                                  gradient: LinearGradient(
                                    colors: colors,
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),

                                alignment: Alignment.center,

                                child: Text(
                                  _initials,

                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 27,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.8,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 23),

                          // COMMUNITY NAME
                          Text(
                            organization.name,

                            textAlign: TextAlign.center,

                            style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 25,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.7,
                            ),
                          ),

                          const SizedBox(height: 7),

                          // USERNAME
                          Text(
                            organization.username,

                            style: const TextStyle(
                              color: Color(0xFF8A9DB4),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),

                          const SizedBox(height: 19),

                          // CATEGORY
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 9,
                            ),

                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(30),
                            ),

                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.sell_outlined,
                                  size: 13,
                                  color: AppColors.navy,
                                ),

                                const SizedBox(width: 7),

                                Text(
                                  organization.category,

                                  style: const TextStyle(
                                    color: AppColors.navy,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 15),

                          // SMALL DESCRIPTION
                          const Text(
                            'Connect, share, and grow together.',

                            textAlign: TextAlign.center,

                            style: TextStyle(
                              color: Color(0xFF9AAABC),
                              fontSize: 10,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 19),

                    // =================================
                    // ABOUT COMMUNITY
                    // =================================
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(21),

                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(23),

                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x06003770),
                            blurRadius: 14,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),

                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,

                                decoration: BoxDecoration(
                                  color: const Color(0xFFEAF3FF),
                                  borderRadius: BorderRadius.circular(11),
                                ),

                                child: const Icon(
                                  Icons.info_outline_rounded,
                                  color: AppColors.navy,
                                  size: 18,
                                ),
                              ),

                              const SizedBox(width: 10),

                              const Text(
                                'About Community',

                                style: TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 15),

                          Text(
                            organization.description,

                            style: const TextStyle(
                              color: Color(0xFF8195AC),
                              fontSize: 12,
                              height: 1.7,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 15),

                    // =================================
                    // COMMUNITY CHAT INFORMATION
                    // =================================
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(17),

                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(21),
                      ),

                      child: Row(
                        children: [
                          Container(
                            width: 43,
                            height: 43,

                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(14),
                            ),

                            child: const Icon(
                              Icons.forum_outlined,
                              color: AppColors.navy,
                              size: 21,
                            ),
                          ),

                          const SizedBox(width: 13),

                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Community Channel',

                                  style: TextStyle(
                                    color: AppColors.navy,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),

                                SizedBox(height: 4),

                                Text(
                                  'Read the latest announcements from community admins.',

                                  style: TextStyle(
                                    color: Color(0xFF91A2B6),
                                    fontSize: 10,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: Color(0xFF9AAABD),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // =====================================
            // BOTTOM JOIN BUTTON
            // =====================================
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 15),

              decoration: BoxDecoration(
                color: AppColors.homeBg,

                boxShadow: [
                  BoxShadow(
                    color: AppColors.navy.withValues(alpha: 0.035),
                    blurRadius: 15,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),

              child: SizedBox(
                width: double.infinity,
                height: 54,

                child: FilledButton.icon(
                  onPressed: () async {
                    final serverId = organization.serverId;
                    if (serverId != null) {
                      try {
                        final status = await communityService.join(serverId);
                        if (!context.mounted) return;

                        if (status == 'pending') {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Permintaan bergabung dikirim. Menunggu persetujuan admin.',
                              ),
                            ),
                          );
                          return;
                        }

                        await joinCommunityChannel(organization);
                        if (!context.mounted) return;
                        go(
                          context,
                          CommunityChannelScreen(organization: organization),
                        );
                      } on ApiException catch (error) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(error.message)));
                      } catch (_) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Gagal bergabung. Coba lagi.'),
                          ),
                        );
                      }
                      return;
                    }

                    await joinCommunityChannel(organization);

                    if (!context.mounted) return;

                    go(
                      context,
                      CommunityChannelScreen(organization: organization),
                    );
                  },

                  icon: const Icon(Icons.chat_bubble_rounded, size: 18),

                  label: const Text(
                    'Join Community',

                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),

                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    elevation: 0,

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
