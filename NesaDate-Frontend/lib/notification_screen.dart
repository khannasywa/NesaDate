part of 'main.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  List<AppNotification> _items = const [];
  bool _loading = true;
  String? _error;
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await notificationService.list();
      int unread = _unreadCount;
      try {
        unread = await notificationService.unreadCount();
      } catch (_) {
        unread = result.items.where((item) => item.isUnread).length;
      }
      if (!mounted) return;
      setState(() {
        _items = result.items;
        _unreadCount = unread;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is ApiException
            ? error.message
            : 'Tidak dapat memuat notifikasi. Coba lagi.';
      });
    }
  }

  Future<void> _readAll() async {
    try {
      await notificationService.readAll();
      if (!mounted) return;
      final now = DateTime.now();
      setState(() {
        _items = _items.map((item) => item.copyWith(readAt: now)).toList();
        _unreadCount = 0;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _markRead(AppNotification notification) async {
    if (!notification.isUnread) return;

    try {
      final updated = await notificationService.markRead(notification.id);
      if (!mounted) return;
      setState(() {
        _items = _items
            .map((item) => item.id == updated.id ? updated : item)
            .toList();
        if (_unreadCount > 0) _unreadCount--;
      });
    } catch (_) {
      // Navigation intent still applies; a failed mark-read is non-fatal.
    }
  }

  Future<void> _confirmDelete(AppNotification notification) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus notifikasi?'),
        content: const Text('Notifikasi ini akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await notificationService.deleteNotification(notification.id);
      if (!mounted) return;
      setState(() {
        _items = _items.where((item) => item.id != notification.id).toList();
        if (notification.isUnread && _unreadCount > 0) _unreadCount--;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  void _openItem(AppNotification notification) {
    _markRead(notification);

    switch (notification.type) {
      case 'message':
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainShell(initial: 3)),
        );
        break;
      case 'like':
      case 'match':
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainShell(initial: 1)),
        );
        break;
      case 'community':
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainShell(initial: 0)),
        );
        break;
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(notification.title ?? 'Notifikasi'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  _NotificationItem _toItem(AppNotification notification) {
    final (icon, action) = switch (notification.type) {
      'like' || 'match' => (Icons.favorite_rounded, _NotifAction.likes),
      'message' => (Icons.chat_bubble_outline_rounded, _NotifAction.chat),
      'community' => (Icons.group_outlined, _NotifAction.none),
      _ => (Icons.campaign_outlined, _NotifAction.none),
    };

    return _NotificationItem(
      notification.title ?? 'Notifikasi',
      notification.body ??
          (notification.actorName != null
              ? 'dari ${notification.actorName}'
              : ''),
      icon,
      action,
      notification: notification,
      isRead: !notification.isUnread,
    );
  }

  Map<String, List<_NotificationItem>> _groupedItems() {
    final now = DateTime.now();
    final groups = <String, List<_NotificationItem>>{};

    for (final notification in _items) {
      final createdAt = notification.createdAt;
      final String label;
      if (createdAt == null) {
        label = 'Last 7 days';
      } else {
        final age = now.difference(createdAt);
        if (age <= const Duration(days: 7)) {
          label = 'Last 7 days';
        } else if (age <= const Duration(days: 14)) {
          label = 'Last 14 days';
        } else if (age <= const Duration(days: 21)) {
          label = 'Last 21 days';
        } else {
          label = 'Last 28 days';
        }
      }
      groups.putIfAbsent(label, () => []).add(_toItem(notification));
    }

    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groupedItems();

    final totalNotifications = _unreadCount;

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

                  IconButton(
                    onPressed: _unreadCount == 0 ? null : _readAll,
                    icon: const Icon(
                      Icons.done_all_rounded,
                      color: AppColors.navy,
                      size: 22,
                    ),
                    tooltip: 'Tandai semua dibaca',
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
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : (_error != null && _items.isEmpty)
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _load,
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 125),
                      children: [
                        if (groups.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 48),
                            child: Center(child: Text('Belum ada notifikasi')),
                          ),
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
                                    color: AppColors.blue.withValues(
                                      alpha: 0.10,
                                    ),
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
                              border: Border.all(
                                color: const Color(0xFFEDF1F8),
                              ),
                            ),
                            child: Column(
                              children: [
                                for (
                                  int i = 0;
                                  i < entry.value.length;
                                  i++
                                ) ...[
                                  _NotificationTile(
                                    item: entry.value[i],
                                    isLast: i == entry.value.length - 1,
                                    isNew: !entry.value[i].isRead,
                                    onTap: entry.value[i].notification == null
                                        ? null
                                        : () => _openItem(
                                            entry.value[i].notification!,
                                          ),
                                    onDelete:
                                        entry.value[i].notification == null
                                        ? null
                                        : () => _confirmDelete(
                                            entry.value[i].notification!,
                                          ),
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
  final AppNotification? notification;
  final bool isRead;

  const _NotificationItem(
    this.title,
    this.subtitle,
    this.icon,
    this.action, {
    this.notification,
    this.isRead = true,
  });
}

// ======================================================
// NOTIFICATION TILE
// ======================================================

class _NotificationTile extends StatelessWidget {
  final _NotificationItem item;
  final bool isLast;
  final bool isNew;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const _NotificationTile({
    super.key,
    required this.item,
    this.isLast = false,
    this.isNew = false,
    this.onTap,
    this.onDelete,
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
      if (onTap != null) {
        onTap!();
        return;
      }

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

            if (onDelete != null)
              IconButton(
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: Color(0xFF8298B8),
                ),
                tooltip: 'Hapus notifikasi',
                visualDensity: VisualDensity.compact,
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
