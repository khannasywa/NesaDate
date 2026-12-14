part of 'main.dart';

final Set<String> likesYouLikedBackNames = {};

final ValueNotifier<int> likesYouLikedBackRevision = ValueNotifier<int>(0);

// ======================================================
// LIKES CONTENT
// ======================================================

class LikesContent extends StatefulWidget {
  const LikesContent({super.key});

  @override
  State<LikesContent> createState() => _LikesContentState();
}

class _LikesContentState extends State<LikesContent> {
  List<LikeEntry> _received = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReceived();
  }

  Future<void> _loadReceived() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await socialService.receivedLikes(perPage: 50);
      if (!mounted) return;
      setState(() {
        _received = result.items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is ApiException
            ? error.message
            : 'Tidak dapat memuat likes. Coba lagi.';
      });
    }
  }

  List<_LikeItem> _toItems(Iterable<LikeEntry> entries) {
    return entries.map((entry) {
      final name = entry.user?.nickname ?? 'Pengguna';
      return _LikeItem(
        name,
        entry.likedBack ? 'You matched with $name' : 'liked your Photo',
        matched: entry.likedBack,
        userId: entry.userId,
        profile: entry.user,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: profileRevision,
      builder: (context, revision, child) {
        if (_loading) {
          return const Scaffold(
            backgroundColor: Color(0xFFF7FAFF),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (_error != null && _received.isEmpty) {
          return Scaffold(
            backgroundColor: const Color(0xFFF7FAFF),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _loadReceived,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          );
        }

        final now = DateTime.now();
        final cutoff = now.subtract(const Duration(days: 7));
        final last7 = _toItems(
          _received.where(
            (entry) =>
                entry.createdAt == null || entry.createdAt!.isAfter(cutoff),
          ),
        );
        final last14 = _toItems(
          _received.where(
            (entry) =>
                entry.createdAt != null && !entry.createdAt!.isAfter(cutoff),
          ),
        );

        final data = <String, List<_LikeItem>>{
          if (last7.isNotEmpty) 'Last 7 days': last7,
          if (last14.isNotEmpty) 'Last 14 days': last14,
        };

        return Scaffold(
          backgroundColor: const Color(0xFFF7FAFF),
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // HEADER
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Likes You',
                              style: TextStyle(
                                color: AppColors.navy,
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'See who is interested in you',
                              style: TextStyle(
                                color: AppColors.grey,
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF4FF),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.favorite_rounded,
                          color: AppColors.blue,
                          size: 23,
                        ),
                      ),
                    ],
                  ),
                ),

                // LIKES LIST
                Expanded(
                  child: ListView(
                    key: ValueKey(revision),
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 110),
                    children: [
                      if (data.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 48),
                          child: Center(
                            child: Text('Belum ada yang menyukai kamu.'),
                          ),
                        ),
                      for (final entry in data.entries) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(2, 15, 2, 12),
                          child: Row(
                            children: [
                              Text(
                                entry.key,
                                style: const TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 14,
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
                                  color: const Color(0xFFEAF4FF),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${entry.value.length} people',
                                  style: const TextStyle(
                                    color: AppColors.blue,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Container(
                                width: 5,
                                height: 5,
                                decoration: const BoxDecoration(
                                  color: AppColors.blue,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                        ),

                        for (final item in entry.value)
                          GestureDetector(
                            onTap: item.profile == null
                                ? null
                                : () => showPublicProfileDetail(
                                    context,
                                    item.profile!,
                                    onBlocked: _loadReceived,
                                  ),
                            child: _LikeTile(item: item),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ======================================================
// LIKE ITEM MODEL
// ======================================================

class _LikeItem {
  final String name;
  final String subtitle;
  final bool matched;
  final int? userId;
  final PublicProfileData? profile;

  const _LikeItem(
    this.name,
    this.subtitle, {
    this.matched = false,
    this.userId,
    this.profile,
  });
}

// ======================================================
// LIKE TILE
// ======================================================

class _LikeTile extends StatelessWidget {
  final _LikeItem item;

  const _LikeTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final second = secondPhotoForName(item.name);

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFEDF2F8), width: 1),
      ),
      child: SizedBox(
        height: 65,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // PROFILE PHOTO
            SizedBox(
              width: 76,
              height: 65,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (second == null)
                    Positioned(
                      left: 0,
                      top: 5,
                      child: _LikePhotoBadge(
                        name: item.name,
                        matched: item.matched,
                      ),
                    )
                  else ...[
                    Positioned(
                      left: 0,
                      top: 2,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: ProfilePhoto(size: 48, name: item.name),
                      ),
                    ),
                    Positioned(
                      left: 23,
                      top: 15,
                      child: _LikePhotoBadge(
                        name: item.name,
                        asset: second,
                        matched: item.matched,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(width: 7),

            // NAME AND SUBTITLE
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF17243B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.grey,
                        fontSize: 10.5,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(width: 4),

            // ACTION BUTTON
            ValueListenableBuilder<int>(
              valueListenable: likesYouLikedBackRevision,
              builder: (context, revision, child) {
                final alreadyLikedBack = likesYouLikedBackNames.contains(
                  item.name,
                );

                if (!item.matched && alreadyLikedBack) {
                  return const SizedBox.shrink();
                }

                return SizedBox(
                  width: item.matched ? 76 : 82,
                  height: 30,
                  child: FilledButton(
                    onPressed: () async {
                      if (item.matched) {
                        go(
                          context,
                          ChatRoomScreen(
                            name: item.name,
                            otherUserId: item.userId,
                          ),
                        );
                        return;
                      }

                      final messenger = ScaffoldMessenger.of(context);
                      final userId = item.userId;
                      if (userId == null) {
                        likesYouLikedBackNames.add(item.name);
                        likesYouLikedBackRevision.value++;
                        go(context, MatchedScreen(matchedName: item.name));
                        return;
                      }

                      try {
                        final result = await socialService.likeUser(userId);
                        likesYouLikedBackNames.add(item.name);
                        likesYouLikedBackRevision.value++;

                        if (!context.mounted) return;
                        if (result.matched) {
                          go(
                            context,
                            MatchedScreen(
                              matchedName: item.name,
                              otherUserId: item.userId,
                            ),
                          );
                        } else {
                          messenger.showSnackBar(
                            const SnackBar(content: Text('Suka terkirim.')),
                          );
                        }
                      } on ApiException catch (error) {
                        messenger.showSnackBar(
                          SnackBar(content: Text(error.message)),
                        );
                      } catch (_) {
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Tidak dapat mengirim suka. Coba lagi.',
                            ),
                          ),
                        );
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: item.matched
                          ? const Color(0xFFEAF4FF)
                          : AppColors.blue,
                      foregroundColor: item.matched
                          ? AppColors.blue
                          : Colors.white,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: Text(
                      item.matched ? 'Message' : 'Like Back',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================
// PROFILE PHOTO BADGE
// ======================================================

// ======================================================
// PROFILE PHOTO BADGE
// ======================================================

class _LikePhotoBadge extends StatelessWidget {
  final String name;
  final String? asset;
  final bool matched;

  const _LikePhotoBadge({
    required this.name,
    this.asset,
    required this.matched,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 54,
      height: 54,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: ProfilePhoto(size: 50, name: name, asset: asset),
          ),
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: 21,
              height: 21,
              decoration: BoxDecoration(
                color: matched ? AppColors.blue : const Color(0xFFF42A3C),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Icon(
                matched ? Icons.people_rounded : Icons.favorite_rounded,
                color: Colors.white,
                size: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
