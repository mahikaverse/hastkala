import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/services/api_config.dart';
import '../../../core/services/auth_service.dart';
import '../models/product_studio_models.dart';

class StudioExportConflictException implements Exception {
  final String message;
  final List<dynamic> hardFailures;

  StudioExportConflictException(this.message, this.hardFailures);
}

class ProductStudioService {
  static final ProductStudioService _instance = ProductStudioService._internal();
  factory ProductStudioService() => _instance;
  ProductStudioService._internal();

  String get _userId =>
      AuthService().currentUser?.id ?? AuthService().userEmail ?? 'artisan_local';

  Map<String, String> get _headers {
    return {
      'Content-Type': 'application/json',
      'x-user-id': _userId,
    };
  }

  String resolveUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    final trimmed = path.trim();
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:image') ||
        trimmed.startsWith('assets/')) {
      return trimmed;
    }
    try {
      if (File(trimmed).existsSync()) return trimmed;
    } catch (_) {}
    final base = ApiConfig.baseUrl;
    return trimmed.startsWith('/') ? '$base$trimmed' : '$base/$trimmed';
  }

  Future<StudioProject> uploadImages({
    required List<String> filePaths,
    String? projectId,
    String marketplace = 'amazon_india',
    String category = 'handicrafts',
  }) async {
    final uid = _userId;
    Exception? lastErr;

    for (final host in ApiConfig.candidateUrls) {
      try {
        final uri = Uri.parse('$host/api/product-studio/upload');
        final req = http.MultipartRequest('POST', uri);
        req.headers['x-user-id'] = uid;
        req.fields['marketplace'] = marketplace;
        req.fields['category'] = category;
        if (projectId != null) req.fields['project_id'] = projectId;

        for (final path in filePaths) {
          final bytes = await File(path).readAsBytes();
          final lower = path.toLowerCase();
          final subType = lower.endsWith('.png')
              ? 'png'
              : (lower.endsWith('.webp') ? 'webp' : 'jpeg');
          req.files.add(
            http.MultipartFile.fromBytes(
              'files',
              bytes,
              filename: path.split(Platform.pathSeparator).last,
              contentType: MediaType('image', subType),
            ),
          );
        }

        final streamed = await req.send().timeout(const Duration(seconds: 60));
        final body = await streamed.stream.bytesToString();
        if (streamed.statusCode == 200) {
          final data = jsonDecode(body) as Map<String, dynamic>;
          return StudioProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
        }
        lastErr = Exception('Upload failed (${streamed.statusCode}): $body');
      } catch (e) {
        lastErr = Exception(e.toString());
      }
    }
    throw lastErr ?? Exception('Could not upload images.');
  }

  Future<StudioProject> analyzeProject(String projectId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/analyze');
    final resp = await http
        .post(uri, headers: _headers, body: jsonEncode({'project_id': projectId}))
        .timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) {
      throw Exception('Analysis failed: ${resp.body}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return StudioProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<StudioProject> assignRoles({
    required String projectId,
    required String marketplace,
    required String category,
    required List<Map<String, dynamic>> assignments,
    required VerifiedProductFacts verifiedFacts,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/assign-roles');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({
            'project_id': projectId,
            'marketplace': marketplace,
            'category': category,
            'assignments': assignments,
            'verified_facts': verifiedFacts.toJson(),
          }),
        )
        .timeout(const Duration(seconds: 30));
    if (resp.statusCode != 200) {
      throw Exception('Failed to save roles: ${resp.body}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return StudioProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<String> startGenerate(String projectId, {List<String>? imageIds}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/generate');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({'project_id': projectId, 'image_ids': imageIds}),
        )
        .timeout(const Duration(seconds: 30));
    if (resp.statusCode != 200) {
      throw Exception('Failed to start generation: ${resp.body}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return data['job']['id'].toString();
  }

  Future<Map<String, dynamic>> getJobStatus(String jobId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/jobs/$jobId');
    final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw Exception('Job status failed');
    return Map<String, dynamic>.from((jsonDecode(resp.body) as Map)['job'] as Map);
  }

  Future<StudioProject> getProject(String projectId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/projects/$projectId');
    final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) throw Exception('Failed to load project');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return StudioProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<List<StudioProject>> listProjects() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/projects');
    final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return [];
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return (data['projects'] as List? ?? [])
        .map((e) => StudioProject.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Map<String, dynamic>> getImageDetails(String imageId, {String? projectId}) async {
    final q = projectId != null ? '?project_id=$projectId' : '';
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/images/$imageId$q');
    final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw Exception('Failed to load image details');
    return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
  }

  Future<StudioImageCard> editImage({
    required String imageId,
    required String projectId,
    required Map<String, dynamic> payload,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/images/$imageId/edit?project_id=$projectId');
    final resp = await http
        .post(uri, headers: _headers, body: jsonEncode(payload))
        .timeout(const Duration(seconds: 90));
    if (resp.statusCode != 200) {
      throw Exception('Edit failed: ${resp.body}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return StudioImageCard.fromJson(Map<String, dynamic>.from(data['image'] as Map));
  }

  Future<String> regenerateImage({
    required String imageId,
    required String projectId,
    String? customInstructions,
    VerifiedProductFacts? verifiedFacts,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/images/$imageId/regenerate?project_id=$projectId');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({
            'custom_instructions': customInstructions,
            if (verifiedFacts != null) 'verified_facts': verifiedFacts.toJson(),
          }),
        )
        .timeout(const Duration(seconds: 30));
    if (resp.statusCode != 200) {
      throw Exception('Regenerate failed: ${resp.body}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return data['job']['id'].toString();
  }

  Future<StudioProject> addImageSlot({
    required String projectId,
    required String role,
    String? sourceImageId,
    String? customLabel,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/images/add');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({
            'project_id': projectId,
            'role': role,
            'source_image_id': sourceImageId,
            'custom_label': customLabel,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) throw Exception('Failed to add image slot');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return StudioProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<StudioProject> deleteImage(String imageId, String projectId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/images/$imageId?project_id=$projectId');
    final resp = await http.delete(uri, headers: _headers).timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw Exception('Delete failed');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return StudioProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<StudioProject> reorderImages(String projectId, List<String> orderedIds) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/images/reorder');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({'project_id': projectId, 'ordered_image_ids': orderedIds}),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw Exception('Reorder failed');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return StudioProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<File> downloadExportZip(String projectId, {bool force = false}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/product-studio/export/$projectId?force=$force');
    final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 60));
    if (resp.statusCode == 409) {
      final detail = (jsonDecode(resp.body) as Map)['detail'] as Map;
      throw StudioExportConflictException(
        detail['message']?.toString() ?? 'Compliance warnings found.',
        (detail['hard_failures'] as List?) ?? [],
      );
    }
    if (resp.statusCode != 200) {
      throw Exception('Export failed (${resp.statusCode})');
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/Hastkala_Product_Export_$projectId.zip');
    await file.writeAsBytes(resp.bodyBytes);
    return file;
  }

  Future<File> downloadSingleImage(String imageUrl, String filename) async {
    final uri = Uri.parse(resolveUrl(imageUrl));
    final resp = await http.get(uri).timeout(const Duration(seconds: 30));
    if (resp.statusCode != 200) throw Exception('Download failed');
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(resp.bodyBytes);
    return file;
  }
}
