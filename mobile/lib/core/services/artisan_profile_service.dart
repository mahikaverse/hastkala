import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/artisan_profile.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'data_service.dart';

class ArtisanProfileService {
  static final ArtisanProfileService _instance = ArtisanProfileService._internal();
  factory ArtisanProfileService() => _instance;
  ArtisanProfileService._internal();

  final DataService _dataService = DataService();

  String? get currentUserId => AuthService().currentUser?.id;

  ArtisanProfile? _cachedProfile;
  Future<void>? _refreshing;

  /// Immediate in-memory / seed / synthesized profile (0ms, no network wait)
  ArtisanProfile? get cachedProfile {
    if (_cachedProfile != null) return _cachedProfile;
    final userId = currentUserId;
    if (userId != null && userId.isNotEmpty) {
      final p = _dataService.getArtisanProfileByUserId(userId);
      if (p != null) {
        _cachedProfile = p;
        return p;
      }
    }
    if (_dataService.artisanProfiles.isNotEmpty) {
      _cachedProfile = _dataService.artisanProfiles.first;
      return _cachedProfile;
    }
    final user = AuthService().currentUser;
    if (user != null) {
      final meta = user.userMetadata;
      final name = (meta['name'] as String?) ?? user.email.split('@').first;
      _cachedProfile = ArtisanProfile(
        id: 'ap_',
        userId: user.id,
        name: name.isNotEmpty ? name : 'Artisan',
        avatarUrl: (meta['avatar_url'] as String?) ?? '',
        bio: 'Handmade crafts crafted with love and tradition.',
        craftSpecialization: (meta['craft'] as String?) ?? 'Traditional Crafts',
        location: (meta['location'] as String?) ?? 'India',
        state: (meta['state'] as String?) ?? '',
        yearsOfExperience: 5,
        craftStory: '',
        createdAt: DateTime.now(),
      );
      return _cachedProfile;
    }
    return null;
  }

  /// Returns cached profile instantly (0ms) and refreshes in background,
  /// completely avoiding 1-2 minute UI loading freezes.
  Future<ArtisanProfile?> getProfile({bool forceRefresh = false}) async {
    final cached = cachedProfile;
    if (!forceRefresh && cached != null) {
      _refreshInBackground();
      return cached;
    }
    final fetched = await _fetchProfile();
    return fetched ?? cached ?? cachedProfile;
  }

  void _refreshInBackground() {
    if (_refreshing != null) return;
    _refreshing = _fetchProfile()
        .timeout(const Duration(seconds: 4))
        .then((_) {})
        .catchError((_) {})
        .whenComplete(() => _refreshing = null);
  }

  List<String> _targetHosts() {
    final list = <String>[];
    if (ApiConfig.baseUrl.isNotEmpty) list.add(ApiConfig.baseUrl);
    if (ApiConfig.productionUrl.isNotEmpty && !list.contains(ApiConfig.productionUrl)) {
      list.add(ApiConfig.productionUrl);
    }
    if (list.isEmpty) list.addAll(ApiConfig.candidateUrls);
    return list;
  }

  Future<ArtisanProfile?> _fetchProfile() async {
    final userId = currentUserId;
    if (userId == null || userId.isEmpty) {
      return cachedProfile;
    }

    bool serverResponded = false;
    final hosts = _targetHosts();
    for (final host in hosts) {
      try {
        final uri = Uri.parse('$host/api/artisans/profile?user_id=$userId');
        final res = await http
            .get(uri, headers: AuthService().authHeaders)
            .timeout(const Duration(milliseconds: 2500));
        if (res.statusCode == 200) {
          serverResponded = true;
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final row = data['data'];
          if (row != null) {
            final profile = ArtisanProfile.fromMap(
                Map<String, dynamic>.from(row as Map));
            _syncToDataService(profile);
            return profile;
          }
          break; // Connected ok, but no profile row in DB
        }
      } catch (_) {
        continue;
      }
    }

    // Only create on server if server was actually reachable
    if (serverResponded) {
      final user = AuthService().currentUser;
      final meta = user?.userMetadata ?? <String, dynamic>{};
      final name = (meta['name'] as String?) ??
          user?.email.split('@').first ??
          'Artisan';

      final newProfile = ArtisanProfile(
        id: '',
        userId: userId,
        name: name,
        avatarUrl: '',
        bio: 'Handmade crafts crafted with love and tradition.',
        craftSpecialization: 'Traditional Crafts',
        location: 'India',
        state: '',
        yearsOfExperience: 5,
        craftStory: '',
        createdAt: DateTime.now(),
      );
      final created = await updateProfile(newProfile);
      if (created != null) return created;
    }

    return cachedProfile;
  }

  Future<ArtisanProfile?> updateProfile(ArtisanProfile profile) async {
    final userId =
        profile.userId.isNotEmpty ? profile.userId : (currentUserId ?? '');
    ArtisanProfile updatedProfile = profile;

    // Immediately sync locally so user sees update with 0ms delay
    _syncToDataService(updatedProfile);

    if (userId.isNotEmpty) {
      try {
        final payload = profile.toDbMap();
        payload['user_id'] = userId;
        payload['id'] = profile.id;

        for (final host in _targetHosts()) {
          try {
            final uri = Uri.parse('$host/api/artisans/profile');
            final res = await http
                .post(
                  uri,
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode(payload),
                )
                .timeout(const Duration(seconds: 3));
            if (res.statusCode == 200) {
              final data = jsonDecode(res.body) as Map<String, dynamic>;
              final row = data['data'];
              if (row != null) {
                updatedProfile = ArtisanProfile.fromMap(
                    Map<String, dynamic>.from(row as Map));
                _syncToDataService(updatedProfile);
              }
              break;
            }
          } catch (_) {
            continue;
          }
        }
      } catch (e) {
        developerLog('Error saving profile: $e');
      }
    }

    return updatedProfile;
  }

  Future<bool> saveStory(String story) async {
    final userId = currentUserId;
    if (userId != null && userId.isNotEmpty) {
      try {
        for (final host in ApiConfig.candidateUrls) {
          try {
            final uri = Uri.parse('$host/api/artisans/profile/story');
            final res = await http
                .put(
                  uri,
                  headers: AuthService()
                      .authHeaders
                      ..['Content-Type'] = 'application/json',
                  body: jsonEncode({'craft_story': story}),
                )
                .timeout(const Duration(seconds: 8));
            if (res.statusCode == 200) {
              final p = _dataService.getArtisanProfileByUserId(userId) ??
                  (_dataService.artisanProfiles.isNotEmpty
                      ? _dataService.artisanProfiles.first
                      : null);
              if (p != null) {
                _syncToDataService(p.copyWith(craftStory: story));
              }
              return true;
            }
          } catch (_) {
            continue;
          }
        }
      } catch (e) {
        developerLog('Error saving craft story: $e');
      }
    }

    if (_dataService.artisanProfiles.isNotEmpty) {
      final p = _dataService.artisanProfiles.first;
      _syncToDataService(p.copyWith(craftStory: story));
      return true;
    }
    return false;
  }

  Future<String?> uploadAvatar(File imageFile) async {
    final userId =
        currentUserId ?? 'artisan_${DateTime.now().millisecondsSinceEpoch}';
    String? publicUrl;

    try {
      final bytes = await imageFile.readAsBytes();
      final ext = imageFile.path.split('.').last.toLowerCase();
      final fileName = 'avatar_${userId}_${DateTime.now().millisecondsSinceEpoch}.$ext';

      for (final host in ApiConfig.candidateUrls) {
        try {
          final uri = Uri.parse('$host/api/artisans/profile/avatar');
          final request = http.MultipartRequest('POST', uri)
            ..headers.addAll(AuthService().authHeaders)
            ..files.add(http.MultipartFile.fromBytes(
              'file',
              bytes,
              filename: fileName,
              contentType: MediaType('image', ext == 'jpg' ? 'jpeg' : ext),
            ));
          final streamed =
              await request.send().timeout(const Duration(seconds: 8));
          if (streamed.statusCode == 200) {
            final body = await streamed.stream.bytesToString();
            final data = jsonDecode(body) as Map<String, dynamic>;
            publicUrl = data['url'] as String?;
            if (publicUrl != null && publicUrl.isNotEmpty) break;
          }
        } catch (_) {
          continue;
        }
      }
    } catch (e) {
      developerLog('Avatar upload failed: $e');
    }

    final effectiveUrl = publicUrl ?? '';

    if (publicUrl != null && currentUserId != null && currentUserId!.isNotEmpty) {
      final p = _dataService.getArtisanProfileByUserId(currentUserId!) ??
          (_dataService.artisanProfiles.isNotEmpty
              ? _dataService.artisanProfiles.first
              : null);
      if (p != null) {
        _syncToDataService(p.copyWith(avatarUrl: effectiveUrl));
      }
    }

    return effectiveUrl.isNotEmpty ? effectiveUrl : null;
  }

  Future<String?> transcribeAudio(String audioPath, {String language = 'hi'}) async {
    final file = File(audioPath);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length < 500) return null;

    final groqKey = ApiConfig.groqApiKey;
    if (groqKey.isNotEmpty) {
      try {
        final uri = Uri.parse('https://api.groq.com/openai/v1/audio/transcriptions');
        final request = http.MultipartRequest('POST', uri)
          ..headers['Authorization'] = 'Bearer $groqKey'
          ..fields['model'] = 'whisper-large-v3-turbo'
          ..fields['response_format'] = 'json';
        if (language.isNotEmpty) {
          request.fields['language'] = language;
        }
        final ext = audioPath.split('.').last.toLowerCase();
        final mimeType = ext == 'mp4' || ext == 'm4a'
            ? MediaType('audio', 'mp4')
            : ext == 'wav'
                ? MediaType('audio', 'wav')
                : MediaType('audio', 'mpeg');
        request.files.add(http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: 'voice_story.$ext',
          contentType: mimeType,
        ));
        final streamed = await request.send().timeout(const Duration(seconds: 25));
        if (streamed.statusCode == 200) {
          final resStr = await streamed.stream.bytesToString();
          final data = jsonDecode(resStr) as Map<String, dynamic>;
          final text = (data['text'] as String?)?.trim();
          if (text != null && text.isNotEmpty) return text;
        }
      } catch (_) {}
    }

    for (final host in ApiConfig.candidateUrls) {
      try {
        final uri = Uri.parse('$host/api/ai/transcribe');
        final req = http.MultipartRequest('POST', uri);
        final ext = audioPath.split('.').last.toLowerCase();
        req.files.add(http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: 'story.$ext',
          contentType: MediaType('audio', ext == 'wav' ? 'wav' : 'mp4'),
        ));
        if (language.isNotEmpty) {
          req.fields['language'] = language;
        }
        final streamed = await req.send().timeout(const Duration(seconds: 15));
        if (streamed.statusCode == 200) {
          final body = await streamed.stream.bytesToString();
          final data = jsonDecode(body) as Map<String, dynamic>;
          final transcript = (data['transcript'] as String?)?.trim();
          if (transcript != null && transcript.isNotEmpty) return transcript;
        }
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<String?> enhanceStoryWithAI({
    required String rawStory,
    required String artisanName,
    required String craft,
    String language = 'en',
  }) async {
    if (rawStory.trim().isEmpty) return null;
    final groqKey = ApiConfig.groqApiKey;
    if (groqKey.isEmpty) return null;

    try {
      final prompt = '''
You are an artisan storyteller for RackAI, a platform celebrating authentic Indian handicrafts.
An artisan named "$artisanName" who specializes in "$craft" spoke this raw personal story:

"""
$rawStory
"""

Your task:
Rewrite this into a beautiful, heartfelt, first-person craft story ("I am $artisanName...").
Guidelines:
1. Speak in the artisan's authentic voice (humble, passionate, proud of traditional roots).
2. Highlight how they learned the craft, materials used, generational heritage, and love for creating handmade pieces.
3. Keep it 2 to 3 engaging paragraphs.
4. Return ONLY the story text directly. Do NOT include markdown headers, quotes around the whole text, or conversational preambles.
''';

      final response = await http.post(
        Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
        headers: {
          'Authorization': 'Bearer $groqKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': 'llama-3.3-70b-versatile',
          'messages': [
            {
              'role': 'system',
              'content':
                  'You are a warm, culturally sensitive craft biographer for Indian artisans.',
            },
            {
              'role': 'user',
              'content': prompt,
            }
          ],
          'temperature': 0.7,
          'max_tokens': 600,
        }),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final choices = data['choices'] as List?;
        if (choices != null && choices.isNotEmpty) {
          final content = choices[0]['message']['content'] as String?;
          if (content != null && content.trim().isNotEmpty) {
            return content.trim();
          }
        }
      }
    } catch (e) {
      developerLog('AI enhance story failed: $e');
    }
    return null;
  }

  void _syncToDataService(ArtisanProfile profile) {
    _cachedProfile = profile;
    try {
      final list = _dataService.artisanProfiles;
      final idx = list.indexWhere((p) =>
          (profile.id.isNotEmpty && p.id == profile.id) ||
          (profile.userId.isNotEmpty && p.userId == profile.userId));
      if (idx != -1) {
        _dataService.updateArtisanProfile(list[idx].id, profile);
      } else if (list.isNotEmpty) {
        _dataService.updateArtisanProfile(list.first.id, profile);
      }
    } catch (_) {}
  }

  void developerLog(String message) {
    // ignore: avoid_print
    print('[ArtisanProfileService] $message');
  }
}
