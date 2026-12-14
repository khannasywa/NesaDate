part of 'main.dart';

class ChatRoomScreen extends StatefulWidget {
  final String name;
  final bool isGroup;
  final String? initialMessage;
  final String? storyReplyAsset;
  final String? storyReplyText;

  /// Server-backed mode when either is provided: [conversationId] opens an
  /// existing conversation, [otherUserId] opens/reuses the direct
  /// conversation with that user. Without both, the legacy local history
  /// flow is used unchanged. [storyReplyId] sends an initial server
  /// story reply with [storyReplyText].
  final int? conversationId;
  final int? otherUserId;
  final int? storyReplyId;

  const ChatRoomScreen({
    super.key,
    this.name = 'Naila',
    this.isGroup = false,
    this.initialMessage,
    this.storyReplyAsset,
    this.storyReplyText,
    this.conversationId,
    this.otherUserId,
    this.storyReplyId,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final controller = TextEditingController();
  final scroll = ScrollController();

  bool _isReplying = false;
  bool _isLoading = true;

  bool _isFavorite = false;
  bool _isBlocked = false;

  final List<_Msg> messages = [];

  bool get _isServerMode =>
      widget.conversationId != null || widget.otherUserId != null;
  int? _resolvedConversationId;
  Map<String, String>? _mediaHeaders;

  String get _roomId => ChatHistoryStore.roomId(widget.name, widget.isGroup);

  List<String> get members {
    switch (widget.name.toLowerCase()) {
      case 'sre unesa':
        return ['Bima', 'Lia', 'Rafi', 'Nanda'];
      case 'stopia':
        return ['Lia', 'Dinda', 'Raka', 'Fahri'];
      case 'bem unesa':
        return ['Devi', 'Aldi', 'Nisa', 'Reno'];
      default:
        return ['Naila', 'Raisa', 'Aurel', 'Azka'];
    }
  }

  @override
  void initState() {
    super.initState();
    _resolvedConversationId = widget.conversationId;
    if (_isServerMode) {
      _loadServerHistory();
    } else {
      _loadHistory();
    }
    _loadChatActions();
  }

  _Msg _toServerMsg(AppMessage message) {
    return _Msg(
      message.body ?? '',
      message.senderId != null &&
          message.senderId == sessionController.user?.id,
      sender: message.senderNickname,
      serverId: message.id,
      mediaUrl: message.mediaUrl,
      storyId: message.storyId,
    );
  }

  Future<void> _loadServerHistory() async {
    final token = await tokenStorage.readToken();
    if (token != null && token.isNotEmpty) {
      _mediaHeaders = {'Authorization': 'Bearer $token'};
    }

    try {
      if (_resolvedConversationId == null && widget.otherUserId != null) {
        final conversation = await conversationService.openDirect(
          widget.otherUserId!,
        );
        _resolvedConversationId = conversation.id;
      }

      final conversationId = _resolvedConversationId;
      if (conversationId == null) {
        await _loadHistory();
        return;
      }

      final page = await conversationService.getMessages(conversationId);
      if (!mounted) return;

      setState(() {
        messages
          ..clear()
          ..addAll(page.items.map(_toServerMsg));
        _isLoading = false;
      });

      if (widget.storyReplyId != null &&
          widget.storyReplyText != null &&
          widget.storyReplyText!.trim().isNotEmpty) {
        final reply = await conversationService.sendStoryReply(
          conversationId,
          widget.storyReplyId!,
          widget.storyReplyText!.trim(),
        );
        if (!mounted) return;
        setState(() => messages.add(_toServerMsg(reply)));
      }

      if (page.items.isNotEmpty) {
        try {
          await conversationService.markRead(
            conversationId,
            lastReadMessageId: page.items.last.id,
          );
        } catch (_) {
          // Read cursor is best-effort; messages are already displayed.
        }
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat memuat pesan. Periksa koneksi kamu.'),
        ),
      );
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToEnd();
    });
  }

  Future<void> _loadHistory() async {
    final savedMessages = await ChatHistoryStore.load(
      _roomId,
      initialMessages: widget.isGroup
          ? null
          : ChatHistoryStore.initialHistory(widget.name, widget.initialMessage),
      initialMessage: widget.isGroup ? null : widget.initialMessage,
    );

    if (!mounted) return;

    final restoredMessages = savedMessages.map((item) {
      return _Msg(
        item['text']?.toString() ?? '',
        item['mine'] == true,
        sender: item['sender']?.toString(),
        storyImageAsset: item['storyImageAsset']?.toString(),
        storyOwner: item['storyOwner']?.toString(),
      );
    }).toList();

    // TAMBAHKAN STORY YANG SEDANG DIREPLY
    if (widget.storyReplyAsset != null && !widget.isGroup) {
      restoredMessages.add(
        _Msg(
          '',
          true,
          storyImageAsset: widget.storyReplyAsset,
          storyOwner: widget.name,
        ),
      );
    }

    setState(() {
      messages
        ..clear()
        ..addAll(restoredMessages);

      _isLoading = false;
    });

    // SIMPAN STORY REPLY KE RIWAYAT CHAT
    if (widget.storyReplyAsset != null && !widget.isGroup) {
      await _saveHistory();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToEnd();
    });
  }

  Future<void> _saveHistory() async {
    if (_isServerMode) return; // Server history is authoritative; never mix.

    await ChatHistoryStore.save(
      _roomId,
      messages.map((message) {
        return {
          'text': message.text,
          'mine': message.mine,
          'sender': message.sender,
          'storyImageAsset': message.storyImageAsset,
          'storyOwner': message.storyOwner,
        };
      }).toList(),
    );
  }

  // ======================================================
  // LOAD FAVORITE & BLOCK STATUS
  // ======================================================

  Future<void> _loadChatActions() async {
    if (_isServerMode) {
      final prefs = await SharedPreferences.getInstance();
      var blocked = false;
      final otherUserId = widget.otherUserId;
      if (otherUserId != null) {
        try {
          final blockedUsers = await socialService.blockedUsers(perPage: 50);
          blocked = blockedUsers.items.any(
            (entry) => entry.userId == otherUserId,
          );
        } catch (_) {
          blocked = false;
        }
      }
      if (!mounted) return;
      setState(() {
        _isBlocked = blocked;
        _isFavorite = prefs.getBool('nesadate_favorite_$_roomId') ?? false;
      });
      return;
    }

    final prefs = await SharedPreferences.getInstance();

    final blockedNames =
        prefs.getStringList('nesadate_blocked_names') ?? <String>[];

    final savedStatus = prefs.getBool('nesadate_blocked_$_roomId');

    final isBlocked = widget.isGroup
        ? false
        : (savedStatus ??
              blockedNames.any(
                (item) => item.toLowerCase() == widget.name.toLowerCase(),
              ));

    // Sinkronisasi daftar Blocked
    if (!widget.isGroup) {
      if (isBlocked) {
        if (!blockedNames.any(
          (item) => item.toLowerCase() == widget.name.toLowerCase(),
        )) {
          blockedNames.add(widget.name);
        }
      } else {
        blockedNames.removeWhere(
          (item) => item.toLowerCase() == widget.name.toLowerCase(),
        );
      }

      await prefs.setStringList('nesadate_blocked_names', blockedNames);
    }

    if (!mounted) return;

    blockedChatNames.value = List<String>.from(blockedNames);

    setState(() {
      _isFavorite = prefs.getBool('nesadate_favorite_$_roomId') ?? false;
      _isBlocked = isBlocked;
    });
  }

  // ======================================================
  // TOGGLE FAVORITE
  // ======================================================

  Future<void> _toggleFavorite() async {
    final nextValue = !_isFavorite;

    final prefs = await SharedPreferences.getInstance();

    // Simpan status Favorite, bukan Block
    await prefs.setBool('nesadate_favorite_$_roomId', nextValue);

    ChatHistoryStore.actionsRevision.value++;

    if (!mounted) return;

    setState(() {
      _isFavorite = nextValue;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextValue
              ? '${widget.name} ditambahkan ke favorit ❤️'
              : '${widget.name} dihapus dari favorit',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ======================================================
  // BLOCK / UNBLOCK
  // ======================================================

  Future<void> _toggleBlock() async {
    final nextValue = !_isBlocked;

    if (nextValue) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text('Blokir ${widget.name}?'),
            content: Text(
              'Kamu tidak bisa mengirim pesan kepada '
              '${widget.name} selama kontak ini diblokir.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text('Batal'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                child: const Text(
                  'Blokir',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          );
        },
      );

      if (confirmed != true) return;
    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('nesadate_blocked_$_roomId', nextValue);
    ChatHistoryStore.actionsRevision.value++;
    if (!mounted) return;

    setState(() {
      _isBlocked = nextValue;

      if (nextValue) {
        _isReplying = false;
        controller.clear();
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextValue
              ? '${widget.name} berhasil diblokir'
              : 'Blokir ${widget.name} dibatalkan',
        ),
      ),
    );
  }

  // ======================================================
  // FAKE VOICE CALL
  // ======================================================

  void _showFakeCall() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
          ),
          child: Padding(
            padding: const EdgeInsets.all(25),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),

                if (widget.isGroup)
                  const CircleAvatar(
                    radius: 45,
                    backgroundColor: Color(0xFFEAF3FC),
                    child: Icon(
                      Icons.groups_rounded,
                      size: 43,
                      color: AppColors.navy,
                    ),
                  )
                else
                  ProfilePhoto(size: 90, name: widget.name),

                const SizedBox(height: 18),

                Text(
                  widget.name,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),

                const SizedBox(height: 7),

                const Text(
                  'Memanggil...',
                  style: TextStyle(color: AppColors.grey, fontSize: 14),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Panggilan suara NesaDate',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF9AA9B8), fontSize: 11),
                ),

                const SizedBox(height: 28),

                GestureDetector(
                  onTap: () {
                    Navigator.pop(dialogContext);
                  },
                  child: Container(
                    width: 62,
                    height: 62,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE53935),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.call_end_rounded,
                      color: Colors.white,
                      size: 29,
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'Akhiri panggilan',
                  style: TextStyle(fontSize: 12, color: AppColors.grey),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    controller.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    if (!scroll.hasClients) return;

    scroll.animateTo(
      scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  Future<void> _send() async {
    final text = controller.text.trim();

    if (_isServerMode) {
      await _sendToServer(text);
      return;
    }

    if (text.isEmpty || _isReplying || _isLoading || _isBlocked) {
      return;
    }
    setState(() {
      messages.add(_Msg(text, true));
      controller.clear();
      _isReplying = true;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToEnd();
    });

    await _saveHistory();

    if (!mounted) return;

    await _automaticReply(text);
  }

  Future<void> _sendToServer(String text) async {
    final conversationId = _resolvedConversationId;
    if (text.isEmpty || _isLoading || _isBlocked || conversationId == null) {
      return;
    }

    final optimistic = _Msg(text, true);
    setState(() {
      messages.add(optimistic);
      controller.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());

    try {
      final sent = await conversationService.sendText(conversationId, text);
      if (!mounted) return;
      setState(() {
        final index = messages.indexOf(optimistic);
        if (index >= 0) {
          messages[index] = _toServerMsg(sent);
        } else {
          messages.add(_toServerMsg(sent));
        }
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        messages.remove(optimistic);
        controller.text = text;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        messages.remove(optimistic);
        controller.text = text;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat mengirim pesan. Coba lagi.')),
      );
    }
  }

  // MEMBUAT BALASAN BERDASARKAN ISI PESAN

  // HELPER UNTUK MEMERIKSA KATA
  bool _containsAny(String text, List<String> words) {
    return words.any((word) => text.contains(word));
  }

  // ======================================================
  // PERSONAL CHAT
  // ======================================================

  String _makePersonalReply(String message) {
    final text = message.toLowerCase().trim();

    // SAPAAN
    if (_containsAny(text, ['halo', 'hai', 'hey', 'hello'])) {
      return 'Halooo! Lagi ngapain nih?';
    }

    // GAME
    if (_containsAny(text, ['roblox', 'game', 'gaming', 'mabar'])) {
      return 'Wihh main apa di Roblox? Aku juga suka main game wkwk.';
    }

    // KONDISI
    if (_containsAny(text, ['sehat', 'sehatt', 'baik', 'fine'])) {
      return 'Syukurlahh! Hari ini ada kegiatan apa?';
    }

    if (_containsAny(text, ['capek', 'lelah', 'pusing'])) {
      return 'Aduhh, jangan lupa istirahat yaa. Dari tadi sibuk apa?';
    }

    if (_containsAny(text, ['sedih', 'galau', 'bad mood'])) {
      return 'Kenapaa? Cerita aja kalau kamu mau, aku dengerin.';
    }

    if (_containsAny(text, ['seneng', 'bahagia', 'happy'])) {
      return 'Wahh ikut seneng dengernya! Ada kabar baik ya?';
    }

    // AKTIVITAS
    if (_containsAny(text, ['lagi apa', 'ngapain', 'sedang apa'])) {
      return 'Lagi santai aja nih sambil main HP. Kamu sendiri?';
    }

    if (_containsAny(text, ['main', 'bermain'])) {
      return 'Asikk, biasanya kamu suka main apa lagi selain itu?';
    }

    // ASAL / TEMPAT
    if (_containsAny(text, ['asal mana', 'dari mana', 'tinggal di mana'])) {
      return 'Aku tinggal di sekitar Surabaya nih. Kamu juga?';
    }

    if (_containsAny(text, ['rumah', 'kos', 'kost'])) {
      return 'Ohh gituu, sekarang lagi di rumah atau di luar?';
    }

    // KULIAH
    if (_containsAny(text, ['kuliah', 'kelas', 'dosen'])) {
      return 'Hari ini kelasnya sampai jam berapa?';
    }

    if (_containsAny(text, ['tugas', 'deadline', 'praktikum'])) {
      return 'Waduhh tugas lagi 😭 Udah selesai atau masih dikerjain?';
    }

    // MAKAN
    if (_containsAny(text, ['makan', 'lapar', 'kuliner'])) {
      return 'Kamu udah makan belum? Aku jadi pengen makan juga wkwk.';
    }

    if (_containsAny(text, ['seblak', 'bakso', 'mie ayam'])) {
      return 'Wahh enak banget itu. Jadi pengen juga 😭';
    }

    // PERCAKAPAN PERSONAL
    if (_containsAny(text, ['kangen', 'rindu'])) {
      return 'Ih masa sih? Wkwkwk aku jadi salting 😭';
    }

    if (_containsAny(text, ['makasih', 'terima kasih'])) {
      return 'Sama-samaaa! Santai ajaa.';
    }

    if (_containsAny(text, ['maaf', 'sorry'])) {
      return 'Gapapa kokk, nggak perlu minta maaf.';
    }

    if (_containsAny(text, ['wkwk', 'haha', 'hehe'])) {
      return 'HAHAHA apaan sih, kamu ada-ada aja 😭';
    }

    // JAWABAN SINGKAT
    if (['iya', 'iyaa', 'iyah', 'ya', 'yup', 'betul'].contains(text)) {
      return 'Hehehe okee. Terus cerita dong, ada apa lagi?';
    }

    if (['enggak', 'nggak', 'gak', 'ga', 'tidak'].contains(text)) {
      return 'Oalahh wkwk, kirain iya.';
    }

    // PERTANYAAN UMUM
    if (text.contains('?')) {
      if (text.contains('kamu')) {
        return 'Hmm kalau aku sih tergantung situasinya wkwk. Kamu sendiri gimana?';
      }

      return 'Wahh menarik juga pertanyaannya. Menurut kamu gimana?';
    }

    // RESPONS CADANGAN
    final replies = [
      'Wihh seru juga. Terus gimana ceritanya?',
      'Wkwkwk iya juga yaa.',
      'Ohh gituu, baru tau aku.',
      'Terus terus? Aku jadi penasaran.',
      'HAHAHA kok bisa sih?',
      'Btw kamu biasanya suka ngapain kalau lagi senggang?',
      'Asikk, cerita lagi dong.',
      'Oalahh, terus sekarang gimana?',
      'Wahh menarik nih.',
      'Eh ngomong-ngomong, hari ini kamu sibuk nggak?',
    ];

    return replies[messages.length % replies.length];
  }

  // ======================================================
  // GROUP CHAT
  // ======================================================

  String _makeGroupReply(
    String message,
    String sender,
    int index,
    String previousReply,
  ) {
    final text = message.toLowerCase();
    final previous = previousReply.toLowerCase();

    // Balasan anggota berikutnya menanggapi anggota sebelumnya
    if (previousReply.isNotEmpty) {
      if (_containsAny(previous, ['setuju', 'bener', 'betul'])) {
        return [
          'Nahh iya, aku juga sependapat.',
          'Oke berarti kita satu suara nih.',
          'Wkwkwk akhirnya ada yang sepemikiran.',
          'Sip, kalau gitu lanjut aja.',
        ][index % 4];
      }

      if (previous.contains('?')) {
        return [
          'Menurutku bisa sih, tergantung kesepakatan kita.',
          'Aku ikut keputusan kalian aja.',
          'Ada benarnya juga tuh.',
          'Boleh, kita bahas sekalian.',
        ][index % 4];
      }

      if (_containsAny(previous, ['wkwk', 'haha'])) {
        return [
          'HAHAHA fokus guys 😭',
          'WKWKWK malah jadi rame.',
          'Kalian ini ada-ada aja.',
          'Btw balik ke pembahasan awal yuk.',
        ][index % 4];
      }
    }

    if (_containsAny(text, ['rapat', 'kumpul', 'meeting'])) {
      return [
        'Aku bisa ikut, tinggal tentuin tempatnya aja.',
        'Jam segitu aman nggak buat semuanya?',
        'Jangan lupa kabarin kalau ada perubahan ya.',
        'Aku usahain datang tepat waktu.',
      ][index % 4];
    }

    if (_containsAny(text, ['wfc', 'ngerjain', 'bareng'])) {
      return [
        'Gas! Aku ikut kalau jadi.',
        'Lokasinya di mana nih?',
        'Aku bisa bawa laptop sekalian.',
        'Wahh boleh, udah lama nggak kumpul.',
      ][index % 4];
    }

    if (_containsAny(text, ['tugas', 'project', 'projek', 'progress'])) {
      return [
        'Progress bagianku udah hampir selesai.',
        'Nanti aku bantu cek juga ya.',
        'Bagian mana yang masih belum selesai?',
        'Jangan lupa kita samain formatnya.',
      ][index % 4];
    }

    if (_containsAny(text, ['desain', 'jaket', 'merchandise'])) {
      return [
        'Menurutku konsepnya perlu kita matengin dulu.',
        'Aku punya beberapa referensi nih.',
        'Warna dan desainnya harus konsisten ya.',
        'Boleh, nanti kita review bareng.',
      ][index % 4];
    }

    if (_containsAny(text, ['makan', 'laper', 'kuliner'])) {
      return [
        'WKWK malah bahas makan.',
        'Aku ikut kalau diajak.',
        'Cari tempat yang deket kampus aja.',
        'Gas, sekalian istirahat.',
      ][index % 4];
    }

    if (_containsAny(text, ['halo', 'hai', 'pagi', 'malam'])) {
      return [
        'Halooo semuanya!',
        'Woii ada apa nih?',
        'Hai rek! Ada info apa?',
        'Halo halo, baru buka grup.',
      ][index % 4];
    }

    if (_containsAny(text, ['makasih', 'terima kasih'])) {
      return 'Sama-sama! Siapp rek.';
    }

    if (text.contains('?')) {
      return [
        'Kalau aku sih setuju.',
        'Ada opsi lain nggak?',
        'Bisa kita pertimbangin dulu.',
        'Menurutku idenya menarik.',
      ][index % 4];
    }

    final replies = [
      'Wkwkwk bener juga.',
      'Okeee, noted rek!',
      'Ada yang punya tambahan?',
      'Nahh ini perlu kita bahas.',
      'Aku ikut pendapat yang lain aja.',
      'Wah menarik tuh.',
      'Gaskeun!',
      'Setuju sih sama idenya.',
    ];

    return replies[(text.length + index) % replies.length];
  }

  // ======================================================
  // AUTOMATIC REPLY - PERSONAL & GROUP TERPISAH
  // ======================================================

  Future<void> _automaticReply(String userMessage) async {
    await Future.delayed(const Duration(milliseconds: 900));

    if (!mounted) return;

    if (widget.isGroup) {
      // GROUP CHAT
      final shuffledMembers = List<String>.from(members)..shuffle();

      final replyCount = 2 + (userMessage.length % 3);

      String previousReply = '';

      for (int i = 0; i < replyCount; i++) {
        final sender = shuffledMembers[i % shuffledMembers.length];

        await Future.delayed(Duration(milliseconds: 900 + (i * 350)));

        if (!mounted) return;

        final reply = _makeGroupReply(userMessage, sender, i, previousReply);

        setState(() {
          messages.add(_Msg(reply, false, sender: sender));
        });

        await _saveHistory();

        previousReply = reply;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToEnd();
        });
      }
    } else {
      // PERSONAL CHAT
      await Future.delayed(const Duration(milliseconds: 500));

      if (!mounted) return;

      final reply = _makePersonalReply(userMessage);

      setState(() {
        messages.add(_Msg(reply, false));
      });

      await _saveHistory();
    }

    if (!mounted) return;

    setState(() {
      _isReplying = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToEnd();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(6, 6, 10, 10),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: AppColors.navy,
                    ),
                  ),

                  if (widget.isGroup)
                    const CircleAvatar(
                      radius: 24,
                      backgroundColor: Color(0xFFEAF3FC),
                      child: Icon(Icons.groups_rounded, color: AppColors.navy),
                    )
                  else
                    ProfilePhoto(size: 48, name: widget.name),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111111),
                          ),
                        ),
                        Text(
                          widget.isGroup
                              ? '${members.length} anggota grup'
                              : 'Personal Chat',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Panggilan suara',
                    onPressed: _isBlocked ? null : _showFakeCall,
                    icon: const Icon(Icons.call_rounded, color: AppColors.grey),
                  ),

                  PopupMenuButton<String>(
                    tooltip: 'Opsi chat',
                    icon: const Icon(
                      Icons.more_vert_rounded,
                      color: AppColors.grey,
                    ),
                    onSelected: (value) {
                      if (value == 'favorite') {
                        _toggleFavorite();
                      } else if (value == 'block') {
                        _toggleBlock();
                      } else if (value == 'unblock') {
                        _toggleBlock();
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        value: 'favorite',
                        child: Row(
                          children: [
                            Icon(
                              _isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: const Color(0xFFE57391),
                              size: 21,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _isFavorite
                                  ? 'Hapus dari Favorit'
                                  : 'Tambahkan ke Favorit',
                            ),
                          ],
                        ),
                      ),

                      if (!widget.isGroup)
                        PopupMenuItem<String>(
                          value: _isBlocked ? 'unblock' : 'block',
                          child: Row(
                            children: [
                              Icon(
                                _isBlocked
                                    ? Icons.lock_open_rounded
                                    : Icons.block_rounded,
                                color: _isBlocked ? AppColors.blue : Colors.red,
                                size: 21,
                              ),
                              const SizedBox(width: 12),
                              Text(_isBlocked ? 'Buka Blokir' : 'Blokir'),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _DoodlePainter()),
                  ),

                  ListView(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                    children: [
                      if (_isLoading)
                        const Padding(
                          padding: EdgeInsets.only(top: 180),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.blue,
                            ),
                          ),
                        )
                      else ...[
                        const Center(child: _TodayChip()),
                        const SizedBox(height: 14),

                        for (final m in messages)
                          _Bubble(message: m, mediaHeaders: _mediaHeaders),
                      ],
                      if (_isReplying)
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Sedang mengetik...',
                              style: TextStyle(
                                color: AppColors.grey,
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              decoration: const BoxDecoration(color: Color(0xFFF5F5F5)),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(
                      Icons.add_rounded,
                      color: AppColors.grey,
                      size: 30,
                    ),
                  ),

                  Expanded(
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.only(left: 18, right: 2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: controller,
                              readOnly: _isBlocked,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _send(),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                hintText: _isBlocked
                                    ? 'Kontak ini telah diblokir'
                                    : 'Ketik pesan...',
                              ),
                            ),
                          ),

                          IconButton(
                            onPressed: () {},
                            icon: const Icon(
                              Icons.mic_none_rounded,
                              color: AppColors.grey,
                              size: 26,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isBlocked ? null : _send,
                    icon: const Icon(
                      Icons.send_rounded,
                      color: AppColors.blue,
                      size: 26,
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

// MODEL PESAN
class _Msg {
  final String text;
  final bool mine;
  final String? sender;

  // STORY REPLY
  final String? storyImageAsset;
  final String? storyOwner;

  // SERVER MESSAGE
  final int? serverId;
  final String? mediaUrl;
  final int? storyId;

  const _Msg(
    this.text,
    this.mine, {
    this.sender,
    this.storyImageAsset,
    this.storyOwner,
    this.serverId,
    this.mediaUrl,
    this.storyId,
  });
}

// TODAY CHIP
class _TodayChip extends StatelessWidget {
  const _TodayChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFE8E8E8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text('Today', style: TextStyle(fontSize: 12)),
    );
  }
}

// CHAT BUBBLE
class _Bubble extends StatelessWidget {
  final _Msg message;
  final Map<String, String>? mediaHeaders;

  const _Bubble({required this.message, this.mediaHeaders});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: message.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 255),
        margin: const EdgeInsets.symmetric(vertical: 7),
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: message.mine ? AppColors.bubble : const Color(0xFFE4E4E4),
          borderRadius: BorderRadius.circular(17),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // NAMA PEMILIK STORY
            if (message.storyImageAsset != null) ...[
              Row(
                children: [
                  const Icon(
                    Icons.reply_rounded,
                    size: 16,
                    color: AppColors.navy,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    "Replied to ${message.storyOwner ?? widgetNameFallback(message.storyOwner)}'s story",
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 9),

              // FOTO STORY
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  message.storyImageAsset!,
                  width: 185,
                  height: 215,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) {
                    return Container(
                      width: 185,
                      height: 150,
                      color: const Color(0xFFDCEBFA),
                      child: const Icon(
                        Icons.image_not_supported_rounded,
                        color: AppColors.navy,
                        size: 35,
                      ),
                    );
                  },
                ),
              ),
            ],

            // SERVER IMAGE MESSAGE
            if (message.mediaUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  message.mediaUrl!,
                  width: 185,
                  height: 215,
                  fit: BoxFit.cover,
                  headers: mediaHeaders,
                  errorBuilder: (_, __, ___) {
                    return Container(
                      width: 185,
                      height: 150,
                      color: const Color(0xFFDCEBFA),
                      child: const Icon(
                        Icons.image_not_supported_rounded,
                        color: AppColors.navy,
                        size: 35,
                      ),
                    );
                  },
                ),
              ),
              if (message.text.isNotEmpty) const SizedBox(height: 8),
            ],

            // TEKS PESAN
            if (message.text.isNotEmpty) ...[
              if (message.storyImageAsset != null) const SizedBox(height: 8),

              Text(
                message.text,
                style: const TextStyle(
                  color: Color(0xFF293A40),
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String widgetNameFallback(String? name) =>
    name?.isNotEmpty == true ? name! : 'your friend';

// DOODLE BACKGROUND
class _DoodlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.lightBlue.withValues(alpha: .22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    const step = 74.0;
    final cols = (size.width / step).ceil() + 1;
    final rows = (size.height / step).ceil() + 1;

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final motif = (r * 5 + c * 3) % 7;
        final jitterX = ((r * 17 + c * 29) % 21) - 10;
        final jitterY = ((r * 13 + c * 19) % 19) - 9;

        final center = Offset(
          c * step + step / 2 + jitterX,
          r * step + step / 2 + jitterY,
        );

        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate((((r + c) % 5) - 2) * .09);

        switch (motif) {
          case 0:
            _heart(canvas, paint, 12);
            break;
          case 1:
            _star(canvas, paint, 11);
            break;
          case 2:
            _bubble(canvas, paint);
            break;
          case 3:
            canvas.drawCircle(Offset.zero, 10, paint);
            canvas.drawCircle(const Offset(7, 7), 2.5, paint);
            break;
          case 4:
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset.zero, width: 24, height: 20),
                const Radius.circular(5),
              ),
              paint,
            );
            canvas.drawLine(const Offset(-7, 6), const Offset(7, -6), paint);
            break;
          case 5:
            _camera(canvas, paint);
            break;
          default:
            canvas.drawCircle(const Offset(-7, 0), 3, paint);
            canvas.drawLine(const Offset(-7, 0), const Offset(4, 0), paint);
            canvas.drawLine(const Offset(4, 0), const Offset(1, -5), paint);
        }

        canvas.restore();
      }
    }
  }

  void _heart(Canvas canvas, Paint paint, double s) {
    final path = Path()
      ..moveTo(0, s * .55)
      ..cubicTo(-s * 1.3, -s * .25, -s * .42, -s * .95, 0, -s * .38)
      ..cubicTo(s * .42, -s * .95, s * 1.3, -s * .25, 0, s * .55);

    canvas.drawPath(path, paint);
  }

  void _star(Canvas canvas, Paint paint, double s) {
    final path = Path();

    for (var i = 0; i < 8; i++) {
      final radius = i.isEven ? s : s * .42;
      final angle = -1.5708 + i * .7854;

      final point = Offset(
        radius * .86 * math.cos(angle),
        radius * .86 * math.sin(angle),
      );

      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }

    path.close();
    canvas.drawPath(path, paint);
  }

  void _bubble(Canvas canvas, Paint paint) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 26, height: 18),
        const Radius.circular(7),
      ),
      paint,
    );

    final tail = Path()
      ..moveTo(-5, 8)
      ..lineTo(-9, 13)
      ..lineTo(2, 8);

    canvas.drawPath(tail, paint);
    canvas.drawCircle(const Offset(-6, 0), 1.1, paint);
    canvas.drawCircle(const Offset(0, 0), 1.1, paint);
    canvas.drawCircle(const Offset(6, 0), 1.1, paint);
  }

  void _camera(Canvas canvas, Paint paint) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 26, height: 17),
        const Radius.circular(4),
      ),
      paint,
    );

    canvas.drawCircle(Offset.zero, 5, paint);
    canvas.drawLine(const Offset(-7, -8), const Offset(-3, -8), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
