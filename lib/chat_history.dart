part of 'main.dart';

class ChatHistoryStore {
  static const String _prefix = 'nesadate_chat_history_';
  static const int _seedVersion = 4;

  static const Set<String> _seededRooms = {
    'personal_naila',
    'personal_dimas',
    'personal_raisa',
    'personal_aurel',
    'personal_elvano',
    'personal_rafka',
    'personal_naura',
    'personal_alvaro',
    'personal_diva',
    'personal_arsen',
    'personal_bunga',
    'personal_keanu',
    'personal_nala',
    'personal_nathan',
    'personal_nela',
    'personal_rei',
    'personal_mila',
    'personal_laura',
  };
  // Notifikasi perubahan riwayat chat.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  // Notifikasi perubahan favorit dan blokir.
  static final ValueNotifier<int> actionsRevision = ValueNotifier<int>(0);
  static final Map<String, List<Map<String, dynamic>>> _cache = {};
  static final Set<String> _loadedRooms = {};

  static final Map<String, Future<List<Map<String, dynamic>>>> _pendingLoads =
      {};

  // ======================================================
  // ROOM ID
  // ======================================================

  static String roomId(String name, bool isGroup) {
    final normalizedName = name
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');

    return '${isGroup ? 'group' : 'personal'}_$normalizedName';
  }

  // ======================================================
  // INITIAL HISTORY PER PERSON
  // ======================================================

  static List<Map<String, dynamic>> initialHistory(
    String name,
    String? preview,
  ) {
    final histories = <String, List<Map<String, dynamic>>>{
      // NAILA - KAMPUS
      'naila': [
        {'text': 'Haii! Salam kenal yaa 👋', 'mine': false},
        {'text': 'Haii Naila! Salam kenal juga hehe', 'mine': true},
        {'text': 'Kamu mahasiswa Unesa juga?', 'mine': false},
        {'text': 'Iyaa, kamu juga?', 'mine': true},
        {'text': 'Iyaa dongg wkwk', 'mine': false},
        {'text': 'Kampus mana nih?', 'mine': true},
        {'text': 'Ketintang! Kalo kamu?', 'mine': false},
        {'text': 'Aku juga Ketintang, beda fakultas kayaknya', 'mine': true},
        {'text': 'Wahh bisa jadi kita tetanggaan nihh 😭', 'mine': false},
        {'text': 'Wkwkwk bisa jadii', 'mine': true},
        {'text': 'Jurusan apaa?', 'mine': false},
      ],

      // DIMAS - GAME
      'dimas': [
        {'text': 'Haii Dimas!', 'mine': true},
        {'text': 'Haloo! Lagi ngapain?', 'mine': false},
        {'text': 'Lagi gabut nih wkwk', 'mine': true},
        {'text': 'Sama dongg 😭', 'mine': false},
        {'text': 'Kamu dari jurusan apaa?', 'mine': true},
        {'text': 'Coba tebakk!', 'mine': false},
        {'text': 'Hmmm Sistem Informasi?', 'mine': true},
        {'text': 'Wkwkwkw bener lagii', 'mine': false},
        {'text': 'Kamu kaya ga asing soalnyaa wkwk', 'mine': true},
        {'text': 'Ayoo main', 'mine': false},
      ],

      // RAISA - KULIAH
      'raisa': [
        {'text': 'Haii Raisa!', 'mine': true},
        {'text': 'Halooo hehe', 'mine': false},
        {'text': 'Lagi sibuk apa?', 'mine': true},
        {'text': 'Nggak terlalu sibuk kokk', 'mine': false},
        {'text': 'Ohh kirain lagi banyak tugas', 'mine': true},
        {'text': 'Ada sih sedikit wkwk', 'mine': false},
        {'text': 'Semangat yaa!', 'mine': true},
        {'text': 'Hehe', 'mine': false},
      ],

      // AUREL - VOLI
      'aurel': [
        {'text': 'Kamu biasanya olahraga nggak?', 'mine': true},
        {'text': 'Lumayan sering kalau lagi nggak sibuk', 'mine': false},
        {'text': 'Olahraga apa yang paling kamu suka?', 'mine': true},
        {'text': 'Paling suka voli sih!', 'mine': false},
        {'text': 'Mainnya sama teman kampus?', 'mine': true},
        {'text': 'Iyaa, biasanya kalau sore', 'mine': false},
        {'text': 'Seru banget pasti', 'mine': true},
        {'text': 'Harus cobain sekali-sekali hehe', 'mine': false},
        {'text': 'Boleh tuh, nanti ajarin aku yaa', 'mine': true},
        {'text': 'Suka main voli juga?', 'mine': false},
      ],

      // ELVANO - KESEHARIAN
      'elvano': [
        {'text': 'Hai Elvano, udah selesai kelas?', 'mine': true},
        {'text': 'Baru aja selesai nih', 'mine': false},
        {'text': 'Hari ini jadwalnya padat nggak?', 'mine': true},
        {'text': 'Lumayan, dari pagi ada kelas', 'mine': false},
        {'text': 'Wahh pasti capek banget', 'mine': true},
        {'text': 'Wkwk lumayan sih', 'mine': false},
        {'text': 'Biasanya habis kelas langsung pulang?', 'mine': true},
        {'text': 'Kadang nongkrong dulu sama teman', 'mine': false},
        {'text': 'Lagi sibuk apa?', 'mine': false},
      ],

      // RAFKA - KOPI
      'rafka': [
        {'text': 'Kamu suka nongkrong di mana?', 'mine': false},
        {'text': 'Biasanya cari coffee shop dekat kampus', 'mine': true},
        {'text': 'Ada rekomendasi tempat yang enak?', 'mine': false},
        {'text': 'Banyak sih, tergantung suasananya', 'mine': true},
        {'text': 'Aku suka tempat yang nggak terlalu rame', 'mine': false},
        {'text': 'Berarti cocok cari tempat cozy yaa', 'mine': true},
        {'text': 'Iyaa, sambil ngerjain tugas juga enak', 'mine': false},
        {'text': 'Kapan-kapan coba tempat baru yuk', 'mine': true},
        {'text': 'Gas ngopi?', 'mine': false},
      ],

      // NAURA - DOMISILI
      'naura': [
        {'text': 'Haii, kamu dari Unesa juga?', 'mine': true},
        {'text': 'Iyaa dongg hehe', 'mine': false},
        {'text': 'Sekarang tinggal dekat kampus?', 'mine': true},
        {'text': 'Iyaa, biar nggak jauh kalau ada kelas', 'mine': false},
        {'text': 'Enak banget berarti', 'mine': true},
        {'text': 'Kamu sendiri tinggal di mana?', 'mine': false},
        {'text': 'Aku sekarang ngekos dekat Ketintang', 'mine': true},
        {'text': 'Ohh sama dongg', 'mine': false},
        {'text': 'Asli mana kamuuu', 'mine': false},
      ],

      // ALVARO - FAKULTAS
      'alvaro': [
        {'text': 'Kamu sudah lama kuliah di Unesa?', 'mine': false},
        {'text': 'Lumayan, sekarang lagi sibuk kuliah', 'mine': true},
        {'text': 'Ambil program studi apa?', 'mine': false},
        {'text': 'Sistem Informasi nih', 'mine': true},
        {'text': 'Ohh menarik tuh!', 'mine': false},
        {'text': 'Kamu sendiri dari fakultas mana?', 'mine': true},
        {'text': 'Aku sering lihat anak Teknik di kampus', 'mine': false},
        {'text': 'Wkwk mungkin sering papasan', 'mine': true},
        {'text': 'Kamu anak fakultas apa?', 'mine': false},
      ],

      // DIVA - PERKENALAN
      'diva': [
        {'text': 'Halooo!', 'mine': true},
        {'text': 'Haiii, apa kabar?', 'mine': false},
        {'text': 'Baikk, kamu gimana?', 'mine': true},
        {'text': 'Aku juga baik hehe', 'mine': false},
        {'text': 'Lagi ada kegiatan apa hari ini?', 'mine': true},
        {'text': 'Nggak ada, lagi santai aja', 'mine': false},
        {'text': 'Asikk, bisa istirahat berarti', 'mine': true},
        {'text': 'Salken yaaa', 'mine': false},
      ],

      // ARSEN - MUSIK
      'arsen': [
        {'text': 'Haii! Kamu suka dengerin musik?', 'mine': true},
        {'text': 'Suka banget!', 'mine': false},
        {'text': 'Biasanya genre apa?', 'mine': true},
        {'text': 'Pop, indie, sama alternative', 'mine': false},
        {'text': 'Wahh selera musik kita mungkin mirip', 'mine': true},
        {'text': 'Ada rekomendasi lagu nggak?', 'mine': false},
        {'text': 'Banyak wkwk, nanti aku kirimin', 'mine': true},
        {'text': 'Hai, salam kenal!', 'mine': false},
      ],

      // BUNGA - AKTIVITAS
      'bunga': [
        {'text': 'Hari ini ada kelas pagi?', 'mine': true},
        {'text': 'Adaaa, tapi cuma satu', 'mine': false},
        {'text': 'Berarti sekarang udah selesai?', 'mine': true},
        {'text': 'Iyaa, sekarang lagi istirahat', 'mine': false},
        {'text': 'Biasanya kalau selesai kelas ngapain?', 'mine': true},
        {'text': 'Kadang jalan-jalan cari makan hehe', 'mine': false},
        {'text': 'Wahh suka kulineran juga?', 'mine': true},
        {'text': 'Bangettt wkwk', 'mine': false},
        {'text': 'Haii!', 'mine': false},
      ],

      // KEANU - CERITA RANDOM
      'keanu': [
        {'text': 'Kamu tipe orang yang suka ngobrol lama?', 'mine': true},
        {'text': 'Kalau topiknya seru, bisa banget', 'mine': false},
        {'text': 'Wahh berarti harus cari topik menarik nih', 'mine': true},
        {'text': 'Wkwkwk betull', 'mine': false},
        {'text': 'Kamu biasanya suka bahas apa?', 'mine': true},
        {'text': 'Film, musik, sama hal random', 'mine': false},
        {'text': 'Aku juga suka bahas hal random 😭', 'mine': true},
        {'text': 'Kayaknya bakal banyak cerita nih', 'mine': false},
        {'text': 'Seru juga ngobrol sama kamu', 'mine': false},
      ],

      // NALA - HUMOR
      'nala': [
        {'text': 'Kamu kalau kuliah suka duduk depan?', 'mine': false},
        {'text': 'Tergantung dosennya wkwk', 'mine': true},
        {'text': 'HAHAHA kenapa tergantung dosen?', 'mine': false},
        {'text': 'Kalau dosennya galak baru maju', 'mine': true},
        {'text': 'WKWKWK strategi bertahan hidup ya', 'mine': false},
        {'text': 'Harus pintar cari posisi aman 😭', 'mine': true},
        {'text': 'Kalau telat biasanya langsung belakang', 'mine': false},
        {'text': 'Wkwkwk sama banget!', 'mine': true},
        {'text': 'Wkwkwk', 'mine': false},
      ],

      // NATHAN - AKTIVITAS
      'nathan': [
        {'text': 'Kamu lagi di kos atau di kampus?', 'mine': true},
        {'text': 'Lagi di kos nih', 'mine': false},
        {'text': 'Nggak ada kelas hari ini?', 'mine': true},
        {'text': 'Udah selesai dari tadi', 'mine': false},
        {'text': 'Enak dong bisa santai', 'mine': true},
        {'text': 'Iyaa, paling nanti keluar cari makan', 'mine': false},
        {'text': 'Wahh mau makan apa?', 'mine': true},
        {'text': 'Belum kepikiran wkwk', 'mine': false},
        {'text': 'Lagi ngapain?', 'mine': false},
      ],

      // NELA - TEBAK-TEBAKAN
      'nela': [
        {'text': 'Aku mau kasih kamu tebak-tebakan', 'mine': false},
        {'text': 'Wahh apaan tuh?', 'mine': true},
        {'text': 'Coba tebak aku anak fakultas apa', 'mine': false},
        {'text': 'Hmm Teknik?', 'mine': true},
        {'text': 'Salahhh 😭', 'mine': false},
        {'text': 'Kasih clue dongg', 'mine': true},
        {'text': 'Gedungnya sering rame', 'mine': false},
        {'text': 'Lahh hampir semua gedung rame WKWK', 'mine': true},
        {'text': 'Masia iyaa?', 'mine': false},
      ],

      // REI - PENGALAMAN KAMPUS
      'rei': [
        {'text': 'Haii, kamu mahasiswa baru?', 'mine': true},
        {'text': 'Hai! Iyaa, masih adaptasi nih', 'mine': false},
        {'text': 'Wahh gimana sejauh ini?', 'mine': true},
        {'text': 'Lumayan seru, tapi masih suka nyasar', 'mine': false},
        {'text': 'HAHAHA kampusnya luas banget emang', 'mine': true},
        {'text': 'Bener, masih hafalin gedung', 'mine': false},
        {'text': 'Nanti juga terbiasa kok', 'mine': true},
        {'text': 'Hai, salam kenal!', 'mine': false},
      ],

      // MILA - MUSIK
      'mila': [
        {'text': 'Kamu suka dengerin lagu apa?', 'mine': false},
        {'text': 'Pop sama R&B biasanya', 'mine': true},
        {'text': 'Punya penyanyi favorit?', 'mine': false},
        {'text': 'Ada dongg, coba tebak', 'mine': true},
        {'text': 'Hmm Taylor Swift?', 'mine': false},
        {'text': 'Bukan wkwkwk', 'mine': true},
        {'text': 'Aduhh susah nih', 'mine': false},
        {'text': 'Aku kasih satu kesempatan lagi', 'mine': true},
        {'text': 'Coba tebaak', 'mine': false},
      ],

      // LAURA - SURABAYA
      'laura': [
        {'text': 'Kamu suka jalan-jalan di Surabaya?', 'mine': true},
        {'text': 'Sukaa, apalagi kalau sore', 'mine': false},
        {'text': 'Biasanya pergi ke mana?', 'mine': true},
        {'text': 'Kadang ke Tunjungan atau cari makan', 'mine': false},
        {'text': 'Wahh Tunjungan emang seru', 'mine': true},
        {'text': 'Apalagi kalau malam banyak lampu', 'mine': false},
        {'text': 'Iyaa, suasananya bagus banget', 'mine': true},
        {'text': 'Kamu udah lama tinggal di Surabaya?', 'mine': true},
        {'text': 'Aku asli Surabayaaa', 'mine': false},
      ],
    };

    final key = name.toLowerCase().trim();
    final selectedHistory = histories[key];

    final history =
        selectedHistory ??
        [
          {'text': 'Haii $name!', 'mine': true},
          {'text': 'Halooo! Salam kenal yaa', 'mine': false},
          {'text': 'Kamu kuliah di Unesa juga?', 'mine': false},
          {'text': 'Iyaa, kamu sendiri?', 'mine': true},
          {'text': preview ?? 'Hehe', 'mine': false},
        ];

    return history.map((message) {
      return <String, dynamic>{
        'text': message['text']?.toString() ?? '',
        'mine': message['mine'] == true,
        'sender': null,
      };
    }).toList();
  }

  // ======================================================
  // LOAD HISTORY
  // ======================================================

  static Future<List<Map<String, dynamic>>> load(
    String id, {
    List<Map<String, dynamic>>? initialMessages,
    String? initialMessage,
  }) {
    if (_loadedRooms.contains(id)) {
      return Future.value(_copyMessages(_cache[id] ?? []));
    }

    final pending = _pendingLoads[id];

    if (pending != null) {
      return pending.then(_copyMessages);
    }

    final task = _loadFromStorage(
      id,
      initialMessages: initialMessages,
      initialMessage: initialMessage,
    );

    _pendingLoads[id] = task;

    return task.whenComplete(() {
      _pendingLoads.remove(id);
    });
  }

  static Future<List<Map<String, dynamic>>> _loadFromStorage(
    String id, {
    List<Map<String, dynamic>>? initialMessages,
    String? initialMessage,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('$_prefix$id');

    final versionKey = '${_prefix}${id}_seed_version';
    final savedVersion = prefs.getInt(versionKey) ?? 0;

    final shouldRefresh =
        _seededRooms.contains(id) &&
        initialMessages != null &&
        savedVersion < _seedVersion;

    List<Map<String, dynamic>> messages = [];

    if (saved != null && saved.isNotEmpty) {
      try {
        final decoded = jsonDecode(saved) as List;

        messages = decoded
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      } catch (_) {
        messages = [];
      }
    }

    // Perbarui percakapan awal satu kali.
    if (shouldRefresh) {
      messages = _copyMessages(initialMessages);

      await prefs.setString('$_prefix$id', jsonEncode(messages));

      await prefs.setInt(versionKey, _seedVersion);
    } else if (messages.isEmpty) {
      if (initialMessages != null && initialMessages.isNotEmpty) {
        messages = _copyMessages(initialMessages);
      } else if (initialMessage != null && initialMessage.trim().isNotEmpty) {
        messages = [
          {'text': initialMessage, 'mine': false, 'sender': null},
        ];
      }

      if (messages.isNotEmpty) {
        await prefs.setString('$_prefix$id', jsonEncode(messages));

        if (_seededRooms.contains(id)) {
          await prefs.setInt(versionKey, _seedVersion);
        }
      }
    }

    _cache[id] = _copyMessages(messages);
    _loadedRooms.add(id);

    revision.value++;

    return _copyMessages(messages);
  }

  // ======================================================
  // SAVE HISTORY
  // ======================================================

  static Future<void> save(
    String id,
    List<Map<String, dynamic>> messages,
  ) async {
    final copiedMessages = _copyMessages(messages);

    _cache[id] = copiedMessages;
    _loadedRooms.add(id);

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('$_prefix$id', jsonEncode(copiedMessages));

    if (_seededRooms.contains(id)) {
      await prefs.setInt('${_prefix}${id}_seed_version', _seedVersion);
    }

    revision.value++;
  }

  // ======================================================
  // LAST MESSAGE
  // ======================================================

  static Map<String, dynamic>? lastMessage(String id) {
    if (!_loadedRooms.contains(id)) return null;

    final messages = _cache[id];

    if (messages == null || messages.isEmpty) {
      return null;
    }

    return Map<String, dynamic>.from(messages.last);
  }

  // ======================================================
  // COPY HELPER
  // ======================================================

  static List<Map<String, dynamic>> _copyMessages(
    List<Map<String, dynamic>> messages,
  ) {
    return messages
        .map((message) => Map<String, dynamic>.from(message))
        .toList();
  }
}
