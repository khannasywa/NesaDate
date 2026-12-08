part of 'main.dart';

final Set<String> likesYouLikedBackNames = {};

final ValueNotifier<int> likesYouLikedBackRevision = ValueNotifier<int>(0);

// ======================================================
// LIKES CONTENT
// ======================================================

class LikesContent extends StatelessWidget {
  const LikesContent({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: profileRevision,
      builder: (context, revision, child) {
        // Likes dari semua gender digabung.

        const last7 = <_LikeItem>[
          _LikeItem('Rey', 'and two other liked your Photo'),
          _LikeItem('Cika', 'You matched with Cika', matched: true),
          _LikeItem('Lisa', 'and two other liked your Photo'),
          _LikeItem('Intan', 'liked your Photo'),
          _LikeItem('Putri', 'liked your Photo'),
          _LikeItem('Yuna', 'and two other liked your Photo'),
          _LikeItem('Zahra', 'and two other liked your Photo'),
          _LikeItem('Naomi', 'You matched with Naomi', matched: true),
          _LikeItem('Nathan', 'and two other liked your Photo'),
          _LikeItem('Elvano', 'You matched with Elvano', matched: true),
          _LikeItem('Rafka', 'liked your Photo'),
          _LikeItem('Alvaro', 'liked your Photo'),
          _LikeItem('Arsen', 'liked your Photo'),
          _LikeItem('Keanu', 'You matched with Keanu', matched: true),
          _LikeItem('Naufal', 'liked your Photo'),
          _LikeItem('Rayhan', 'liked your Photo'),
        ];

        const last14 = <_LikeItem>[
          _LikeItem('Luna', 'and two other liked your Photo'),
          _LikeItem('Reva', 'You matched with Reva', matched: true),
          _LikeItem('Yukii', 'You matched with yukii', matched: true),
          _LikeItem('Vanessha', 'liked your Photo'),
          _LikeItem('Farel', 'liked your Photo'),
          _LikeItem('Davin', 'You matched with Davin', matched: true),
          _LikeItem('Rafael', 'liked your Photo'),
          _LikeItem('Adrian', 'liked your Photo'),
          _LikeItem('Zayyan', 'You matched with Zayyan', matched: true),
          _LikeItem('Axcel', 'liked your Photo'),
          _LikeItem('Revan', 'liked your Photo'),
        ];

        final data = <String, List<_LikeItem>>{
          'Last 7 days': last7,
          'Last 14 days': last14,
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

                        for (final item in entry.value) _LikeTile(item: item),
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

  const _LikeItem(this.name, this.subtitle, {this.matched = false});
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
                    onPressed: () {
                      if (item.matched) {
                        go(context, ChatRoomScreen(name: item.name));
                      } else {
                        likesYouLikedBackNames.add(item.name);
                        likesYouLikedBackRevision.value++;

                        go(context, MatchedScreen(matchedName: item.name));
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
