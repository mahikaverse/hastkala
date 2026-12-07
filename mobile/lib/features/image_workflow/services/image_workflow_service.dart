import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/services/api_config.dart';
import '../../../core/services/auth_service.dart';
import '../models/image_workflow_models.dart';
import 'workflow_error_mapper.dart';

class ImageWorkflowService {
  static final ImageWorkflowService _instance = ImageWorkflowService._internal();
  factory ImageWorkflowService() => _instance;
  ImageWorkflowService._internal();

  String get _uid =>
      AuthService().currentUser?.id ?? AuthService().userEmail ?? 'artisan_local';

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'x-user-id': _uid,
      };

  String resolveUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final base = ApiConfig.baseUrl;
    return path.startsWith('/') ? '$base$path' : '$base/$path';
  }

  Future<List<WorkflowTemplateItem>> getTemplates() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/templates');
    final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return [];
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return (data['templates'] as List? ?? [])
        .map((e) => WorkflowTemplateItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<WorkflowProject> createWorkflow({
    required String category,
    String subcategory = '',
    required String marketplace,
    String productName = '',
    int preferredCount = 5,
    String? templateId,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/create');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({
            'category': category,
            'subcategory': subcategory,
            'marketplace': marketplace,
            'product_name': productName,
            'preferred_count': preferredCount,
            if (templateId != null) 'template_id': templateId,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) throw Exception('Create workflow failed: ${resp.body}');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<void> saveTemplate({
    required String name,
    required WorkflowProject project,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/templates');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({
            'name': name,
            'category': project.category,
            'marketplace': project.marketplace,
            'project_id': project.id,
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw Exception('Save template failed');
  }

  Future<WorkflowProject> uploadSlotPhoto({
    required String projectId,
    required String slotId,
    required String filePath,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/upload');
    final req = http.MultipartRequest('POST', uri);
    req.headers['x-user-id'] = _uid;
    req.fields['project_id'] = projectId;
    req.fields['slot_id'] = slotId;

    final bytes = await File(filePath).readAsBytes();
    final lower = filePath.toLowerCase();
    final sub = lower.endsWith('.png') ? 'png' : (lower.endsWith('.webp') ? 'webp' : 'jpeg');
    req.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filePath.split(Platform.pathSeparator).last,
        contentType: MediaType('image', sub),
      ),
    );
    final streamed = await req.send().timeout(const Duration(seconds: 45));
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode != 200) throw Exception('Upload failed: $body');
    final data = jsonDecode(body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<WorkflowProject> uploadBatchPhotos({
    required String projectId,
    required List<String> filePaths,
    bool autoProcess = true,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/upload-batch');
    final req = http.MultipartRequest('POST', uri);
    req.headers['x-user-id'] = _uid;
    req.fields['project_id'] = projectId;
    req.fields['auto_process'] = autoProcess.toString();

    for (final filePath in filePaths) {
      final bytes = await File(filePath).readAsBytes();
      final lower = filePath.toLowerCase();
      final sub = lower.endsWith('.png') ? 'png' : (lower.endsWith('.webp') ? 'webp' : 'jpeg');
      req.files.add(
        http.MultipartFile.fromBytes(
          'files',
          bytes,
          filename: filePath.split(Platform.pathSeparator).last,
          contentType: MediaType('image', sub),
        ),
      );
    }
    final streamed = await req.send().timeout(const Duration(seconds: 90));
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode != 200) throw Exception('Batch upload failed: $body');
    final data = jsonDecode(body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<List<WorkflowProject>> listProjects() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/projects');
    final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return [];
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return (data['projects'] as List? ?? [])
        .map((e) => WorkflowProject.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<WorkflowProject> saveFacts(String projectId, Map<String, dynamic> verifiedFacts) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/facts');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({'project_id': projectId, 'verified_facts': verifiedFacts}),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw Exception('Failed to save measurements');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<WorkflowProject> processSlot({
    required String projectId,
    required String slotId,
    String action = 'process',
    String? backgroundMode,
    String? customInstructions,
    Map<String, double>? cropBox,
    int? rotationDeg,
    double? brightness,
    double? contrast,
    double? sharpness,
    double? coverage,
    double? offsetX,
    double? offsetY,
    Map<String, dynamic>? dimensionStyle,
    List<Map<String, dynamic>>? includedItems,
    String? includedLayout,
    int? selectedAccessoryIndex,
    String? includedBgColor,
    Map<String, dynamic>? verifiedFacts,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/process-image');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({
            'project_id': projectId,
            'slot_id': slotId,
            'action': action,
            if (backgroundMode != null) 'background_mode': backgroundMode,
            if (customInstructions != null) 'custom_instructions': customInstructions,
            if (cropBox != null) 'crop_box': cropBox,
            if (rotationDeg != null) 'rotation_deg': rotationDeg,
            if (brightness != null) 'brightness': brightness,
            if (contrast != null) 'contrast': contrast,
            if (sharpness != null) 'sharpness': sharpness,
            if (coverage != null) 'coverage': coverage,
            if (offsetX != null) 'offset_x': offsetX,
            if (offsetY != null) 'offset_y': offsetY,
            if (dimensionStyle != null) 'dimension_style': dimensionStyle,
            if (includedItems != null) 'included_items': includedItems,
            if (includedLayout != null) 'included_layout': includedLayout,
            if (selectedAccessoryIndex != null) 'selected_accessory_index': selectedAccessoryIndex,
            if (includedBgColor != null) 'included_bg_color': includedBgColor,
            if (verifiedFacts != null) 'verified_facts': verifiedFacts,
          }),
        )
        .timeout(const Duration(seconds: 90));
    if (resp.statusCode != 200) {
      throw _parseFriendlyError(resp.body);
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    if (data['project'] is Map) {
      return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
    }
    return getProject(projectId);
  }

  FriendlyWorkflowException _parseFriendlyError(String body) {
    try {
      final parsed = jsonDecode(body);
      final detail = parsed is Map ? parsed['detail'] : null;
      if (detail is Map) {
        final en = detail['user_message_en']?.toString();
        final hi = detail['user_message_hi']?.toString();
        if (en != null && en.isNotEmpty) {
          return FriendlyWorkflowException(
            messageEn: en,
            messageHi: hi ?? en,
          );
        }
      }
    } catch (_) {}
    return const FriendlyWorkflowException(
      messageEn: 'There was a problem preparing your photo. Please try again. Your original photo is safe.',
      messageHi: 'फोटो तैयार करते समय थोड़ी समस्या आई है। कृपया दोबारा कोशिश करें। आपकी original फोटो सुरक्षित है।',
    );
  }

  Future<WorkflowProject> updateSlotMeta({
    required String projectId,
    required String slotId,
    String? title,
    String? role,
    bool restoreSuggested = false,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/update-slot');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({
            'project_id': projectId,
            'slot_id': slotId,
            if (title != null) 'title': title,
            if (role != null) 'role': role,
            'restore_suggested': restoreSuggested,
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw _parseFriendlyError(resp.body);
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<AIQualityReview> fetchAiReview(String projectId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/ai-review/$projectId');
    final resp = await http.post(uri, headers: _headers).timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) throw _parseFriendlyError(resp.body);
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return AIQualityReview.fromJson(data);
  }

  Future<String> uploadAccessoryPhoto({
    required String projectId,
    required String slotId,
    required String filePath,
    bool removeBg = true,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/upload-accessory');
    final req = http.MultipartRequest('POST', uri);
    req.headers['x-user-id'] = _uid;
    req.fields['project_id'] = projectId;
    req.fields['slot_id'] = slotId;
    req.fields['remove_bg'] = removeBg.toString();

    final bytes = await File(filePath).readAsBytes();
    final lower = filePath.toLowerCase();
    final sub = lower.endsWith('.png') ? 'png' : (lower.endsWith('.webp') ? 'webp' : 'jpeg');
    req.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filePath.split(Platform.pathSeparator).last,
        contentType: MediaType('image', sub),
      ),
    );
    final streamed = await req.send().timeout(const Duration(seconds: 60));
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode != 200) throw Exception('Accessory upload failed: $body');
    final data = jsonDecode(body) as Map<String, dynamic>;
    return data['image_url']?.toString() ?? '';
  }

  Future<WorkflowProject> saveRenderedSlotImage({
    required String projectId,
    required String slotId,
    required Uint8List pngBytes,
    Map<String, dynamic>? verifiedFacts,
    Map<String, dynamic>? dimensionStyle,
    Map<String, dynamic>? giftCollageState,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/save-rendered');
    final req = http.MultipartRequest('POST', uri);
    req.headers['x-user-id'] = _uid;
    req.fields['project_id'] = projectId;
    req.fields['slot_id'] = slotId;
    if (verifiedFacts != null && verifiedFacts.isNotEmpty) {
      req.fields['verified_facts'] = jsonEncode(verifiedFacts);
    }
    if (dimensionStyle != null && dimensionStyle.isNotEmpty) {
      req.fields['dimension_style'] = jsonEncode(dimensionStyle);
    }
    if (giftCollageState != null && giftCollageState.isNotEmpty) {
      req.fields['gift_collage_state'] = jsonEncode(giftCollageState);
    }
    req.files.add(
      http.MultipartFile.fromBytes(
        'file',
        pngBytes,
        filename: 'rendered_${slotId}.png',
        contentType: MediaType('image', 'png'),
      ),
    );
    final streamed = await req.send().timeout(const Duration(seconds: 25));
    final resp = await http.Response.fromStream(streamed);
    if (resp.statusCode != 200) {
      throw Exception('Could not save rendered image (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<WorkflowProject> approveSlot(String projectId, String slotId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/approve-image');
    final resp = await http
        .post(uri, headers: _headers, body: jsonEncode({'project_id': projectId, 'slot_id': slotId}))
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      String msg = 'Cannot approve';
      try {
        final parsed = jsonDecode(resp.body);
        if (parsed is Map && parsed['detail'] != null) {
          msg = parsed['detail'].toString();
        }
      } catch (_) {}
      throw FriendlyWorkflowException(messageEn: msg, messageHi: msg);
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<WorkflowProject> addSlot({
    required String projectId,
    required String role,
    required String title,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/add-slot');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({'project_id': projectId, 'role': role, 'title': title, 'required': false}),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw Exception('Add slot failed');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<WorkflowProject> deleteSlot(String projectId, String slotId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/slot/$slotId?project_id=$projectId');
    final resp = await http.delete(uri, headers: _headers).timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw Exception('Delete slot failed');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<WorkflowProject> reorderSlots(String projectId, List<String> orderedIds) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/reorder');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({'project_id': projectId, 'ordered_slot_ids': orderedIds}),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw Exception('Reorder failed');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<WorkflowProject> getProject(String projectId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/project/$projectId');
    final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) throw Exception('Load project failed');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return WorkflowProject.fromJson(Map<String, dynamic>.from(data['project'] as Map));
  }

  Future<Map<String, dynamic>> completeWorkflow(
    String projectId, {
    bool saveAsDraft = false,
    bool forceContinue = false,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/complete');
    final resp = await http
        .post(
          uri,
          headers: _headers,
          body: jsonEncode({
            'project_id': projectId,
            'save_as_draft': saveAsDraft,
            'force_continue': forceContinue,
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode == 409) {
      final decoded = jsonDecode(resp.body) as Map;
      final detail = decoded['detail'];
      if (detail is Map) {
        final unmet = (detail['unmet_required'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const <String>[];
        final failed = (detail['hard_failed'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const <String>[];
        throw WorkflowIncompleteException(
          unmetRequired: unmet,
          hardFailed: failed,
        );
      }
      throw WorkflowIncompleteException();
    }
    if (resp.statusCode != 200) throw Exception('Complete failed: ${resp.body}');
    return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
  }

  Future<File> exportZip(String projectId) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/image-workflow/export/$projectId');
    final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) throw Exception('Export failed');
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/Hastkala_Image_Workflow_$projectId.zip');
    await file.writeAsBytes(resp.bodyBytes);
    return file;
  }
}
