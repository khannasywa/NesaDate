part of 'main.dart';

class MatchedScreen extends StatelessWidget {
  final String matchedName;
  final int? otherUserId;

  const MatchedScreen({super.key, required this.matchedName, this.otherUserId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      backgroundColor: AppColors.chatBg,
      body: SafeArea(
        bottom: false,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFDDEEFF), Color(0xFFC9E2FF), Color(0xFFEAF4FF)],
              stops: [0.0, 0.55, 1.0],
            ),
          ),

          child: Column(
            children: [
              // CLOSE BUTTON
              Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 12, 0, 0),
                  child: GestureDetector(
                    onTap: () => Navigator.maybePop(context),
                    child: Container(
                      width: 46,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFE4EEFC),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF285F9E)
                                .withValues(alpha: .12),
                            blurRadius: 16,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: AppColors.navy,
                        size: 23,
                      ),
                    ),
                  ),
                ),
              ),

              // PHOTO SECTION
              Expanded(
                flex: 5,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final h = constraints.maxHeight;

                    final cardWidth = w * 0.43;
                    final cardHeight = cardWidth * 1.22;

                    // FOTO PROFIL PENGGUNA YANG LOGIN
                    Widget _myPhotoCard() {
                      return ValueListenableBuilder<int>(
                        valueListenable: profileRevision,
                        builder: (context, revision, child) {
                          Widget photo;

                          if (AppState.photoBytes != null) {
                            photo = Image.memory(
                              AppState.photoBytes!,
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) {
                                return PhotoCover(
                                  name: AppState.nickname,
                                  radius: BorderRadius.zero,
                                );
                              },
                            );
                          } else if (AppState.photoAsset != null &&
                              AppState.photoAsset!.isNotEmpty) {
                            photo = Image.asset(
                              AppState.photoAsset!,
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) {
                                return PhotoCover(
                                  name: AppState.nickname,
                                  radius: BorderRadius.zero,
                                );
                              },
                            );
                          } else {
                            photo = PhotoCover(
                              name: AppState.nickname,
                              radius: BorderRadius.zero,
                            );
                          }

                          return Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(21),
                              border: Border.all(color: Colors.white, width: 5),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF3979C4)
                                      .withValues(alpha: .22),
                                  blurRadius: 23,
                                  spreadRadius: 1,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: photo,
                            ),
                          );
                        },
                      );
                    }

                    return Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        // FIRST PHOTO
                        Positioned(
                          left: w * 0.08,
                          top: h * 0.18,
                          child: Transform.rotate(
                            angle: -0.09,
                            child: SizedBox(
                              width: cardWidth,
                              height: cardHeight,
                              child: _myPhotoCard(),
                            ),
                          ),
                        ),

                        // SECOND PHOTO
                        Positioned(
                          right: w * 0.08,
                          top: h * 0.34,
                          child: Transform.rotate(
                            angle: 0.09,
                            child: SizedBox(
                              width: cardWidth,
                              height: cardHeight,
                              child: _photoCard(matchedName),
                            ),
                          ),
                        ),
                        // DECORATIVE SPARKLES
                        Positioned(
                          top: h * 0.10,
                          right: w * 0.15,
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            color: Colors.white,
                            size: 25,
                          ),
                        ),

                        Positioned(
                          bottom: h * 0.12,
                          left: w * 0.17,
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            color: Colors.white.withValues(alpha: .85),
                            size: 19,
                          ),
                        ),
                        // HEART
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Colors.white, Color(0xFFEAF4FF)],
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF91C2FF)
                                    .withValues(alpha: .40),
                                blurRadius: 22,
                                spreadRadius: 2,
                                offset: const Offset(0, 7),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.favorite_rounded,
                            color: AppColors.blue,
                            size: 38,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              // MATCH BADGE
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .85),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: const Color(0xFFD5E8FF)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF5F9FE5).withValues(alpha: .10),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.favorite_rounded,
                      color: AppColors.blue,
                      size: 13,
                    ),
                    SizedBox(width: 7),
                    Text(
                      'A NEW CONNECTION',
                      style: TextStyle(
                        color: AppColors.blue,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),
              // TITLE
              const Text(
                'You matched!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 34,
                  color: AppColors.navy,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1,
                ),
              ),

              const SizedBox(height: 8),

              // SUBTITLE
              Column(
                children: [
                  Text(
                    'You and $matchedName liked each other.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF40576E),
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Say hello and start a conversation!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8295AC),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // MESSAGE
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 52),
                child: NDButton(
                  'Message',
                  height: 46,
                  textSize: 14,
                  onTap: () {
                    go(
                      context,
                      ChatRoomScreen(
                        name: matchedName,
                        otherUserId: otherUserId,
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 12),

              // LATER
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 65),
                child: SizedBox(
                  height: 46,
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.maybePop(context),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.navy,
                      side: const BorderSide(
                        color: Color(0xFFD7E8FF),
                        width: 1.5,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'Later',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 94),
            ],
          ),
        ),
      ),

      // BOTTOM NAVIGATION
      bottomNavigationBar: NesaBottomNav(
        index: 2,
        onTap: (i) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => MainShell(initial: i)),
          );
        },
      ),
    );
  }

  // PHOTO CARD
  Widget _photoCard(String name) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: Colors.white, width: 5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3979C4).withValues(alpha: .22),
            blurRadius: 23,
            spreadRadius: 1,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: PhotoCover(name: name, radius: BorderRadius.zero),
      ),
    );
  }
}
