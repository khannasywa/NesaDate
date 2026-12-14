part of 'main.dart';

const String _joinedCommunityChannelsKey = 'nesadate_joined_community_channels';

final ValueNotifier<Set<String>> joinedCommunityChannels =
    ValueNotifier<Set<String>>({});

Future<void> loadJoinedCommunityChannels() async {
  final prefs = await SharedPreferences.getInstance();

  final names = prefs.getStringList(_joinedCommunityChannelsKey) ?? [];

  joinedCommunityChannels.value = names.toSet();
}

Future<void> joinCommunityChannel(OrganizationInfo organization) async {
  final prefs = await SharedPreferences.getInstance();

  final names = prefs.getStringList(_joinedCommunityChannelsKey) ?? [];

  final alreadyJoined = names.any(
    (name) => name.toLowerCase() == organization.name.toLowerCase(),
  );

  if (!alreadyJoined) {
    names.add(organization.name);
  }

  await prefs.setStringList(_joinedCommunityChannelsKey, names);

  joinedCommunityChannels.value = names.toSet();
}

OrganizationInfo? findCommunityOrganization(String name) {
  final organizations = [..._outsideOrganizations, ..._exploreOrganizations];

  for (final organization in organizations) {
    if (organization.name.toLowerCase() == name.toLowerCase()) {
      return organization;
    }
  }

  return null;
}

// ======================================================
// COMMUNITY CHANNEL
// Admin-only announcement channel
// ======================================================

class CommunityChannelScreen extends StatefulWidget {
  final OrganizationInfo organization;

  const CommunityChannelScreen({super.key, required this.organization});

  @override
  State<CommunityChannelScreen> createState() => _CommunityChannelScreenState();
}

class _CommunityChannelScreenState extends State<CommunityChannelScreen> {
  final Map<String, String> _selectedReactions = {};

  late final List<_CommunityChannelPost> _posts;

  List<_CommunityChannelPost> _serverPosts = const [];
  bool _serverPostsLoaded = false;
  bool _loadingServerPosts = false;

  bool get _isServerMode => widget.organization.serverId != null;

  List<_CommunityChannelPost> get _visiblePosts =>
      _isServerMode && _serverPostsLoaded ? _serverPosts : _posts;

  @override
  void initState() {
    super.initState();
    _posts = _getPosts(widget.organization);
    if (_isServerMode) _loadServerPosts();
  }

  Future<void> _loadServerPosts() async {
    final serverId = widget.organization.serverId;
    if (serverId == null) return;

    setState(() => _loadingServerPosts = true);
    try {
      final result = await communityService.posts(serverId);
      if (!mounted) return;
      setState(() {
        _serverPosts = result.items.map(_toChannelPost).toList();
        _serverPostsLoaded = true;
        _loadingServerPosts = false;
      });
    } catch (_) {
      // Keep the legacy local announcements visible on failure.
      if (!mounted) return;
      setState(() => _loadingServerPosts = false);
    }
  }

  _CommunityChannelPost _toChannelPost(AppCommunityPost post) {
    final created = post.createdAt;
    final time = created == null
        ? ''
        : '${created.hour.toString().padLeft(2, '0')}.${created.minute.toString().padLeft(2, '0')}';

    return _CommunityChannelPost(
      id: '${post.id}',
      category: (post.category ?? 'POST').toUpperCase(),
      title: post.title ?? '',
      message: post.body ?? '',
      time: time,
      icon: Icons.campaign_rounded,
      reactions: const {'❤️': 0, '👏': 0, '👍': 0},
    );
  }

  Future<void> _createServerPost() async {
    final serverId = widget.organization.serverId;
    if (serverId == null) return;

    final titleController = TextEditingController();
    final bodyController = TextEditingController();
    final categoryController = TextEditingController();
    var busy = false;

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Post Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                NDField('Judul', controller: titleController),
                const SizedBox(height: 12),
                NDField('Kategori (opsional)', controller: categoryController),
                const SizedBox(height: 12),
                NDField('Isi post', controller: bodyController),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy
                  ? null
                  : () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      final title = titleController.text.trim();
                      final body = bodyController.text.trim();
                      if (title.isEmpty || body.isEmpty) return;
                      setDialogState(() => busy = true);
                      try {
                        await communityService.createPost(
                          serverId,
                          title: title,
                          body: body,
                          category: categoryController.text.trim().isEmpty
                              ? null
                              : categoryController.text.trim(),
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (error) {
                        if (dialogContext.mounted) {
                          setDialogState(() => busy = false);
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(
                              content: Text(
                                error is ApiException
                                    ? error.message
                                    : 'Gagal membuat post.',
                              ),
                            ),
                          );
                        }
                      }
                    },
              child: Text(busy ? 'Mengirim…' : 'Kirim'),
            ),
          ],
        ),
      ),
    );

    titleController.dispose();
    bodyController.dispose();
    categoryController.dispose();

    if (created == true) await _loadServerPosts();
  }

  // ======================================================
  // SAMPLE ANNOUNCEMENTS
  // ======================================================

  List<_CommunityChannelPost> _getPosts(OrganizationInfo organization) {
    final name = organization.name.toLowerCase();

    if (name == 'stopia') {
      return const [
        _CommunityChannelPost(
          id: 'stopia-1',
          category: 'WELCOME',
          title: 'Welcome to Stopia Channel!',
          message:
              'Selamat datang di channel resmi Stopia UNESA! '
              'Channel ini menjadi pusat informasi dan pengumuman '
              'untuk mahasiswa Jabodetabek yang tergabung dalam '
              'keluarga Stopia UNESA. Jangan lewatkan informasi terbaru '
              'dari kami!',
          time: '10.30',
          icon: Icons.waving_hand_rounded,
          reactions: {'❤️': 24, '👏': 12, '👍': 18},
        ),
        _CommunityChannelPost(
          id: 'stopia-2',
          category: 'KEGIATAN',
          title: 'Informasi Agenda Kegiatan',
          message:
              'Stay tuned! Berbagai kegiatan kebersamaan, '
              'gathering, dan program komunitas akan diinformasikan '
              'melalui channel ini. Pastikan kamu selalu mengikuti '
              'update terbaru dari Stopia.',
          time: '09.15',
          icon: Icons.event_available_rounded,
          reactions: {'❤️': 15, '👏': 8, '👍': 11},
        ),
        _CommunityChannelPost(
          id: 'stopia-3',
          category: 'INFORMASI',
          title: 'Informasi Keanggotaan',
          message:
              'Informasi mengenai pendataan anggota dan kegiatan '
              'komunitas akan dibagikan melalui pengumuman resmi '
              'ini. Terima kasih sudah menjadi bagian dari Stopia!',
          time: '08.45',
          icon: Icons.groups_rounded,
          reactions: {'❤️': 19, '👏': 6, '👍': 10},
        ),
      ];
    }

    if (name == 'nabasa') {
      return const [
        _CommunityChannelPost(
          id: 'nabasa-1',
          category: 'WELCOME',
          title: 'Welcome to Nabasa!',
          message:
              'Selamat datang di channel Nabasa UNESA! '
              'Channel ini menjadi tempat penyampaian informasi '
              'dan kegiatan komunitas mahasiswa Batak UNESA.',
          time: '10.30',
          icon: Icons.waving_hand_rounded,
          reactions: {'❤️': 20, '👏': 9, '👍': 14},
        ),
        _CommunityChannelPost(
          id: 'nabasa-2',
          category: 'KEGIATAN',
          title: 'Update Kegiatan Komunitas',
          message:
              'Pantau informasi terbaru seputar agenda kegiatan, '
              'kebersamaan, dan program komunitas Nabasa melalui '
              'channel ini.',
          time: '09.15',
          icon: Icons.event_available_rounded,
          reactions: {'❤️': 12, '👏': 7, '👍': 10},
        ),
      ];
    }

    if (name == 'imami') {
      return const [
        _CommunityChannelPost(
          id: 'imami-1',
          category: 'WELCOME',
          title: 'Welcome to Imami!',
          message:
              'Selamat bergabung di channel Imami UNESA! '
              'Tempat mendapatkan berbagai informasi dan '
              'pengumuman komunitas mahasiswa Imami.',
          time: '10.30',
          icon: Icons.waving_hand_rounded,
          reactions: {'❤️': 18, '👏': 10, '👍': 13},
        ),
        _CommunityChannelPost(
          id: 'imami-2',
          category: 'INFORMASI',
          title: 'Informasi Komunitas',
          message:
              'Berbagai informasi mengenai aktivitas dan '
              'program komunitas akan dibagikan melalui '
              'channel ini. Jangan sampai ketinggalan update!',
          time: '09.15',
          icon: Icons.notifications_active_rounded,
          reactions: {'❤️': 11, '👏': 6, '👍': 9},
        ),
      ];
    }

    return [
      _CommunityChannelPost(
        id: '${organization.name}-welcome',
        category: 'WELCOME',
        title: 'Welcome to ${organization.name}!',
        message:
            'Selamat datang di channel ${organization.name} UNESA. '
            'Channel ini digunakan untuk menyampaikan informasi, '
            'pengumuman, dan kegiatan komunitas.',
        time: '10.30',
        icon: Icons.waving_hand_rounded,
        reactions: const {'❤️': 12, '👏': 5, '👍': 8},
      ),
      _CommunityChannelPost(
        id: '${organization.name}-update',
        category: 'INFORMASI',
        title: 'Community Updates',
        message:
            'Informasi terbaru mengenai kegiatan dan program '
            'komunitas akan dibagikan melalui channel ini.',
        time: '09.15',
        icon: Icons.campaign_rounded,
        reactions: const {'❤️': 8, '👏': 4, '👍': 6},
      ),
    ];
  }

  // ======================================================
  // CHANNEL AVATAR
  // ======================================================

  Widget _channelAvatar({required double size}) {
    final colors = widget.organization.colors.length >= 2
        ? widget.organization.colors
        : const [AppColors.blue, AppColors.navy];

    final name = widget.organization.name.trim();

    final initials = name.length <= 3
        ? name.toUpperCase()
        : name.substring(0, 1).toUpperCase();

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
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.37,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  // ======================================================
  // REACTION ACTION
  // ======================================================

  void _toggleReaction(String postId, String emoji) {
    final previous = _selectedReactions[postId];
    final removing = previous == emoji;

    setState(() {
      if (removing) {
        _selectedReactions.remove(postId);
      } else {
        _selectedReactions[postId] = emoji;
      }
    });

    _syncServerReaction(postId, removing, emoji, previous);
  }

  Future<void> _syncServerReaction(
    String postId,
    bool removing,
    String emoji,
    String? previous,
  ) async {
    if (!_isServerMode) return;
    final serverPostId = int.tryParse(postId);
    if (serverPostId == null) return;

    try {
      if (removing) {
        await communityService.unreact(serverPostId);
      } else {
        await communityService.react(serverPostId, emoji);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (previous == null) {
          _selectedReactions.remove(postId);
        } else {
          _selectedReactions[postId] = previous;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException ? error.message : 'Gagal memberi reaksi.',
          ),
        ),
      );
    }
  }

  // ======================================================
  // POST CARD
  // ======================================================

  Widget _buildPostCard(_CommunityChannelPost post) {
    final selectedReaction = _selectedReactions[post.id];

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE8EFF7)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06003770),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ADMIN HEADER
          Row(
            children: [
              _channelAvatar(size: 39),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.organization.name,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Row(
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          size: 12,
                          color: Color(0xFF6EAFF5),
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Community Admin',
                          style: TextStyle(
                            color: Color(0xFF91A2B6),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'ADMIN',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // CATEGORY
          Text(
            post.category,
            style: const TextStyle(
              color: Color(0xFF70A8E7),
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),

          const SizedBox(height: 7),

          // TITLE
          Text(
            post.title,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 16,
              fontWeight: FontWeight.w900,
              height: 1.35,
            ),
          ),

          const SizedBox(height: 9),

          // MESSAGE
          Text(
            post.message,
            style: const TextStyle(
              color: Color(0xFF71869C),
              fontSize: 12,
              height: 1.75,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 14),

          // TIME
          Row(
            children: [
              const Icon(
                Icons.access_time_rounded,
                color: Color(0xFF9AAABD),
                size: 13,
              ),
              const SizedBox(width: 5),
              Text(
                'Contoh • ${post.time}',
                style: const TextStyle(color: Color(0xFF9AAABD), fontSize: 10),
              ),
            ],
          ),

          const SizedBox(height: 15),
          const Divider(color: Color(0xFFEDF1F6), height: 1),
          const SizedBox(height: 13),

          // REACTIONS
          Row(
            children: [
              const Text(
                'React',
                style: TextStyle(
                  color: Color(0xFF8A9DB1),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 9),
              ...post.reactions.entries.map((entry) {
                final isSelected = selectedReaction == entry.key;

                final count = entry.value + (isSelected ? 1 : 0);

                return Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _toggleReaction(post.id, entry.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFFDCEBFF)
                            : const Color(0xFFF5F8FC),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF91C3FD)
                              : const Color(0xFFEDF1F6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(entry.key, style: const TextStyle(fontSize: 12)),
                          const SizedBox(width: 5),
                          Text(
                            '$count',
                            style: TextStyle(
                              color: isSelected
                                  ? AppColors.navy
                                  : const Color(0xFF8A9DB1),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  // ======================================================
  // BUILD
  // ======================================================

  @override
  Widget build(BuildContext context) {
    final organization = widget.organization;

    return Scaffold(
      backgroundColor: AppColors.homeBg,

      floatingActionButton: _isServerMode
          ? FloatingActionButton(
              onPressed: _createServerPost,
              backgroundColor: AppColors.navy,
              child: const Icon(Icons.edit_rounded, color: Colors.white),
            )
          : null,

      // HEADER
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.navy),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            _channelAvatar(size: 39),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    organization.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Community Channel',
                    style: TextStyle(color: Color(0xFF91A2B6), fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),

      // CONTENT
      body: Column(
        children: [
          // READ ONLY INFORMATION
          Container(
            margin: const EdgeInsets.fromLTRB(16, 15, 16, 12),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF3FF),
              borderRadius: BorderRadius.circular(19),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 39,
                  height: 39,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.campaign_rounded,
                    color: AppColors.navy,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Community Announcements',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Dapatkan informasi dan pengumuman terbaru '
                        'langsung dari admin komunitas. Anggota hanya '
                        'dapat membaca dan memberikan reaksi.',
                        style: TextStyle(
                          color: Color(0xFF71869C),
                          fontSize: 10,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // POSTS
          Expanded(
            child: _loadingServerPosts && !_serverPostsLoaded
                ? const Center(child: CircularProgressIndicator())
                : _visiblePosts.isEmpty && _isServerMode && _serverPostsLoaded
                ? const Center(
                    child: Text(
                      'Belum ada post di komunitas ini.',
                      style: TextStyle(color: Color(0xFF91A2B6)),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 5, 16, 20),
                    itemCount: _visiblePosts.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 13),
                    itemBuilder: (context, index) {
                      return _buildPostCard(_visiblePosts[index]);
                    },
                  ),
          ),
        ],
      ),

      // ADMIN ONLY FOOTER
      bottomNavigationBar: Container(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.navy,
                  size: 17,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Only admins can send updates',
                    style: TextStyle(
                      color: AppColors.navy.withValues(alpha: 0.75),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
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
// COMMUNITY POST MODEL
// ======================================================

class _CommunityChannelPost {
  final String id;
  final String category;
  final String title;
  final String message;
  final String time;
  final IconData icon;
  final Map<String, int> reactions;

  const _CommunityChannelPost({
    required this.id,
    required this.category,
    required this.title,
    required this.message,
    required this.time,
    required this.icon,
    required this.reactions,
  });
}
