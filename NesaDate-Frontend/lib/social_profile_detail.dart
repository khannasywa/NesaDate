part of 'main.dart';

/// Detail sheet for another user's public profile (data already fetched
/// via discover/likes/matches/favorites — the backend has no
/// `GET /profile/{id}` endpoint). Actions call the social APIs directly;
/// [onBlocked] lets the caller drop the profile from its list.
Future<void> showPublicProfileDetail(
  BuildContext context,
  PublicProfileData profile, {
  VoidCallback? onBlocked,
}) async {
  if (profile.profileHidden) {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Profil disembunyikan'),
        content: const Text(
          'Pengguna ini membatasi siapa yang dapat melihat profilnya.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
    return;
  }

  final messenger = ScaffoldMessenger.of(context);

  Future<void> runAction(
    Future<void> Function() action,
    String successMessage,
  ) async {
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(successMessage)));
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Terjadi kesalahan. Silakan coba lagi.')),
      );
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      final rows = <(String, String)>[
        if (profile.age != null) ('Umur', profile.age.toString()),
        if (profile.genderLabel != null && profile.genderLabel!.isNotEmpty)
          ('Gender', profile.genderLabel!),
        if (profile.campusName != null && profile.campusName!.isNotEmpty)
          ('Kampus', profile.campusName!),
        if (profile.faculty != null && profile.faculty!.isNotEmpty)
          ('Fakultas', profile.faculty!),
        if (profile.studyProgram != null && profile.studyProgram!.isNotEmpty)
          ('Program studi', profile.studyProgram!),
        if (profile.enrollmentYear != null)
          ('Angkatan', profile.enrollmentYear.toString()),
        if (profile.city != null || profile.province != null)
          ('Lokasi', profile.locationLabel),
        if (profile.bio != null && profile.bio!.isNotEmpty)
          ('Bio', profile.bio!),
      ];

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 12),
                for (final (label, value) in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.navy,
                        ),
                        children: [
                          TextSpan(
                            text: '$label: ',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: value),
                        ],
                      ),
                    ),
                  ),
                if (profile.interests.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final interest in profile.interests)
                        Chip(label: Text(interest.name)),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          go(
                            context,
                            ChatRoomScreen(
                              name: profile.nickname ?? 'Pengguna',
                              otherUserId: profile.userId,
                            ),
                          );
                        },
                        child: const Text('Pesan'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          final result = await runAction(() async {
                            final likeResult = await socialService.likeUser(
                              profile.userId,
                            );
                            if (likeResult.matched) {
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Match! Kalian saling menyukai.',
                                  ),
                                ),
                              );
                            }
                          }, 'Suka terkirim.');
                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                          }
                          return result;
                        },
                        child: const Text('Suka'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          await runAction(
                            () => socialService.addFavorite(profile.userId),
                            'Ditambahkan ke favorit.',
                          );
                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                          }
                        },
                        child: const Text('Favorit'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: sheetContext,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('Blokir pengguna?'),
                          content: Text(
                            '${profile.nickname ?? 'Pengguna ini'} tidak akan dapat melihat atau berinteraksi denganmu.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false),
                              child: const Text('Batal'),
                            ),
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, true),
                              child: const Text('Blokir'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true) return;

                      await runAction(
                        () => socialService.blockUser(profile.userId),
                        'Pengguna diblokir.',
                      );
                      onBlocked?.call();
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                    },
                    child: const Text(
                      'Blokir',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
