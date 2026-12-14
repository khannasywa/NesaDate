part of 'main.dart';

// ======================================================
// STORY HELPER
// ======================================================

const List<String> allStoryNames = [
  'Naila',
  'Dimas',
  'Raisa',
  'Axcel',
  'Aurel',
  'Rei',
  'Naura',
  'Bima',
  'Diva',
  'Daffa',
  'Azka',
  'Raka',
  'Bunga',
  'Fajar',
];
int storyCountFor(String name) {
  switch (name.toLowerCase()) {
    case 'naila':
      return 3;
    case 'raisa':
      return 1;
    case 'aurel':
      return 2;
    case 'naura':
      return 3;
    case 'diva':
      return 1;
    case 'azka':
      return 2;
    case 'bunga':
      return 1;

    case 'dimas':
      return 3;
    case 'rei':
      return 2;
    case 'bima':
      return 3;
    case 'daffa':
      return 2;
    case 'raka':
      return 1;
    case 'fajar':
      return 3;
    case 'axcel':
      return 1;

    default:
      return 0;
  }
}

String storyAssetFor(String name, int page) {
  final username = name.toLowerCase();

  if (page == 1) {
    return 'assets/images/stories/$username.jpg';
  }

  return 'assets/images/stories/${username}_$page.jpg';
}

// ======================================================
// CHAT CONTENT
// ======================================================

// ======================================================
// CHAT CONTENT
// ======================================================
final Set<String> likedStoryKeys = <String>{};

class ChatContent extends StatefulWidget {
  const ChatContent({super.key});

  @override
  State<ChatContent> createState() => _ChatContentState();
}

class _ChatContentState extends State<ChatContent> {
  final Set<String> viewedStories = {};
  // Status favorit dan blokir dari seluruh chat.
  Set<String> favoriteRoomIds = {};
  Set<String> blockedRoomIds = {};
  // Server story feed (loaded lazily; falls back to the legacy local
  // name list until/without a successful load).
  List<AppStory> _feedStories = const [];
  bool _feedLoaded = false;
  Map<String, String>? _storyMediaHeaders;

  List<String> get visibleStoryNames {
    if (!_feedLoaded) return allStoryNames;

    final names = <String>[];
    for (final story in _feedStories) {
      final name = story.ownerNickname;
      if (!names.contains(name)) names.add(name);
    }
    return names;
  }

  Future<void> _loadStories() async {
    try {
      final headers = await storyService.mediaHeaders();
      final result = await storyService.feed(perPage: 20);
      if (!mounted) return;
      setState(() {
        _feedStories = result.items;
        _feedLoaded = true;
        _storyMediaHeaders = headers;
      });
    } catch (_) {
      // Keep the legacy local story rings untouched.
    }
  }

  String selectedFilter = 'All';
  String searchQuery = '';

  final TextEditingController searchController = TextEditingController();

  // STORY MILIK SENDIRI
  final List<XFile> myStories = [];

  final ImagePicker storyPicker = ImagePicker();

  List<AppConversation> _serverConversations = const [];
  bool _serverLoaded = false;
  bool _loadingConversations = true;

  @override
  void initState() {
    super.initState();

    profileRevision.addListener(_onProfileChanged);

    ChatHistoryStore.actionsRevision.addListener(_onChatActionsChanged);
    joinedCommunityChannels.addListener(_onJoinedChannelsChanged);

    _loadChatActions();
    loadJoinedCommunityChannels();
    _loadConversations();
    _loadStories();
  }

  Future<void> _loadConversations() async {
    setState(() => _loadingConversations = true);

    try {
      final result = await conversationService.listConversations(perPage: 50);
      if (!mounted) return;
      setState(() {
        _serverConversations = result.items;
        _serverLoaded = true;
        _loadingConversations = false;
      });
    } catch (_) {
      // Server unavailable: keep showing the legacy local chats untouched.
      if (!mounted) return;
      setState(() => _loadingConversations = false);
    }
  }

  void _onJoinedChannelsChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onProfileChanged() {
    if (!mounted) return;

    setState(() {
      searchQuery = '';
      searchController.clear();
    });
  }
  // ======================================================
  // LOAD FAVORITE & BLOCK STATUS
  // ======================================================

  void _onChatActionsChanged() {
    _loadChatActions();
  }

  Future<void> _loadChatActions() async {
    final prefs = await SharedPreferences.getInstance();

    final favorites = <String>{};
    final blocked = <String>{};

    // Status Favorite dan Block hanya berlaku untuk chat pribadi.
    for (final chat in chats) {
      if (chat.channel) continue;
      final roomId = ChatHistoryStore.roomId(chat.name, chat.group);

      if (prefs.getBool('nesadate_favorite_$roomId') == true) {
        favorites.add(roomId);
      }

      if (prefs.getBool('nesadate_blocked_$roomId') == true) {
        blocked.add(roomId);
      }
    }

    if (!mounted) return;

    setState(() {
      favoriteRoomIds = favorites;
      blockedRoomIds = blocked;
    });
  }

  @override
  void dispose() {
    profileRevision.removeListener(_onProfileChanged);
    ChatHistoryStore.actionsRevision.removeListener(_onChatActionsChanged);
    joinedCommunityChannels.removeListener(_onJoinedChannelsChanged);

    searchController.dispose();

    super.dispose();
  }

  // DATA CHAT
  List<_ChatData> get chats {
    if (_serverLoaded) {
      return _serverConversations
          .map(
            (conversation) => _ChatData(
              name: conversation.title,
              message:
                  conversation.lastMessage?.body ??
                  (conversation.lastMessage?.mediaUrl != null ? '[Foto]' : ''),
              unread: conversation.unreadCount,
              group: conversation.isGroup,
              favorite: conversation.isFavorite,
              conversationId: conversation.id,
              otherUserId: conversation.otherUserId,
            ),
          )
          .toList();
    }

    final girls = <_ChatData>[
      const _ChatData(
        name: 'Naila',
        message: 'Jurusan apaa?',
        unread: 2,
        favorite: true,
      ),
      const _ChatData(
        name: 'Raisa',
        message: 'Hehe',
        unread: 7,
        favorite: true,
      ),
      const _ChatData(
        name: 'Aurel',
        message: 'Suka main voli juga?',
        unread: 6,
        favorite: true,
      ),
      const _ChatData(name: 'Naura', message: 'Asli mana kamuuu', unread: 1),
      const _ChatData(name: 'Diva', message: 'Salken yaaa', unread: 7),
      const _ChatData(name: 'Bunga', message: 'Haii!', unread: 3),
      const _ChatData(name: 'Nala', message: 'Wkwkwk', unread: 4),
      const _ChatData(name: 'Nela', message: 'Masia iyaa?', unread: 9),
      const _ChatData(name: 'Mila', message: 'Coba tebaak', unread: 6),
      const _ChatData(name: 'Laura', message: 'Aku asli Surabayaaa', unread: 1),
    ];

    final boys = <_ChatData>[
      const _ChatData(
        name: 'Dimas',
        message: 'Ayoo main',
        unread: 4,
        favorite: true,
      ),
      const _ChatData(name: 'Elvano', message: 'Lagi sibuk apa?', unread: 3),
      const _ChatData(name: 'Rafka', message: 'Gas ngopi?', unread: 2),
      const _ChatData(
        name: 'Alvaro',
        message: 'Kamu anak fakultas apa?',
        unread: 1,
      ),
      const _ChatData(name: 'Arsen', message: 'Hai, salam kenal!', unread: 4),
      const _ChatData(
        name: 'Keanu',
        message: 'Seru juga ngobrol sama kamu',
        unread: 2,
      ),
      const _ChatData(name: 'Axcel', message: 'Lagi ngapain?', unread: 2),
      const _ChatData(name: 'Rei', message: 'Hai, salam kenal!', unread: 1),
    ];

    // Community Channels hanya menampilkan komunitas yang sudah diikuti.
    final channels = joinedCommunityChannels.value
        .map(findCommunityOrganization)
        .whereType<OrganizationInfo>()
        .map((organization) {
          final name = organization.name.toLowerCase();
          final preview = name == 'stopia'
              ? 'Welcome to Stopia Channel!'
              : name == 'nabasa'
              ? 'Welcome to Nabasa!'
              : name == 'imami'
              ? 'Welcome to Imami!'
              : 'Pengumuman terbaru dari admin';

          return _ChatData(
            name: organization.name,
            message: preview,
            channel: true,
            organization: organization,
          );
        })
        .toList();
    final mixedChats = <_ChatData>[];

    for (var i = 0; i < girls.length || i < boys.length; i++) {
      if (i < girls.length) {
        mixedChats.add(girls[i]);
      }

      if (i < boys.length) {
        mixedChats.add(boys[i]);
      }
    }

    final allChats = [...channels, ...mixedChats];

    return allChats.map((chat) {
      if (chat.channel) return chat;

      final roomId = ChatHistoryStore.roomId(chat.name, chat.group);
      return chat.copyWith(
        favorite: favoriteRoomIds.contains(roomId),
        blocked: blockedRoomIds.contains(roomId),
      );
    }).toList();
  }
  // ======================================================
  // FILTER CHAT
  // ======================================================

  List<_ChatData> get filteredChats {
    List<_ChatData> result = chats;

    if (selectedFilter == 'Channel') {
      result = result.where((chat) => chat.channel).toList();
    } else if (selectedFilter == 'Favorite') {
      result = result.where((chat) => chat.favorite && !chat.channel).toList();
    }

    if (searchQuery.isNotEmpty) {
      result = result.where((chat) {
        return chat.name.toLowerCase().contains(searchQuery.toLowerCase());
      }).toList();
    }

    return result;
  }

  int get totalUnread {
    return filteredChats.fold(0, (sum, chat) => sum + chat.unread);
  }

  // ======================================================
  // UPLOAD MY STORY
  // ======================================================

  Future<void> _addMyStory() async {
    final XFile? image = await storyPicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (image == null || !mounted) return;

    try {
      await storyService.createStory(image.path);
      await _loadStories();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Story berhasil ditambahkan!')),
      );
    } catch (_) {
      // Upload unavailable: keep the locally picked story as before.
      if (!mounted) return;
      setState(() {
        myStories.add(image);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Story tersimpan lokal. Upload server gagal, coba lagi nanti.',
          ),
        ),
      );
    }
  }

  // ======================================================
  // OPEN MY STORY
  // ======================================================

  void _openMyStory() {
    if (myStories.isEmpty) {
      _addMyStory();
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _MyStoryViewer(
          stories: myStories,
          storyNames: visibleStoryNames,
          onViewed: (viewedName) {
            if (!mounted) return;

            setState(() {
              viewedStories.add(viewedName);
            });
          },
          onDelete: (index) {
            if (!mounted) return;

            setState(() {
              myStories.removeAt(index);
            });
          },
        ),
      ),
    );
  }

  // ======================================================
  // OPEN FRIEND STORY
  // ======================================================

  Future<void> _openServerStory(AppStory story) async {
    setState(() => viewedStories.add(story.ownerNickname));

    try {
      await storyService.recordView(story.id);
    } catch (_) {
      // View recording is best-effort and never blocks watching.
    }

    if (!mounted) return;
    final isOwnStory = story.userId == sessionController.user?.id;
    final replyController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(story.ownerNickname),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (story.mediaUrl != null && story.mediaType == 'image')
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  story.mediaUrl!,
                  height: 260,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  headers: _storyMediaHeaders,
                  errorBuilder: (_, __, ___) => Container(
                    height: 180,
                    color: const Color(0xFFE5EAF0),
                    child: const Icon(
                      Icons.image_not_supported_rounded,
                      size: 40,
                    ),
                  ),
                ),
              )
            else
              Container(
                height: 180,
                width: double.infinity,
                color: const Color(0xFFE5EAF0),
                child: const Icon(Icons.play_circle_outline, size: 48),
              ),
            if (story.caption != null && story.caption!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(story.caption!),
            ],
            const SizedBox(height: 8),
            Text(
              'Dilihat ${story.viewsCount} kali · Disukai ${story.likesCount}',
            ),
            if (!isOwnStory) ...[
              const SizedBox(height: 12),
              TextField(
                controller: replyController,
                decoration: const InputDecoration(
                  hintText: 'Balas story…',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (isOwnStory)
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                try {
                  await storyService.deleteStory(story.id);
                  await _loadStories();
                } catch (_) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Gagal menghapus story.')),
                    );
                  }
                }
              },
              child: const Text('Hapus'),
            ),
          TextButton(
            onPressed: () async {
              try {
                final count = await storyService.likeStory(story.id);
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(
                    dialogContext,
                  ).showSnackBar(SnackBar(content: Text('Disukai ($count)')));
                }
              } catch (error) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(
                      content: Text(
                        error is ApiException
                            ? error.message
                            : 'Tidak dapat menyukai story. Coba lagi.',
                      ),
                    ),
                  );
                }
              }
            },
            child: const Text('Suka'),
          ),
          if (!isOwnStory)
            TextButton(
              onPressed: () {
                final replyText = replyController.text.trim();
                Navigator.pop(dialogContext);
                go(
                  context,
                  ChatRoomScreen(
                    name: story.ownerNickname,
                    otherUserId: story.userId,
                    storyReplyId: story.id,
                    storyReplyText: replyText.isEmpty ? null : replyText,
                  ),
                );
              },
              child: const Text('Balas'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );

    replyController.dispose();
  }

  void _openStory(String name) {
    if (_feedLoaded) {
      final serverStories = _feedStories
          .where((story) => story.ownerNickname == name)
          .toList();
      if (serverStories.isNotEmpty) {
        _openServerStory(serverStories.first);
        return;
      }
    }

    final stories = visibleStoryNames;
    final index = stories.indexOf(name);

    if (index == -1) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _StoryViewer(
          storyNames: stories,
          initialUserIndex: index,
          onViewed: (viewedName) {
            if (!mounted) return;

            setState(() {
              viewedStories.add(viewedName);
            });
          },
        ),
      ),
    );
  }
  // ======================================================
  // OPEN CHAT
  // ======================================================

  void _openChat(_ChatData chat) {
    if (chat.conversationId != null) {
      go(
        context,
        ChatRoomScreen(
          name: chat.name,
          isGroup: chat.group,
          conversationId: chat.conversationId,
          otherUserId: chat.otherUserId,
          initialMessage: chat.group ? null : chat.message,
        ),
      );
      return;
    }

    if (chat.channel && chat.organization != null) {
      go(context, CommunityChannelScreen(organization: chat.organization!));
      return;
    }

    go(
      context,
      ChatRoomScreen(
        name: chat.name,
        isGroup: chat.group,
        initialMessage: chat.group ? null : chat.message,
      ),
    );
  }
  // ======================================================
  // BUILD
  // ======================================================

  @override
  Widget build(BuildContext context) {
    if (_loadingConversations && !_serverLoaded) {
      return Container(
        color: AppColors.chatBg,
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    return Container(
      color: AppColors.chatBg,
      child: Column(
        children: [
          _buildHeader(),

          Expanded(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 23),

                  _buildSearchBar(),

                  const SizedBox(height: 19),

                  _buildFilter(),

                  const SizedBox(height: 23),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 23),
                    child: Row(
                      children: [
                        Text(
                          selectedFilter == 'Channel'
                              ? 'Community Channels'
                              : selectedFilter == 'Favorite'
                              ? 'Favorites'
                              : 'Messages',
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),

                        const SizedBox(width: 9),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF3FC),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${filteredChats.length}',
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),

                        const Spacer(),

                        Text(
                          '$totalUnread unread',
                          style: const TextStyle(
                            color: Color(0xFF9AA9B8),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  Expanded(
                    child: filteredChats.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(18, 0, 18, 130),
                            itemCount: filteredChats.length,
                            separatorBuilder: (_, index) =>
                                const SizedBox(height: 5),
                            itemBuilder: (context, index) {
                              final chat = filteredChats[index];

                              return _ChatListTile(
                                chat: chat,
                                onTap: () => _openChat(chat),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================
  // HEADER STORY
  // ======================================================

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      height: 174,
      color: AppColors.chatBg,
      child: Column(
        children: [
          const SizedBox(height: 10),

          const Text(
            'Messages',
            style: TextStyle(
              color: AppColors.navy,
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.7,
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            height: 103,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              children: [
                // MY STORY
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _MyStoryAvatar(
                    hasStory: myStories.isNotEmpty,
                    onTap: _openMyStory,
                    onAdd: _addMyStory,
                  ),
                ),

                // FRIEND STORIES
                ...visibleStoryNames.map((name) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _StoryAvatar(
                      name: name,
                      viewed: viewedStories.contains(name),
                      onTap: () => _openStory(name),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================
  // SEARCH BAR
  // ======================================================

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Container(
        height: 47,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F7FC),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFE7EEF6)),
        ),
        child: TextField(
          controller: searchController,
          onChanged: (value) {
            setState(() {
              searchQuery = value;
            });
          },
          style: const TextStyle(color: AppColors.navy, fontSize: 12),
          decoration: InputDecoration(
            hintText: 'Search conversations...',
            hintStyle: const TextStyle(color: Color(0xFFA5B2C1), fontSize: 12),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: AppColors.navy,
              size: 21,
            ),
            suffixIcon: searchQuery.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      searchController.clear();

                      setState(() {
                        searchQuery = '';
                      });
                    },
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.navy,
                    ),
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }

  // ======================================================
  // FILTER
  // ======================================================

  Widget _buildFilter() {
    const filters = ['All', 'Channel', 'Favorite'];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Row(
        children: filters.map((filter) {
          final selected = selectedFilter == filter;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    selectedFilter = filter;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 39,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.navy : const Color(0xFFF1F5FA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (filter == 'Channel')
                        Icon(
                          Icons.campaign_rounded,
                          size: 15,
                          color: selected ? Colors.white : AppColors.navy,
                        ),

                      if (filter == 'Favorite')
                        Icon(
                          Icons.favorite_rounded,
                          size: 13,
                          color: selected ? Colors.white : AppColors.navy,
                        ),

                      if (filter != 'All') const SizedBox(width: 5),

                      Text(
                        filter,
                        style: TextStyle(
                          color: selected ? Colors.white : AppColors.navy,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ======================================================
  // EMPTY STATE
  // ======================================================

  Widget _buildEmptyState() {
    final isChannelFilter = selectedFilter == 'Channel';
    final title = isChannelFilter
        ? 'No community channels yet'
        : 'No conversations found';
    final subtitle = isChannelFilter
        ? 'Join a community to see its channel here'
        : 'Try searching with another name';

    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 50),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 75,
              height: 75,
              decoration: const BoxDecoration(
                color: Color(0xFFEAF3FC),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isChannelFilter
                    ? Icons.campaign_outlined
                    : Icons.chat_bubble_outline_rounded,
                color: AppColors.navy,
                size: 34,
              ),
            ),

            const SizedBox(height: 15),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF9AA9B8), fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================
// CHAT DATA
// ======================================================

class _ChatData {
  final String name;
  final String message;
  final int unread;
  final bool group;
  final bool channel;
  final OrganizationInfo? organization;
  final bool favorite;
  final bool blocked;
  final int? conversationId;
  final int? otherUserId;

  const _ChatData({
    required this.name,
    required this.message,
    this.unread = 0,
    this.group = false,
    this.channel = false,
    this.organization,
    this.favorite = false,
    this.blocked = false,
    this.conversationId,
    this.otherUserId,
  });

  _ChatData copyWith({bool? favorite, bool? blocked}) {
    return _ChatData(
      name: name,
      message: message,
      unread: unread,
      group: group,
      channel: channel,
      organization: organization,
      favorite: favorite ?? this.favorite,
      blocked: blocked ?? this.blocked,
      conversationId: conversationId,
      otherUserId: otherUserId,
    );
  }
}

// ======================================================
// FRIEND STORY AVATAR
// ======================================================

class _StoryAvatar extends StatelessWidget {
  final String name;
  final bool viewed;
  final VoidCallback onTap;

  const _StoryAvatar({
    required this.name,
    required this.onTap,
    this.viewed = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 78,
        height: 88,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: viewed
                        ? null
                        : const LinearGradient(
                            colors: [
                              Color(0xFF53A3FF),
                              Color(0xFF003770),
                              Color(0xFF91C3FD),
                            ],
                          ),
                    color: viewed ? AppColors.lightGrey : null,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: ClipOval(child: ProfilePhoto(size: 64, name: name)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),

            SizedBox(
              width: 78,
              child: Text(
                name,
                maxLines: 1,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================
// MY STORY AVATAR
// ======================================================

class _MyStoryAvatar extends StatelessWidget {
  final bool hasStory;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  const _MyStoryAvatar({
    required this.hasStory,
    required this.onTap,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      height: 88,
      child: Column(
        children: [
          GestureDetector(
            onTap: onTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: hasStory
                        ? const LinearGradient(
                            colors: [
                              Color(0xFF53A3FF),
                              Color(0xFF003770),
                              Color(0xFF91C3FD),
                            ],
                          )
                        : null,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: ClipOval(
                      child: ValueListenableBuilder<int>(
                        valueListenable: profileRevision,
                        builder: (context, revision, child) {
                          // Foto profil dari galeri
                          if (AppState.photoBytes != null) {
                            return Image.memory(
                              AppState.photoBytes!,
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                            );
                          }

                          // Foto profil dari asset
                          if (AppState.photoAsset != null &&
                              AppState.photoAsset!.isNotEmpty) {
                            return Image.asset(
                              AppState.photoAsset!,
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) {
                                return const Icon(
                                  Icons.person,
                                  color: AppColors.navy,
                                  size: 35,
                                );
                              },
                            );
                          }

                          // Jika belum ada foto profil
                          return const Icon(
                            Icons.person,
                            color: AppColors.navy,
                            size: 35,
                          );
                        },
                      ),
                    ),
                  ),
                ),

                Positioned(
                  right: -2,
                  bottom: 0,
                  child: GestureDetector(
                    onTap: onAdd,
                    child: Container(
                      width: 25,
                      height: 25,
                      decoration: BoxDecoration(
                        color: AppColors.blue,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.chatBg, width: 2),
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 3),

          const Text(
            'My Story',
            style: TextStyle(
              color: AppColors.navy,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// MY STORY VIEWER
// ======================================================

class _MyStoryViewer extends StatefulWidget {
  final List<XFile> stories;
  final List<String> storyNames;
  final Function(String) onViewed;
  final Function(int) onDelete;

  const _MyStoryViewer({
    required this.stories,
    required this.storyNames,
    required this.onViewed,
    required this.onDelete,
  });

  @override
  State<_MyStoryViewer> createState() => _MyStoryViewerState();
}

class _MyStoryViewerState extends State<_MyStoryViewer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  int currentIndex = 0;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _next();
      }
    });

    _controller.forward();
  }

  void _next() {
    if (!mounted) return;

    // Lanjut ke story milik sendiri berikutnya
    if (currentIndex < widget.stories.length - 1) {
      setState(() {
        currentIndex++;
      });

      _controller.forward(from: 0);
      return;
    }

    // Jika story sendiri sudah habis,
    // lanjut otomatis ke story teman pertama
    _controller.stop();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => _StoryViewer(
          storyNames: widget.storyNames,
          initialUserIndex: 0,
          onViewed: widget.onViewed,
        ),
      ),
    );
  }

  void _previous() {
    if (currentIndex > 0) {
      setState(() {
        currentIndex--;
      });

      _controller.forward(from: 0);
    }
  }

  void _deleteStory() {
    _controller.stop();

    widget.onDelete(currentIndex);

    if (widget.stories.isEmpty) {
      Navigator.pop(context);
      return;
    }

    setState(() {
      if (currentIndex >= widget.stories.length) {
        currentIndex = widget.stories.length - 1;
      }
    });

    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.stories[currentIndex];

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;

          // Geser ke kiri = story berikutnya
          if (velocity < -100) {
            _next();
          }
          // Geser ke kanan = story sebelumnya
          else if (velocity > 100) {
            _previous();
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            FutureBuilder(
              future: story.readAsBytes(),
              builder: (context, snapshot) {
                if (snapshot.hasData) {
                  return Image.memory(
                    snapshot.data!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    alignment: Alignment.center,
                  );
                }

                if (snapshot.hasError) {
                  return const Center(
                    child: Icon(
                      Icons.broken_image,
                      color: Colors.white,
                      size: 50,
                    ),
                  );
                }

                return const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                );
              },
            ),

            SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 10),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: List.generate(widget.stories.length, (index) {
                        return Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: Colors.white30,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: AnimatedBuilder(
                              animation: _controller,
                              builder: (context, child) {
                                double progress = 0;

                                if (index < currentIndex) {
                                  progress = 1;
                                } else if (index == currentIndex) {
                                  progress = _controller.value;
                                }

                                return FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: progress,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      }),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.person, color: AppColors.navy),
                        ),

                        const SizedBox(width: 10),

                        const Expanded(
                          child: Text(
                            'My Story',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        PopupMenuButton<String>(
                          icon: const Icon(
                            Icons.more_vert,
                            color: Colors.white,
                          ),
                          color: Colors.white,
                          onSelected: (value) {
                            if (value == 'delete') {
                              _deleteStory();
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline, color: Colors.red),
                                  SizedBox(width: 10),
                                  Text('Hapus story'),
                                ],
                              ),
                            ),
                          ],
                        ),

                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Positioned.fill(
              top: 80,
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _previous,
                      onLongPressStart: (_) => _controller.stop(),
                      onLongPressEnd: (_) => _controller.forward(),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _next,
                      onLongPressStart: (_) => _controller.stop(),
                      onLongPressEnd: (_) => _controller.forward(),
                      child: const SizedBox.expand(),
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
// FRIEND STORY VIEWER
// ======================================================

class _StoryViewer extends StatefulWidget {
  final List<String> storyNames;
  final int initialUserIndex;
  final Function(String) onViewed;

  const _StoryViewer({
    required this.storyNames,
    required this.initialUserIndex,
    required this.onViewed,
  });

  @override
  State<_StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<_StoryViewer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  final TextEditingController _replyController = TextEditingController();

  late int currentUserIndex;
  int currentStoryIndex = 0;

  String get currentName {
    if (currentUserIndex < 0 || currentUserIndex >= widget.storyNames.length) {
      return '';
    }

    return widget.storyNames[currentUserIndex];
  }

  int get totalStories => currentName.isEmpty ? 0 : storyCountFor(currentName);

  String get currentStoryKey =>
      '${currentName.toLowerCase()}_${currentStoryIndex + 1}';

  // MENCARI STORY TEMAN BERIKUTNYA
  int _findNextStoryUser(int startIndex) {
    for (int i = startIndex; i < widget.storyNames.length; i++) {
      if (storyCountFor(widget.storyNames[i]) > 0) {
        return i;
      }
    }

    return -1;
  }

  // MENCARI STORY TEMAN SEBELUMNYA
  int _findPreviousStoryUser(int startIndex) {
    for (int i = startIndex; i >= 0; i--) {
      if (storyCountFor(widget.storyNames[i]) > 0) {
        return i;
      }
    }

    return -1;
  }

  @override
  void initState() {
    super.initState();

    currentUserIndex = _findNextStoryUser(widget.initialUserIndex);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _nextStory();
      }
    });

    if (currentUserIndex >= 0) {
      _controller.forward();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && totalStories > 0) {
          widget.onViewed(currentName);
        }
      });
    }
  }

  // LIKE / UNLIKE STORY
  void _toggleStoryLike() {
    if (currentName.isEmpty) return;

    setState(() {
      if (likedStoryKeys.contains(currentStoryKey)) {
        likedStoryKeys.remove(currentStoryKey);
      } else {
        likedStoryKeys.add(currentStoryKey);
      }
    });
  }

  // STORY BERIKUTNYA
  void _nextStory() {
    if (!mounted || totalStories == 0) return;

    if (currentStoryIndex < totalStories - 1) {
      setState(() {
        currentStoryIndex++;
      });

      _controller.forward(from: 0);
      return;
    }

    final nextUser = _findNextStoryUser(currentUserIndex + 1);

    if (nextUser == -1) {
      Navigator.pop(context);
      return;
    }

    setState(() {
      currentUserIndex = nextUser;
      currentStoryIndex = 0;
    });

    widget.onViewed(currentName);
    _controller.forward(from: 0);
  }

  // STORY SEBELUMNYA
  void _previousStory() {
    if (!mounted || totalStories == 0) return;

    if (currentStoryIndex > 0) {
      setState(() {
        currentStoryIndex--;
      });

      _controller.forward(from: 0);
      return;
    }

    final previousUser = _findPreviousStoryUser(currentUserIndex - 1);

    if (previousUser == -1) return;

    setState(() {
      currentUserIndex = previousUser;
      currentStoryIndex = storyCountFor(currentName) - 1;
    });

    widget.onViewed(currentName);
    _controller.forward(from: 0);
  }

  // PAUSE STORY
  void _pauseStory() {
    if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  // LANJUTKAN STORY
  void _resumeStory() {
    if (mounted &&
        totalStories > 0 &&
        !_controller.isAnimating &&
        !_controller.isCompleted) {
      _controller.forward();
    }
  }

  // KIRIM BALASAN STORY KE CHAT
  Future<void> _sendStoryReply() async {
    final replyText = _replyController.text.trim();

    if (replyText.isEmpty || currentName.isEmpty) return;

    FocusScope.of(context).unfocus();
    _controller.stop();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          name: currentName,
          isGroup: false,
          storyReplyAsset: storyAssetFor(currentName, currentStoryIndex + 1),
          storyReplyText: replyText,
        ),
      ),
    );

    if (!mounted) return;

    _replyController.clear();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    _replyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (totalStories == 0) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.photo_library_outlined,
                color: Colors.white70,
                size: 45,
              ),
              const SizedBox(height: 12),
              const Text(
                'Story belum tersedia',
                style: TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 15),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Kembali',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final storyAsset = storyAssetFor(currentName, currentStoryIndex + 1);

    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // GAMBAR STORY
          Image.asset(
            storyAsset,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) {
              return const Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white,
                  size: 50,
                ),
              );
            },
          ),

          // GRADASI AGAR HEADER DAN INPUT TERBACA
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black54,
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black54,
                  ],
                  stops: [0, 0.25, 0.65, 1],
                ),
              ),
            ),
          ),

          // AREA TAP KIRI DAN KANAN
          // Diletakkan sebelum SafeArea supaya tidak menutupi input.
          Positioned.fill(
            top: 65,
            bottom: 85,
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _previousStory,
                    onLongPressStart: (_) => _pauseStory(),
                    onLongPressEnd: (_) => _resumeStory(),
                    child: const SizedBox.expand(),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _nextStory,
                    onLongPressStart: (_) => _pauseStory(),
                    onLongPressEnd: (_) => _resumeStory(),
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),

          // HEADER DAN REPLY BAR
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 9),

                // PROGRESS STORY
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: List.generate(totalStories, (index) {
                      return Expanded(
                        child: Container(
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: AnimatedBuilder(
                            animation: _controller,
                            builder: (context, child) {
                              double progress = 0;

                              if (index < currentStoryIndex) {
                                progress = 1;
                              } else if (index == currentStoryIndex) {
                                progress = _controller.value;
                              }

                              return Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: progress,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    }),
                  ),
                ),

                const SizedBox(height: 13),

                // HEADER NAMA TEMAN
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Row(
                    children: [
                      Container(
                        width: 39,
                        height: 39,
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: ClipOval(
                          child: ProfilePhoto(size: 35, name: currentName),
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            const Text(
                              '5 minutes ago',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),

                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 25,
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // REPLY BAR
                Padding(
                  padding: const EdgeInsets.fromLTRB(15, 10, 15, 18),
                  child: Row(
                    children: [
                      // INPUT BALASAN
                      Expanded(
                        child: Container(
                          height: 45,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: Colors.white70),
                          ),
                          alignment: Alignment.center,
                          child: TextField(
                            controller: _replyController,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                            cursorColor: Colors.white,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _sendStoryReply(),
                            decoration: const InputDecoration(
                              hintText: 'Reply to story...',
                              hintStyle: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                              border: InputBorder.none,
                              isCollapsed: true,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      // LIKE BUTTON
                      IconButton(
                        onPressed: _toggleStoryLike,
                        icon: Icon(
                          likedStoryKeys.contains(currentStoryKey)
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: likedStoryKeys.contains(currentStoryKey)
                              ? const Color(0xFFFF6485)
                              : Colors.white,
                          size: 27,
                        ),
                      ),

                      // SEND BUTTON
                      IconButton(
                        onPressed: _sendStoryReply,
                        icon: const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 24,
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
    );
  }
}

// ======================================================
// CHAT LIST TILE
// ======================================================

class _ChatListTile extends StatelessWidget {
  final _ChatData chat;
  final VoidCallback onTap;

  const _ChatListTile({required this.chat, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasUnread = chat.unread > 0;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          child: Row(
            children: [
              _buildAvatar(),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            chat.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.navy,
                              fontSize: 13,
                              fontWeight: hasUnread
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ),

                        if (chat.channel) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: const Text(
                              'CHANNEL',
                              style: TextStyle(
                                color: AppColors.navy,
                                fontSize: 7,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ],
                        if (chat.favorite) ...[
                          const SizedBox(width: 5),
                          const Icon(
                            Icons.favorite_rounded,
                            color: Color(0xFF75A9E5),
                            size: 12,
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 6),

                    Text(
                      chat.blocked
                          ? 'Kontak diblokir · Ketuk untuk mengelola'
                          : chat.channel
                          ? 'Pengumuman dari admin · ${chat.message}'
                          : chat.message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: chat.blocked
                            ? Colors.red.shade400
                            : hasUnread
                            ? const Color(0xFF647A91)
                            : const Color(0xFFA5B2C1),
                        fontSize: 11,
                        fontWeight: chat.blocked || hasUnread
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              if (chat.blocked)
                const Icon(
                  Icons.block_rounded,
                  color: Colors.redAccent,
                  size: 19,
                )
              else if (hasUnread)
                Container(
                  constraints: const BoxConstraints(
                    minWidth: 23,
                    minHeight: 23,
                  ),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: AppColors.blue,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${chat.unread}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFB8C8D9),
                  size: 19,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    if (chat.channel && chat.organization != null) {
      final organization = chat.organization!;
      final colors = organization.colors.length >= 2
          ? organization.colors
          : const [AppColors.blue, AppColors.navy];

      return Container(
        width: 53,
        height: 53,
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
          organization.name.isEmpty ? '?' : organization.name[0].toUpperCase(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
      );
    }

    if (chat.group) {
      final asset = orgAssetFor(chat.name);

      return Container(
        width: 53,
        height: 53,
        padding: const EdgeInsets.all(2),
        decoration: const BoxDecoration(
          color: Color(0xFFEAF3FC),
          shape: BoxShape.circle,
        ),
        child: ClipOval(
          child: asset != null
              ? Image.asset(
                  asset,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) {
                    return const Icon(
                      Icons.groups_rounded,
                      color: AppColors.navy,
                      size: 25,
                    );
                  },
                )
              : const Icon(
                  Icons.groups_rounded,
                  color: AppColors.navy,
                  size: 25,
                ),
        ),
      );
    }

    final malePhoto = maleProfilePhotos[chat.name];

    if (malePhoto != null) {
      return ClipOval(
        child: Image.asset(
          malePhoto,
          width: 53,
          height: 53,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return ProfilePhoto(size: 53, name: chat.name);
          },
        ),
      );
    }

    return ProfilePhoto(size: 53, name: chat.name);
  }
}
