part of 'main.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<_NotificationItem>>{
      'Last 7 days': const [
        _NotificationItem(
          'Profile Update',
          'Lengkapi Profilemu!',
          Icons.person_outline_rounded,
          _NotifAction.profile,
        ),
        _NotificationItem(
          'App Announcement',
          'Informasi terbaru NesaDate',
          Icons.campaign_outlined,
          _NotifAction.none,
        ),
        _NotificationItem(
          'New Message',
          'Ada pesan baru masuk',
          Icons.chat_bubble_outline_rounded,
          _NotifAction.chat,
        ),
        _NotificationItem(
          'Chat Reminder',
          'Pengingat untuk membalas percakapan',
          Icons.mark_chat_unread_outlined,
          _NotifAction.chat,
        ),
      ],
      'Last 14 days': const [
        _NotificationItem(
          'New Message',
          'Ada pesan baru masuk',
          Icons.chat_bubble_outline_rounded,
          _NotifAction.chat,
        ),
        _NotificationItem(
          'Chat Reminder',
          'Pengingat untuk membalas percakapan',
          Icons.mark_chat_unread_outlined,
          _NotifAction.chat,
        ),
        _NotificationItem(
          'Profile Likes',
          '2 Orang Menyukai profilemu',
          Icons.favorite_rounded,
          _NotifAction.likes,
        ),
        _NotificationItem(
          'Profile Likes',
          '6 Orang Menyukai profilemu',
          Icons.favorite_rounded,
          _NotifAction.likes,
        ),
      ],
      'Last 21 days': const [
        _NotificationItem(
          'System Notification',
          'Informasi terkait keamanan akun',
          Icons.shield_outlined,
          _NotifAction.none,
        ),
        _NotificationItem(
          'Profile Likes',
          '1 Orang Menyukai profilemu',
          Icons.favorite_rounded,
          _NotifAction.likes,
        ),
        _NotificationItem(
          'New Message',
          'Ada pesan baru masuk',
          Icons.chat_bubble_outline_rounded,
          _NotifAction.chat,
        ),
      ],
      'Last 28 days': const [
        _NotificationItem(
          'New Message',
          'Ada pesan baru masuk',
          Icons.chat_bubble_outline_rounded,
          _NotifAction.chat,
        ),
      ],
    };

    final totalNotifications = groups.values.fold<int>(
      0,
      (sum, items) => sum + items.length,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFE),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // HEADER
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 22, 18),
              child: Row(
                children: [
                  // BACK TO HOMEPAGE
                  IconButton(
                    onPressed: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (_) => const MainShell(initial: 0),
                        ),
                        (route) => false,
                      );
                    },
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: AppColors.navy,
                      size: 21,
                    ),
                    splashRadius: 22,
                  ),

                  const SizedBox(width: 3),

                  // TITLE
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Notification',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Stay updated with what’s happening.',
                          style: TextStyle(
                            color: AppColors.grey.withValues(alpha: 0.9),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // NOTIFICATION COUNT
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.blue.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notifications_active_outlined,
                          color: AppColors.blue,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$totalNotifications',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // NOTIFICATION LIST
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 125),
                children: [
                  for (final entry in groups.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(
                        top: 15,
                        bottom: 11,
                        left: 2,
                      ),
                      child: Row(
                        children: [
                          Text(
                            entry.key,
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.blue.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${entry.value.length}',
                              style: TextStyle(
                                color: AppColors.blue,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFEDF1F8)),
                      ),
                      child: Column(
                        children: [
                          for (int i = 0; i < entry.value.length; i++) ...[
                            _NotificationTile(
                              item: entry.value[i],
                              isLast: i == entry.value.length - 1,
                              isNew: entry.key == 'Last 7 days' && i == 2,
                            ),
                            if (i != entry.value.length - 1)
                              const Padding(
                                padding: EdgeInsets.only(left: 70),
                                child: Divider(
                                  height: 1,
                                  thickness: 0.7,
                                  color: Color(0xFFF0F2F7),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NesaBottomNav(
        index: 0,
        onTap: (i) => Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => MainShell(initial: i)),
        ),
      ),
    );
  }
}

// ======================================================
// NOTIFICATION MODEL
// ======================================================

enum _NotifAction { chat, likes, profile, none }

class _NotificationItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final _NotifAction action;

  const _NotificationItem(this.title, this.subtitle, this.icon, this.action);
}

// ======================================================
// NOTIFICATION TILE
// ======================================================

class _NotificationTile extends StatelessWidget {
  final _NotificationItem item;
  final bool isLast;
  final bool isNew;

  const _NotificationTile({
    super.key,
    required this.item,
    this.isLast = false,
    this.isNew = false,
  });

  @override
  Widget build(BuildContext context) {
    void openChat() {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainShell(initial: 3)),
      );
    }

    Color iconColor;
    Color iconBackground;

    switch (item.action) {
      case _NotifAction.likes:
        iconColor = const Color(0xFFEF7296);
        iconBackground = const Color(0xFFFFF0F5);
        break;
      case _NotifAction.profile:
        iconColor = AppColors.blue;
        iconBackground = const Color(0xFFEDF5FF);
        break;
      case _NotifAction.chat:
        iconColor = const Color(0xFF5B9BEA);
        iconBackground = const Color(0xFFEDF5FF);
        break;
      case _NotifAction.none:
        iconColor = const Color(0xFF8298B8);
        iconBackground = const Color(0xFFF0F3F8);
        break;
    }

    void handleTap() {
      switch (item.action) {
        case _NotifAction.chat:
          openChat();
          break;
        case _NotifAction.likes:
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const MainShell(initial: 1)),
          );
          break;
        case _NotifAction.profile:
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const MainShell(initial: 4)),
          );
          break;
        case _NotifAction.none:
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(item.title),
              behavior: SnackBarBehavior.floating,
            ),
          );
          break;
      }
    }

    return InkWell(
      onTap: handleTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 15),
        child: Row(
          children: [
            // ICON
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: iconBackground,
                shape: BoxShape.circle,
              ),
              child: Icon(item.icon, color: iconColor, size: 22),
            ),

            const SizedBox(width: 12),

            // TEXT
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (isNew) ...[
                        const SizedBox(width: 6),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: AppColors.blue,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF929BAD),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),

            // MESSAGE BUTTON
            if (item.action == _NotifAction.chat) ...[
              const SizedBox(width: 8),
              SizedBox(
                height: 30,
                child: FilledButton(
                  onPressed: openChat,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: const Text(
                    'Message',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
