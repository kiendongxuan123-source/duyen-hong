import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

void main() {
  runApp(const DuyenHongApp());
}

class AppColors {
  static const primary = Color(0xFFE91E63);
  static const primaryLight = Color(0xFFFF6F91);
  static const blush = Color(0xFFFF99B4);
  static const bg = Color(0xFFFFF5F7);
  static const surface = Color(0xFFFFFFFF);
  static const textDark = Color(0xFF2D1620);
  static const textMuted = Color(0xFF7D5A68);
  static const gold = Color(0xFFF4A261);
  static const pass = Color(0xFF8E737D);

  static const romanticGradient = LinearGradient(
    colors: [Color(0xFFE91E63), Color(0xFFFF6F91), Color(0xFFFF99B4)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class AppConfig {
  static const String supabaseUrl =
      String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

  static bool get isDemoMode => supabaseUrl.isEmpty || supabaseAnonKey.isEmpty;

  static String get cleanUrl =>
      supabaseUrl.endsWith('/') ? supabaseUrl.substring(0, supabaseUrl.length - 1) : supabaseUrl;
}

class UserProfile {
  final String id;
  final String name;
  final int age;
  final String bio;
  final List<String> photoUrls;
  final List<Uint8List> localPhotos;
  final Color accentStart;
  final Color accentEnd;
  final bool autoLike;

  UserProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.bio,
    this.photoUrls = const [],
    this.localPhotos = const [],
    this.accentStart = const Color(0xFFFF6F91),
    this.accentEnd = const Color(0xFFFFB3C6),
    this.autoLike = false,
  });

  int get photoCount =>
      localPhotos.isNotEmpty ? localPhotos.length : photoUrls.length;

  UserProfile copyWith({
    List<String>? photoUrls,
    List<Uint8List>? localPhotos,
  }) {
    return UserProfile(
      id: id,
      name: name,
      age: age,
      bio: bio,
      photoUrls: photoUrls ?? this.photoUrls,
      localPhotos: localPhotos ?? this.localPhotos,
      accentStart: accentStart,
      accentEnd: accentEnd,
      autoLike: autoLike,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photo_urls'];
    final photos = rawPhotos is List
        ? rawPhotos.map((e) => e.toString()).toList()
        : <String>[];
    return UserProfile(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Ẩn danh',
      age: (json['age'] as num?)?.toInt() ?? 18,
      bio: json['bio']?.toString() ?? '',
      photoUrls: photos,
    );
  }
}

class MatchItem {
  final String matchId;
  final UserProfile partner;
  final String lastMessage;

  MatchItem({
    required this.matchId,
    required this.partner,
    this.lastMessage = 'Hai bạn đã tương hợp! Gửi lời chào nhé.',
  });
}

class ChatMessage {
  final String id;
  final String senderId;
  final String content;
  final DateTime createdAt;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.content,
    required this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id']?.toString() ?? '',
      senderId: json['sender_id']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

class BackendService {
  String? token;
  String? userId;
  UserProfile? currentUser;

  final List<UserProfile> _demoProfiles = _buildInitialDemoProfiles();
  final Set<String> _demoSwiped = {};
  final List<MatchItem> _demoMatches = [];
  final Map<String, List<ChatMessage>> _demoMessages = {};

  static List<UserProfile> _buildInitialDemoProfiles() => [
        UserProfile(
          id: 'demo-1',
          name: 'Minh Anh',
          age: 22,
          bio: 'Thích cà phê sữa đá, nghe nhạc indie và chụp ảnh hoàng hôn cuối tuần.',
          accentStart: const Color(0xFFFF5C8A),
          accentEnd: const Color(0xFFFFA6C1),
          autoLike: true,
        ),
        UserProfile(
          id: 'demo-2',
          name: 'Khánh Linh',
          age: 21,
          bio: 'Mê mèo, thích đọc sách trinh thám và đi dạo hồ khi trời mát.',
          accentStart: const Color(0xFFE05780),
          accentEnd: const Color(0xFFFBB1BD),
          autoLike: false,
        ),
        UserProfile(
          id: 'demo-3',
          name: 'Gia Huy',
          age: 23,
          bio: 'Code ban ngày, chơi cờ và chạy bộ buổi tối. Tìm bạn hợp gu trò chuyện.',
          accentStart: const Color(0xFFC94B7C),
          accentEnd: const Color(0xFFF7A8B8),
          autoLike: true,
        ),
        UserProfile(
          id: 'demo-4',
          name: 'Thu Trang',
          age: 20,
          bio: 'Học truyền thông, thích làm bánh ngọt và du lịch bụi cùng hội bạn.',
          accentStart: const Color(0xFFFF758F),
          accentEnd: const Color(0xFFFFCCD5),
          autoLike: false,
        ),
      ];

  Map<String, String> _jsonHeaders({String? overrideToken}) => {
        'Content-Type': 'application/json',
        'apikey': AppConfig.supabaseAnonKey,
        if ((overrideToken ?? token) != null)
          'Authorization': 'Bearer ${overrideToken ?? token}',
      };

  String _extractError(http.Response res) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        return decoded['msg']?.toString() ??
            decoded['error_description']?.toString() ??
            decoded['message']?.toString() ??
            decoded['error']?.toString() ??
            'Lỗi máy chủ (${res.statusCode})';
      }
    } catch (_) {}
    return 'Lỗi máy chủ (${res.statusCode})';
  }

  Future<String?> _uploadPhoto(Uint8List bytes, String uid, String accessToken) async {
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_${bytes.length}.jpg';
    final path = '$uid/$fileName';
    final uri = Uri.parse('${AppConfig.cleanUrl}/storage/v1/object/avatars/$path');
    final res = await http.post(
      uri,
      headers: {
        'apikey': AppConfig.supabaseAnonKey,
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'image/jpeg',
        'x-upsert': 'true',
      },
      body: bytes,
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return '${AppConfig.cleanUrl}/storage/v1/object/public/avatars/$path';
    }
    return null;
  }

  Future<String?> signUp({
    required String email,
    required String password,
    required String name,
    required int age,
    required String bio,
    required List<Uint8List> photos,
  }) async {
    if (photos.isEmpty) {
      return 'Bạn cần chọn tối thiểu 1 tấm hình làm thẻ hiển thị.';
    }

    if (AppConfig.isDemoMode) {
      userId = 'me-demo';
      currentUser = UserProfile(
        id: userId!,
        name: name,
        age: age,
        bio: bio,
        localPhotos: List<Uint8List>.from(photos),
      );
      _demoSwiped.clear();
      _demoMatches.clear();
      _demoMessages.clear();
      return null;
    }

    try {
      final res = await http.post(
        Uri.parse('${AppConfig.cleanUrl}/auth/v1/signup'),
        headers: _jsonHeaders(),
        body: jsonEncode({'email': email, 'password': password}),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return _extractError(res);
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final accessToken = data['access_token']?.toString();
      final userObj = data['user'] as Map<String, dynamic>?;
      final uid = userObj?['id']?.toString();

      if (accessToken == null || uid == null) {
        return 'Hãy tắt mục "Confirm email" trong Supabase Auth (hoặc xác nhận email) rồi đăng nhập lại.';
      }

      final uploadedUrls = <String>[];
      for (final bytes in photos) {
        final url = await _uploadPhoto(bytes, uid, accessToken);
        if (url != null) uploadedUrls.add(url);
      }
      if (uploadedUrls.isEmpty) {
        return 'Không tải được ảnh lên Storage. Kiểm tra bucket "avatars" đã tạo chưa.';
      }

      final profileRes = await http.post(
        Uri.parse('${AppConfig.cleanUrl}/rest/v1/profiles'),
        headers: {
          ..._jsonHeaders(overrideToken: accessToken),
          'Prefer': 'resolution=merge-duplicates,return=representation',
        },
        body: jsonEncode({
          'id': uid,
          'name': name,
          'age': age,
          'bio': bio,
          'photo_urls': uploadedUrls,
        }),
      );
      if (profileRes.statusCode < 200 || profileRes.statusCode >= 300) {
        return _extractError(profileRes);
      }

      token = accessToken;
      userId = uid;
      currentUser = UserProfile(
        id: uid,
        name: name,
        age: age,
        bio: bio,
        photoUrls: uploadedUrls,
      );
      return null;
    } catch (e) {
      return 'Lỗi kết nối: $e';
    }
  }

  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    if (AppConfig.isDemoMode) {
      if (currentUser == null) {
        return 'Ở chế độ Demo, hãy chuyển sang tab "Đăng ký" và thêm ít nhất 1 ảnh trước nhé.';
      }
      return null;
    }

    try {
      final res = await http.post(
        Uri.parse('${AppConfig.cleanUrl}/auth/v1/token?grant_type=password'),
        headers: _jsonHeaders(),
        body: jsonEncode({'email': email, 'password': password}),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return _extractError(res);
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final accessToken = data['access_token']?.toString();
      final userObj = data['user'] as Map<String, dynamic>?;
      final uid = userObj?['id']?.toString();
      if (accessToken == null || uid == null) {
        return 'Không nhận được phiên đăng nhập.';
      }

      token = accessToken;
      userId = uid;

      final profileRes = await http.get(
        Uri.parse('${AppConfig.cleanUrl}/rest/v1/profiles?id=eq.$uid&select=*'),
        headers: _jsonHeaders(),
      );
      if (profileRes.statusCode >= 200 && profileRes.statusCode < 300) {
        final list = jsonDecode(profileRes.body);
        if (list is List && list.isNotEmpty) {
          currentUser = UserProfile.fromJson(list.first as Map<String, dynamic>);
        }
      }
      currentUser ??= UserProfile(id: uid, name: email.split('@').first, age: 18, bio: '');
      return null;
    } catch (e) {
      return 'Lỗi kết nối: $e';
    }
  }

  Future<String?> addMyPhoto(Uint8List bytes) async {
    if (currentUser == null) return 'Chưa đăng nhập.';
    if (AppConfig.isDemoMode) {
      currentUser = currentUser!.copyWith(
        localPhotos: [...currentUser!.localPhotos, bytes],
      );
      return null;
    }
    try {
      final url = await _uploadPhoto(bytes, userId!, token!);
      if (url == null) return 'Tải ảnh thất bại.';
      final updated = [...currentUser!.photoUrls, url];
      final res = await http.patch(
        Uri.parse('${AppConfig.cleanUrl}/rest/v1/profiles?id=eq.$userId'),
        headers: _jsonHeaders(),
        body: jsonEncode({'photo_urls': updated}),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return _extractError(res);
      }
      currentUser = currentUser!.copyWith(photoUrls: updated);
      return null;
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<List<UserProfile>> fetchCandidates() async {
    if (AppConfig.isDemoMode) {
      return _demoProfiles.where((p) => !_demoSwiped.contains(p.id)).toList();
    }
    if (userId == null) return [];

    final swipedIds = <String>{};
    final swipeRes = await http.get(
      Uri.parse(
        '${AppConfig.cleanUrl}/rest/v1/swipes?swiper_id=eq.$userId&select=target_id',
      ),
      headers: _jsonHeaders(),
    );
    if (swipeRes.statusCode >= 200 && swipeRes.statusCode < 300) {
      final list = jsonDecode(swipeRes.body);
      if (list is List) {
        for (final row in list) {
          final id = (row as Map<String, dynamic>)['target_id']?.toString();
          if (id != null) swipedIds.add(id);
        }
      }
    }

    final profRes = await http.get(
      Uri.parse(
        '${AppConfig.cleanUrl}/rest/v1/profiles?id=neq.$userId&select=*&limit=50',
      ),
      headers: _jsonHeaders(),
    );
    if (profRes.statusCode >= 200 && profRes.statusCode < 300) {
      final list = jsonDecode(profRes.body);
      if (list is List) {
        return list
            .map((e) => UserProfile.fromJson(e as Map<String, dynamic>))
            .where((u) => !swipedIds.contains(u.id))
            .toList();
      }
    }
    return [];
  }

  void resetDemoDeck() {
    _demoSwiped.clear();
  }

  Future<bool> swipe({
    required UserProfile target,
    required bool isLike,
  }) async {
    if (AppConfig.isDemoMode) {
      _demoSwiped.add(target.id);
      if (isLike && target.autoLike) {
        final matchId = 'match-${target.id}';
        final already = _demoMatches.any((m) => m.matchId == matchId);
        if (!already) {
          _demoMatches.insert(
            0,
            MatchItem(matchId: matchId, partner: target),
          );
          _demoMessages[matchId] = [
            ChatMessage(
              id: 'welcome-$matchId',
              senderId: target.id,
              content: 'Chào bạn! Rất vui được kết nối 💕',
              createdAt: DateTime.now(),
            ),
          ];
        }
        return true;
      }
      return false;
    }

    final res = await http.post(
      Uri.parse('${AppConfig.cleanUrl}/rest/v1/swipes'),
      headers: {
        ..._jsonHeaders(),
        'Prefer': 'resolution=merge-duplicates',
      },
      body: jsonEncode({
        'swiper_id': userId,
        'target_id': target.id,
        'is_like': isLike,
      }),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) return false;
    if (!isLike) return false;

    final checkRes = await http.get(
      Uri.parse(
        '${AppConfig.cleanUrl}/rest/v1/swipes?swiper_id=eq.${target.id}&target_id=eq.$userId&is_like=eq.true&select=id',
      ),
      headers: _jsonHeaders(),
    );
    if (checkRes.statusCode >= 200 && checkRes.statusCode < 300) {
      final list = jsonDecode(checkRes.body);
      return list is List && list.isNotEmpty;
    }
    return false;
  }

  Future<List<MatchItem>> fetchMatches() async {
    if (AppConfig.isDemoMode) {
      return List<MatchItem>.from(_demoMatches);
    }
    if (userId == null) return [];

    final res = await http.get(
      Uri.parse(
        '${AppConfig.cleanUrl}/rest/v1/matches?or=(user1_id.eq.$userId,user2_id.eq.$userId)&order=created_at.desc&select=*',
      ),
      headers: _jsonHeaders(),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) return [];
    final rows = jsonDecode(res.body);
    if (rows is! List || rows.isEmpty) return [];

    final partnerIds = <String>{};
    for (final row in rows) {
      final map = row as Map<String, dynamic>;
      final u1 = map['user1_id']?.toString() ?? '';
      final u2 = map['user2_id']?.toString() ?? '';
      final partner = u1 == userId ? u2 : u1;
      if (partner.isNotEmpty) partnerIds.add(partner);
    }
    if (partnerIds.isEmpty) return [];

    final profRes = await http.get(
      Uri.parse(
        '${AppConfig.cleanUrl}/rest/v1/profiles?id=in.(${partnerIds.join(',')})&select=*',
      ),
      headers: _jsonHeaders(),
    );
    final profileMap = <String, UserProfile>{};
    if (profRes.statusCode >= 200 && profRes.statusCode < 300) {
      final list = jsonDecode(profRes.body);
      if (list is List) {
        for (final p in list) {
          final user = UserProfile.fromJson(p as Map<String, dynamic>);
          profileMap[user.id] = user;
        }
      }
    }

    final result = <MatchItem>[];
    for (final row in rows) {
      final map = row as Map<String, dynamic>;
      final u1 = map['user1_id']?.toString() ?? '';
      final u2 = map['user2_id']?.toString() ?? '';
      final partnerId = u1 == userId ? u2 : u1;
      final partner = profileMap[partnerId];
      if (partner != null) {
        result.add(MatchItem(
          matchId: map['id']?.toString() ?? '',
          partner: partner,
        ));
      }
    }
    return result;
  }

  Future<List<ChatMessage>> fetchMessages(String matchId) async {
    if (AppConfig.isDemoMode) {
      return List<ChatMessage>.from(_demoMessages[matchId] ?? []);
    }
    final res = await http.get(
      Uri.parse(
        '${AppConfig.cleanUrl}/rest/v1/messages?match_id=eq.$matchId&order=created_at.asc&select=*',
      ),
      headers: _jsonHeaders(),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final list = jsonDecode(res.body);
      if (list is List) {
        return list
            .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    }
    return [];
  }

  Future<ChatMessage?> sendMessage(String matchId, String content) async {
    if (AppConfig.isDemoMode) {
      final msg = ChatMessage(
        id: 'local-${DateTime.now().millisecondsSinceEpoch}',
        senderId: userId ?? 'me-demo',
        content: content,
        createdAt: DateTime.now(),
      );
      _demoMessages.putIfAbsent(matchId, () => []).add(msg);
      return msg;
    }

    final res = await http.post(
      Uri.parse('${AppConfig.cleanUrl}/rest/v1/messages'),
      headers: {
        ..._jsonHeaders(),
        'Prefer': 'return=representation',
      },
      body: jsonEncode({
        'match_id': matchId,
        'sender_id': userId,
        'content': content,
      }),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final list = jsonDecode(res.body);
      if (list is List && list.isNotEmpty) {
        return ChatMessage.fromJson(list.first as Map<String, dynamic>);
      }
    }
    return null;
  }

  void signOut() {
    token = null;
    userId = null;
    currentUser = null;
  }
}

class DuyenHongApp extends StatefulWidget {
  const DuyenHongApp({super.key});

  @override
  State<DuyenHongApp> createState() => _DuyenHongAppState();
}

class _DuyenHongAppState extends State<DuyenHongApp> {
  final BackendService _service = BackendService();
  bool _loggedIn = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DuyênHồng',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          secondary: AppColors.primaryLight,
          surface: AppColors.surface,
        ),
        scaffoldBackgroundColor: AppColors.bg,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.bg,
          foregroundColor: AppColors.textDark,
          elevation: 0,
          centerTitle: true,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide(color: AppColors.blush.withAlpha(120)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide(color: AppColors.blush.withAlpha(120)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
          ),
        ),
      ),
      home: _loggedIn
          ? MainShell(
              service: _service,
              onSignOut: () {
                _service.signOut();
                setState(() => _loggedIn = false);
              },
            )
          : AuthScreen(
              service: _service,
              onAuthenticated: () => setState(() => _loggedIn = true),
            ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  final BackendService service;
  final VoidCallback onAuthenticated;

  const AuthScreen({
    super.key,
    required this.service,
    required this.onAuthenticated,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController(text: '21');
  final _bioCtrl = TextEditingController();
  final _picker = ImagePicker();

  bool _isRegister = true;
  bool _loading = false;
  final List<Uint8List> _pickedPhotos = [];

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _showMsg(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pickPhoto() async {
    if (_pickedPhotos.length >= 4) {
      _showMsg('Tối đa 4 ảnh hồ sơ.');
      return;
    }
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() => _pickedPhotos.add(bytes));
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text.trim();

    if (!AppConfig.isDemoMode && (email.isEmpty || password.length < 6)) {
      _showMsg('Nhập email hợp lệ và mật khẩu từ 6 ký tự.');
      return;
    }

    setState(() => _loading = true);
    String? err;

    if (_isRegister) {
      final name = _nameCtrl.text.trim();
      final age = int.tryParse(_ageCtrl.text.trim()) ?? 0;
      final bio = _bioCtrl.text.trim();

      if (name.isEmpty) {
        err = 'Hãy nhập tên hiển thị của bạn.';
      } else if (age < 18) {
        err = 'Tuổi cần từ 18 trở lên.';
      } else if (_pickedPhotos.isEmpty) {
        err = 'Bạn phải tải lên tối thiểu 1 tấm hình làm thẻ hiển thị.';
      } else {
        err = await widget.service.signUp(
          email: email,
          password: password,
          name: name,
          age: age,
          bio: bio.isEmpty ? 'Rất vui được làm quen cùng mọi người!' : bio,
          photos: _pickedPhotos,
        );
      }
    } else {
      err = await widget.service.signIn(email: email, password: password);
    }

    if (!mounted) return;
    setState(() => _loading = false);

    if (err != null) {
      _showMsg(err);
    } else {
      widget.onAuthenticated();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 62, 24, 34),
              decoration: const BoxDecoration(
                gradient: AppColors.romanticGradient,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(55),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.favorite, size: 46, color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'DuyênHồng',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppConfig.isDemoMode
                        ? 'Chế độ Demo • Lướt thẻ & kết bạn'
                        : 'Chạm nhẹ một cái, mở ra một mối duyên',
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.blush.withAlpha(60),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _isRegister = true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _isRegister ? Colors.white : Colors.transparent,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Đăng ký',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _isRegister = false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: !_isRegister ? Colors.white : Colors.transparent,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Đăng nhập',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (!AppConfig.isDemoMode) ...[
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined, color: AppColors.primary),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Mật khẩu',
                        prefixIcon: Icon(Icons.lock_outline, color: AppColors.primary),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_isRegister) ...[
                    const Text(
                      'Ảnh thẻ hồ sơ (bắt buộc tối thiểu 1 ảnh)',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 108,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          ..._pickedPhotos.asMap().entries.map((entry) {
                            return Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Image.memory(
                                      entry.value,
                                      width: 86,
                                      height: 106,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: GestureDetector(
                                      onTap: () => setState(
                                          () => _pickedPhotos.removeAt(entry.key)),
                                      child: Container(
                                        padding: const EdgeInsets.all(3),
                                        decoration: const BoxDecoration(
                                          color: Colors.black54,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          GestureDetector(
                            onTap: _pickPhoto,
                            child: Container(
                              width: 86,
                              height: 106,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.primaryLight,
                                  width: 1.5,
                                ),
                              ),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_a_photo, color: AppColors.primary),
                                  SizedBox(height: 6),
                                  Text(
                                    'Thêm ảnh',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Tên hiển thị',
                              prefixIcon: Icon(Icons.person_outline, color: AppColors.primary),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 1,
                          child: TextField(
                            controller: _ageCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Tuổi'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _bioCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Giới thiệu ngắn về bạn',
                        prefixIcon: Icon(Icons.favorite_border, color: AppColors.primary),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  ElevatedButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(_isRegister ? 'Tạo tài khoản & Bắt đầu' : 'Đăng nhập'),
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

class MainShell extends StatefulWidget {
  final BackendService service;
  final VoidCallback onSignOut;

  const MainShell({
    super.key,
    required this.service,
    required this.onSignOut,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      SwipePage(
        service: widget.service,
        onOpenMatches: () => setState(() => _tabIndex = 1),
      ),
      MatchesPage(service: widget.service),
      ProfilePage(service: widget.service, onSignOut: widget.onSignOut),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.favorite, color: AppColors.primary, size: 24),
            const SizedBox(width: 6),
            Text(
              _tabIndex == 0
                  ? 'DuyênHồng'
                  : _tabIndex == 1
                      ? 'Kết nối'
                      : 'Hồ sơ của tôi',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
          ],
        ),
      ),
      body: pages[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        backgroundColor: Colors.white,
        indicatorColor: AppColors.blush.withAlpha(110),
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.local_fire_department_outlined),
            selectedIcon: Icon(Icons.local_fire_department, color: AppColors.primary),
            label: 'Khám phá',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble, color: AppColors.primary),
            label: 'Tương hợp',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: AppColors.primary),
            label: 'Hồ sơ',
          ),
        ],
      ),
    );
  }
}

class SwipePage extends StatefulWidget {
  final BackendService service;
  final VoidCallback onOpenMatches;

  const SwipePage({
    super.key,
    required this.service,
    required this.onOpenMatches,
  });

  @override
  State<SwipePage> createState() => _SwipePageState();
}

class _SwipePageState extends State<SwipePage> with SingleTickerProviderStateMixin {
  List<UserProfile> _candidates = [];
  bool _loading = true;
  bool _isAnimating = false;
  int _photoIndex = 0;

  Offset _dragOffset = Offset.zero;
  Offset _flyStart = Offset.zero;
  Offset _flyEnd = Offset.zero;
  late final AnimationController _flyController;

  @override
  void initState() {
    super.initState();
    _flyController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        if (!_isAnimating) return;
        final t = Curves.easeOut.transform(_flyController.value);
        setState(() {
          _dragOffset = Offset.lerp(_flyStart, _flyEnd, t) ?? Offset.zero;
        });
      });
    _loadCards();
  }

  @override
  void dispose() {
    _flyController.dispose();
    super.dispose();
  }

  Future<void> _loadCards({bool resetDemo = false}) async {
    setState(() => _loading = true);
    if (resetDemo && AppConfig.isDemoMode) {
      widget.service.resetDemoDeck();
    }
    final list = await widget.service.fetchCandidates();
    if (!mounted) return;
    setState(() {
      _candidates = list;
      _photoIndex = 0;
      _dragOffset = Offset.zero;
      _loading = false;
    });
  }

  Future<void> _animateAndSwipe(bool isLike) async {
    if (_candidates.isEmpty || _isAnimating) return;
    final target = _candidates.first;

    _isAnimating = true;
    _flyStart = _dragOffset;
    _flyEnd = Offset(isLike ? 520 : -520, 40);
    _flyController.reset();
    await _flyController.forward();

    final isMatch = await widget.service.swipe(target: target, isLike: isLike);
    if (!mounted) return;

    setState(() {
      _candidates.removeAt(0);
      _photoIndex = 0;
      _dragOffset = Offset.zero;
      _isAnimating = false;
    });

    if (isMatch && mounted) {
      _showMatchDialog(target);
    }
  }

  void _showMatchDialog(UserProfile partner) {
    final me = widget.service.currentUser;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: AppColors.romanticGradient,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome, color: AppColors.gold, size: 36),
              const SizedBox(height: 8),
              const Text(
                'Tương hợp rồi! 💕',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Bạn và ${partner.name} đều đã nhấn Thích nhau.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (me != null) _AvatarCircle(user: me, radius: 42),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(Icons.favorite, color: Colors.white, size: 30),
                  ),
                  _AvatarCircle(user: partner, radius: 42),
                ],
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    widget.onOpenMatches();
                  },
                  child: const Text('Nhắn tin ngay'),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(
                  'Lướt tiếp',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_candidates.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.blush.withAlpha(70),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.favorite_border,
                    size: 56, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              const Text(
                'Hết thẻ mới rồi!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Hãy quay lại sau hoặc tải lại danh sách để tiếp tục làm quen.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () => _loadCards(resetDemo: true),
                icon: const Icon(Icons.refresh),
                label: const Text('Tải lại thẻ'),
              ),
            ],
          ),
        ),
      );
    }

    final topCard = _candidates.first;
    final nextCard = _candidates.length > 1 ? _candidates[1] : null;
    final dragRatio = (_dragOffset.dx / 120).clamp(-1.0, 1.0);
    final nextScale = 0.94 + 0.06 * dragRatio.abs();

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (nextCard != null)
                      Transform.scale(
                        scale: nextScale,
                        child: _ProfileCard(
                          user: nextCard,
                          photoIndex: 0,
                          stampOpacity: 0,
                        ),
                      ),
                    GestureDetector(
                      onPanStart: (_) {},
                      onPanUpdate: (details) {
                        if (_isAnimating) return;
                        setState(() => _dragOffset += details.delta);
                      },
                      onPanEnd: (_) {
                        if (_isAnimating) return;
                        if (_dragOffset.dx.abs() > 100) {
                          _animateAndSwipe(_dragOffset.dx > 0);
                        } else {
                          setState(() => _dragOffset = Offset.zero);
                        }
                      },
                      onTapUp: (details) {
                        if (topCard.photoCount <= 1) return;
                        final isLeft =
                            details.localPosition.dx < constraints.maxWidth / 2;
                        setState(() {
                          if (isLeft) {
                            _photoIndex = (_photoIndex - 1).clamp(0, topCard.photoCount - 1);
                          } else {
                            _photoIndex = (_photoIndex + 1) % topCard.photoCount;
                          }
                        });
                      },
                      child: Transform.translate(
                        offset: _dragOffset,
                        child: Transform.rotate(
                          angle: _dragOffset.dx / 900,
                          child: _ProfileCard(
                            user: topCard,
                            photoIndex: _photoIndex,
                            stampOpacity: dragRatio,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 18, top: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ActionCircleButton(
                icon: Icons.close,
                color: AppColors.pass,
                size: 62,
                iconSize: 32,
                onTap: () => _animateAndSwipe(false),
              ),
              const SizedBox(width: 24),
              _ActionCircleButton(
                icon: Icons.refresh,
                color: AppColors.gold,
                size: 46,
                iconSize: 22,
                onTap: () => _loadCards(resetDemo: true),
              ),
              const SizedBox(width: 24),
              _ActionCircleButton(
                icon: Icons.favorite,
                color: AppColors.primary,
                size: 62,
                iconSize: 32,
                onTap: () => _animateAndSwipe(true),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  final UserProfile user;
  final int photoIndex;
  final double stampOpacity;

  const _ProfileCard({
    required this.user,
    required this.photoIndex,
    required this.stampOpacity,
  });

  @override
  Widget build(BuildContext context) {
    final safeIdx = user.photoCount == 0
        ? 0
        : photoIndex.clamp(0, user.photoCount - 1);

    Widget background;
    if (user.localPhotos.isNotEmpty) {
      background = Image.memory(user.localPhotos[safeIdx], fit: BoxFit.cover);
    } else if (user.photoUrls.isNotEmpty) {
      background = Image.network(
        user.photoUrls[safeIdx],
        fit: BoxFit.cover,
        loadingBuilder: (ctx, child, progress) {
          if (progress == null) return child;
          return Container(
            color: AppColors.blush.withAlpha(60),
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          );
        },
        errorBuilder: (_, __, ___) => _FallbackArt(user: user),
      );
    } else {
      background = _FallbackArt(user: user);
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withAlpha(45),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            background,
            if (user.photoCount > 1)
              Positioned(
                top: 12,
                left: 14,
                right: 14,
                child: Row(
                  children: List.generate(user.photoCount, (i) {
                    return Expanded(
                      child: Container(
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: i == safeIdx
                              ? Colors.white
                              : Colors.white.withAlpha(110),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.55, 1.0],
                    colors: [
                      Colors.transparent,
                      const Color(0xFF2D1620).withAlpha(215),
                    ],
                  ),
                ),
              ),
            ),
            if (stampOpacity > 0.1)
              Positioned(
                top: 42,
                left: 22,
                child: Opacity(
                  opacity: stampOpacity.clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle: -0.22,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.pinkAccent, width: 3.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'THÍCH ♥',
                        style: TextStyle(
                          color: Colors.pinkAccent,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (stampOpacity < -0.1)
              Positioned(
                top: 42,
                right: 22,
                child: Opacity(
                  opacity: (-stampOpacity).clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle: 0.22,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 3.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'BỎ QUA',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 22,
              right: 22,
              bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Text(
                          user.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${user.age}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 24,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    user.bio,
                    style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.35),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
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

class _FallbackArt extends StatelessWidget {
  final UserProfile user;
  const _FallbackArt({required this.user});

  @override
  Widget build(BuildContext context) {
    final initial = user.name.isNotEmpty ? user.name[0].toUpperCase() : '?';
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [user.accentStart, user.accentEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -40,
            right: -30,
            child: CircleAvatar(
              radius: 110,
              backgroundColor: Colors.white.withAlpha(38),
            ),
          ),
          Positioned(
            bottom: 80,
            left: -40,
            child: CircleAvatar(
              radius: 90,
              backgroundColor: Colors.white.withAlpha(30),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 56,
                  backgroundColor: Colors.white.withAlpha(80),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Thẻ mẫu (Demo)',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarCircle extends StatelessWidget {
  final UserProfile user;
  final double radius;
  const _AvatarCircle({required this.user, required this.radius});

  @override
  Widget build(BuildContext context) {
    if (user.localPhotos.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: MemoryImage(user.localPhotos.first),
      );
    }
    if (user.photoUrls.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: NetworkImage(user.photoUrls.first),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: user.accentStart,
      child: Text(
        user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
        style: TextStyle(
          color: Colors.white,
          fontSize: radius * 0.75,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _ActionCircleButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final VoidCallback onTap;

  const _ActionCircleButton({
    required this.icon,
    required this.color,
    required this.size,
    required this.iconSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: color.withAlpha(90),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: color, size: iconSize),
        ),
      ),
    );
  }
}

class MatchesPage extends StatefulWidget {
  final BackendService service;
  const MatchesPage({super.key, required this.service});

  @override
  State<MatchesPage> createState() => _MatchesPageState();
}

class _MatchesPageState extends State<MatchesPage> {
  List<MatchItem> _matches = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final items = await widget.service.fetchMatches();
    if (!mounted) return;
    setState(() {
      _matches = items;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_matches.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.favorite_outline,
                  size: 64, color: AppColors.blush.withAlpha(200)),
              const SizedBox(height: 12),
              const Text(
                'Chưa có lượt tương hợp nào',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Hãy quay lại tab Khám phá và nhấn Thích những người bạn ấn tượng nhé.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _matches.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (ctx, i) {
          final item = _matches[i];
          return Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              leading: _AvatarCircle(user: item.partner, radius: 28),
              title: Text(
                '${item.partner.name}, ${item.partner.age}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              subtitle: Text(
                item.lastMessage,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textMuted),
              ),
              trailing: const Icon(Icons.chevron_right, color: AppColors.primary),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChatScreen(
                    service: widget.service,
                    match: item,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  final BackendService service;
  final MatchItem match;

  const ChatScreen({
    super.key,
    required this.service,
    required this.match,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  List<ChatMessage> _messages = [];
  Timer? _poller;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    if (!AppConfig.isDemoMode) {
      _poller = Timer.periodic(
        const Duration(seconds: 4),
        (_) => _loadMessages(),
      );
    }
  }

  @override
  void dispose() {
    _poller?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    final msgs = await widget.service.fetchMessages(widget.match.matchId);
    if (!mounted) return;
    setState(() => _messages = msgs);
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();

    final sent = await widget.service.sendMessage(widget.match.matchId, text);
    if (!mounted || sent == null) return;
    setState(() => _messages.add(sent));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final myId = widget.service.userId;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AvatarCircle(user: widget.match.partner, radius: 18),
            const SizedBox(width: 10),
            Text(
              widget.match.partner.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (ctx, i) {
                final m = _messages[i];
                final isMine = m.senderId == myId;
                return Align(
                  alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    constraints: const BoxConstraints(maxWidth: 270),
                    decoration: BoxDecoration(
                      gradient: isMine ? AppColors.romanticGradient : null,
                      color: isMine ? null : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      m.content,
                      style: TextStyle(
                        color: isMine ? Colors.white : AppColors.textDark,
                        fontSize: 15,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Gửi lời chào...',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.primary,
                    child: IconButton(
                      icon: const Icon(Icons.send, color: Colors.white, size: 20),
                      onPressed: _send,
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
}

class ProfilePage extends StatefulWidget {
  final BackendService service;
  final VoidCallback onSignOut;

  const ProfilePage({
    super.key,
    required this.service,
    required this.onSignOut,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _picker = ImagePicker();
  bool _uploading = false;

  Future<void> _addPhoto() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
      imageQuality: 85,
    );
    if (file == null) return;
    setState(() => _uploading = true);
    final bytes = await file.readAsBytes();
    final err = await widget.service.addMyPhoto(bytes);
    if (!mounted) return;
    setState(() => _uploading = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: AppColors.primary),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.service.currentUser;
    if (me == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(child: _AvatarCircle(user: me, radius: 58)),
        const SizedBox(height: 14),
        Text(
          '${me.name}, ${me.age}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          me.bio,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 15),
        ),
        const SizedBox(height: 14),
        Center(
          child: Chip(
            backgroundColor: AppColors.blush.withAlpha(80),
            avatar: Icon(
              AppConfig.isDemoMode ? Icons.phone_android : Icons.cloud_done,
              color: AppColors.primary,
              size: 18,
            ),
            label: Text(
              AppConfig.isDemoMode ? 'Chế độ Demo cục bộ' : 'Đã kết nối Supabase',
              style: const TextStyle(
                color: AppColors.textDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'Bộ ảnh thẻ của bạn',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ...me.localPhotos.map(
              (b) => ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(b, width: 96, height: 118, fit: BoxFit.cover),
              ),
            ),
            ...me.photoUrls.map(
              (url) => ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(url, width: 96, height: 118, fit: BoxFit.cover),
              ),
            ),
            GestureDetector(
              onTap: _uploading ? null : _addPhoto,
              child: Container(
                width: 96,
                height: 118,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primaryLight, width: 1.5),
                ),
                child: _uploading
                    ? const Center(
                        child: CircularProgressIndicator(color: AppColors.primary),
                      )
                    : const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo, color: AppColors.primary),
                          SizedBox(height: 6),
                          Text(
                            'Thêm ảnh',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 30),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
          onPressed: widget.onSignOut,
          icon: const Icon(Icons.logout),
          label: const Text('Đăng xuất'),
        ),
      ],
    );
  }
}
