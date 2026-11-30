part of 'main.dart';

// ======================================================
// STORY HELPER
// ======================================================

// URUTAN STORY
const List<String> storyNames = [
  'Naila',
  'Raisa',
  'Aurel',
  'Naura',
  'Diva',
  'Azka',
  'Bunga',
];

// JUMLAH STORY SETIAP USER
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
    default:
      return 0;
  }
}

// LOKASI FOTO STORY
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

class ChatContent extends StatefulWidget {
  const ChatContent({super.key});

  @override
  State<ChatContent> createState() => _ChatContentState();
}

class _ChatContentState extends State<ChatContent> {
  String selectedFilter = 'All';
  String searchQuery = '';

  final TextEditingController searchController = TextEditingController();

  final Set<String> viewedStories = {};

  final List<_ChatData> chats = const [
    _ChatData(
      name: 'Naila',
      message: 'Jurusan apaa?',
      unread: 2,
      favorite: true,
    ),
    _ChatData(name: 'Raisa', message: 'Hehe', unread: 7, favorite: true),
    _ChatData(name: 'Azka', message: 'Ayoo main', unread: 4),
    _ChatData(
      name: 'SRE Unesa',
      message: 'Bima: Info WFC dongg',
      unread: 9,
      group: true,
    ),
    _ChatData(
      name: 'STOPIA',
      message: 'Lia: Kumpul di Gazebo Teknik yaa!',
      unread: 9,
      group: true,
    ),
    _ChatData(
      name: 'BEM Unesa',
      message: 'Devi: Ayoo rek nongkrong',
      unread: 9,
      group: true,
    ),
    _ChatData(
      name: 'Aurel',
      message: 'Suka main voli juga?',
      unread: 6,
      favorite: true,
    ),
    _ChatData(name: 'Naura', message: 'Asli mana kamuuu', unread: 1),
    _ChatData(name: 'Diva', message: 'Salken yaaa', unread: 7),
    _ChatData(name: 'Nala', message: 'Wkwkwk', unread: 4),
    _ChatData(name: 'Nela', message: 'Masia iyaa?', unread: 9),
    _ChatData(name: 'Mila', message: 'Coba tebaak', unread: 6),
    _ChatData(name: 'Laura', message: 'Aku asli Surabayaaa', unread: 1),
  ];

  // FILTER CHAT DAN PENCARIAN
  List<_ChatData> get filteredChats {
    List<_ChatData> result = chats;

    if (selectedFilter == 'Group') {
      result = result.where((chat) => chat.group).toList();
    } else if (selectedFilter == 'Favorite') {
      result = result.where((chat) => chat.favorite).toList();
    }

    if (searchQuery.isNotEmpty) {
      result = result.where((chat) {
        return chat.name.toLowerCase().contains(searchQuery.toLowerCase());
      }).toList();
    }

    return result;
  }

  // TOTAL UNREAD
  int get totalUnread {
    return filteredChats.fold<int>(0, (sum, chat) => sum + chat.unread);
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // ======================================================
  // MEMBUKA STORY
  // ======================================================

  void _openStory(String name) {
    final index = storyNames.indexOf(name);

    if (index == -1) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _StoryViewer(
          storyNames: storyNames,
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

  // MEMBUKA CHAT
  void _openChat(String name) {
    go(context, ChatRoomScreen(name: name));
  }

  @override
  Widget build(BuildContext context) {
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

                  // MESSAGES TITLE
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 23),
                    child: Row(
                      children: [
                        const Text(
                          'Messages',
                          style: TextStyle(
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

                  // CHAT LIST
                  Expanded(
                    child: filteredChats.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(18, 0, 18, 130),
                            itemCount: filteredChats.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 5),
                            itemBuilder: (context, index) {
                              final chat = filteredChats[index];

                              return _ChatListTile(
                                chat: chat,
                                onTap: () => _openChat(chat.name),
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
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              itemCount: storyNames.length,
              itemBuilder: (context, index) {
                final name = storyNames[index];

                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _StoryAvatar(
                    name: name,
                    viewed: viewedStories.contains(name),
                    onTap: () => _openStory(name),
                  ),
                );
              },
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
    const filters = ['All', 'Group', 'Favorite'];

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
                      if (filter == 'Group')
                        Icon(
                          Icons.groups_rounded,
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
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: AppColors.navy,
                size: 34,
              ),
            ),

            const SizedBox(height: 15),

            const Text(
              'No conversations found',
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 5),

            const Text(
              'Try searching with another name',
              style: TextStyle(color: Color(0xFF9AA9B8), fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================
// DATA CHAT
// ======================================================

class _ChatData {
  final String name;
  final String message;
  final int unread;
  final bool group;
  final bool favorite;

  const _ChatData({
    required this.name,
    required this.message,
    required this.unread,
    this.group = false,
    this.favorite = false,
  });
}

// ======================================================
// STORY AVATAR
// FOTO PROFIL
// ======================================================

class _StoryAvatar extends StatelessWidget {
  final String name;
  final bool online;
  final bool viewed;
  final VoidCallback onTap;

  const _StoryAvatar({
    required this.name,
    required this.onTap,
    this.online = false,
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
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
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

                if (online)
                  Positioned(
                    right: -1,
                    bottom: 1,
                    child: Container(
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        color: AppColors.online,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.chatBg, width: 2),
                      ),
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
// FULLSCREEN STORY VIEWER
// INSTAGRAM STYLE - MULTI USER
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
  late final AnimationController _controller;

  late int currentUserIndex;
  int currentStoryIndex = 0;

  String get currentName => widget.storyNames[currentUserIndex];

  int get totalStories => storyCountFor(currentName);

  @override
  void initState() {
    super.initState();

    currentUserIndex = widget.initialUserIndex;

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _nextStory();
      }
    });

    // TUNDA UPDATE STATUS VIEWED SAMPAI BUILD SELESAI
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      widget.onViewed(currentName);
    });

    _controller.forward();
  }

  // ======================================================
  // NEXT STORY
  // ======================================================

  void _nextStory() {
    if (!mounted) return;

    // SLIDE BERIKUTNYA DARI USER YANG SAMA
    if (currentStoryIndex < totalStories - 1) {
      setState(() {
        currentStoryIndex++;
      });

      _controller.forward(from: 0);
      return;
    }

    // JIKA SLIDE HABIS, PINDAH KE USER BERIKUTNYA
    if (currentUserIndex < widget.storyNames.length - 1) {
      setState(() {
        currentUserIndex++;
        currentStoryIndex = 0;
      });

      widget.onViewed(currentName);

      _controller.forward(from: 0);
      return;
    }

    // SEMUA STORY SUDAH SELESAI
    Navigator.pop(context);
  }

  // ======================================================
  // PREVIOUS STORY
  // ======================================================

  void _previousStory() {
    if (!mounted) return;

    // KEMBALI KE SLIDE SEBELUMNYA
    if (currentStoryIndex > 0) {
      setState(() {
        currentStoryIndex--;
      });

      _controller.forward(from: 0);
      return;
    }

    // JIKA DI SLIDE PERTAMA, KEMBALI KE USER SEBELUMNYA
    if (currentUserIndex > 0) {
      setState(() {
        currentUserIndex--;
        currentStoryIndex = totalStories - 1;
      });

      widget.onViewed(currentName);

      _controller.forward(from: 0);
      return;
    }

    // JIKA SUDAH USER PERTAMA
    _controller.forward(from: 0);
  }

  // ======================================================
  // PAUSE STORY
  // ======================================================

  void _pauseStory() {
    if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  // ======================================================
  // RESUME STORY
  // ======================================================

  void _resumeStory() {
    if (mounted && !_controller.isAnimating) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // FOTO STORY
          Positioned.fill(
            child: Image.asset(
              storyAssetFor(currentName, currentStoryIndex + 1),
              key: ValueKey('${currentName}_$currentStoryIndex'),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) {
                return const ColoredBox(
                  color: Color(0xFFB7D9F8),
                  child: Center(
                    child: Icon(
                      Icons.image_not_supported_rounded,
                      color: AppColors.navy,
                      size: 55,
                    ),
                  ),
                );
              },
            ),
          ),

          // OVERLAY
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.35),
                      Colors.transparent,
                      Colors.transparent,
                    ],
                    stops: const [0, 0.22, 1],
                  ),
                ),
              ),
            ),
          ),

          // STORY CONTROLS
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 9),

                // PROGRESS BAR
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

                // USER PROFILE HEADER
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
                      Expanded(
                        child: Container(
                          height: 45,
                          padding: const EdgeInsets.symmetric(horizontal: 17),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: Colors.white70),
                          ),
                          alignment: Alignment.centerLeft,
                          child: const Text(
                            'Reply to story...',
                            style: TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      const Icon(
                        Icons.favorite_border_rounded,
                        color: Colors.white,
                        size: 27,
                      ),

                      const SizedBox(width: 12),

                      const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // AREA KLIK KIRI DAN KANAN
          Positioned.fill(
            top: 65,
            bottom: 75,
            child: Row(
              children: [
                // KLIK KIRI
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _previousStory,
                    onLongPressStart: (_) => _pauseStory(),
                    onLongPressEnd: (_) => _resumeStory(),
                    child: const SizedBox.expand(),
                  ),
                ),

                // KLIK KANAN
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _nextStory,
                    onLongPressStart: (_) => _pauseStory(),
                    onLongPressEnd: (_) => _resumeStory(),
                    child: const SizedBox.expand(),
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
                      chat.message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: hasUnread
                            ? const Color(0xFF647A91)
                            : const Color(0xFFA5B2C1),
                        fontSize: 11,
                        fontWeight: hasUnread
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              if (hasUnread)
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

  // AVATAR CHAT
  Widget _buildAvatar() {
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

    return ProfilePhoto(size: 53, name: chat.name);
  }
}
