/// Data models for HastKala AI Product Photography Studio.
library;

class ComplianceCheckItem {
  final String name;
  final String outcome; // passed, failed, recommendation, manual_review_required
  final bool isHardFailure;
  final String message;

  const ComplianceCheckItem({
    required this.name,
    required this.outcome,
    required this.isHardFailure,
    required this.message,
  });

  factory ComplianceCheckItem.fromJson(Map<String, dynamic> json) {
    return ComplianceCheckItem(
      name: json['name']?.toString() ?? '',
      outcome: json['outcome']?.toString() ?? 'manual_review_required',
      isHardFailure: json['is_hard_failure'] == true,
      message: json['message']?.toString() ?? '',
    );
  }
}

class StudioValidationResult {
  final String marketplace;
  final String role;
  final String status; // ready_for_review, hard_failure, needs_attention
  final bool hasHardFailures;
  final List<ComplianceCheckItem> checks;

  const StudioValidationResult({
    required this.marketplace,
    required this.role,
    required this.status,
    required this.hasHardFailures,
    required this.checks,
  });

  factory StudioValidationResult.fromJson(Map<String, dynamic> json) {
    return StudioValidationResult(
      marketplace: json['marketplace']?.toString() ?? 'amazon_india',
      role: json['role']?.toString() ?? 'main_image',
      status: json['status']?.toString() ?? 'needs_attention',
      hasHardFailures: json['has_hard_failures'] == true,
      checks: (json['checks'] as List? ?? [])
          .map((e) => ComplianceCheckItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class ImageHistoryEntry {
  final String id;
  final String imageId;
  final String imageUrl;
  final String? thumbnailUrl;
  final String prompt;
  final String operation;
  final String createdAt;

  const ImageHistoryEntry({
    required this.id,
    required this.imageId,
    required this.imageUrl,
    this.thumbnailUrl,
    required this.prompt,
    required this.operation,
    required this.createdAt,
  });

  factory ImageHistoryEntry.fromJson(Map<String, dynamic> json) {
    return ImageHistoryEntry(
      id: json['id']?.toString() ?? '',
      imageId: json['image_id']?.toString() ?? '',
      imageUrl: json['image_url']?.toString() ?? '',
      thumbnailUrl: json['thumbnail_url']?.toString(),
      prompt: json['prompt']?.toString() ?? '',
      operation: json['operation']?.toString() ?? 'upload',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class StudioImageCard {
  final String id;
  final String projectId;
  final int position;
  final String role;
  final String? customLabel;
  final String? suggestedRole;
  final String? roleMismatchNote;
  final String originalUrl;
  final String? thumbnailUrl;
  final String? generatedUrl;
  final String status;
  final String? errorMessage;
  final String customInstructions;
  final Map<String, dynamic> editParams;
  final StudioValidationResult? validationResult;
  final List<ImageHistoryEntry> history;
  final int historyIndex;

  const StudioImageCard({
    required this.id,
    required this.projectId,
    required this.position,
    required this.role,
    this.customLabel,
    this.suggestedRole,
    this.roleMismatchNote,
    required this.originalUrl,
    this.thumbnailUrl,
    this.generatedUrl,
    required this.status,
    this.errorMessage,
    required this.customInstructions,
    required this.editParams,
    this.validationResult,
    required this.history,
    required this.historyIndex,
  });

  String get displayUrl => generatedUrl ?? thumbnailUrl ?? originalUrl;

  String get roleDisplayName {
    if (customLabel != null && customLabel!.trim().isNotEmpty) {
      return customLabel!;
    }
    return roleLabels[role] ?? role.replaceAll('_', ' ');
  }

  static const Map<String, String> roleLabels = {
    'main_image': 'Main Image',
    'interior_view': 'Interior / Open View',
    'dimensions': 'Product Dimensions',
    'lifestyle': 'Lifestyle Image',
    'product_details': 'Product Details',
    'package_contents': 'Package Contents',
    'usage_instructions': 'Usage Instructions',
    'product_benefits': 'Product Benefits',
    'alternate_angle': 'Alternate Angle',
  };

  factory StudioImageCard.fromJson(Map<String, dynamic> json) {
    return StudioImageCard(
      id: json['id']?.toString() ?? '',
      projectId: json['project_id']?.toString() ?? '',
      position: (json['position'] as num?)?.toInt() ?? 0,
      role: json['role']?.toString() ?? 'main_image',
      customLabel: json['custom_label']?.toString(),
      suggestedRole: json['suggested_role']?.toString(),
      roleMismatchNote: json['role_mismatch_note']?.toString(),
      originalUrl: json['original_url']?.toString() ?? '',
      thumbnailUrl: json['thumbnail_url']?.toString(),
      generatedUrl: json['generated_url']?.toString(),
      status: json['status']?.toString() ?? 'uploaded',
      errorMessage: json['error_message']?.toString(),
      customInstructions: json['custom_instructions']?.toString() ?? '',
      editParams: Map<String, dynamic>.from((json['edit_params'] as Map?) ?? {}),
      validationResult: json['validation_result'] is Map
          ? StudioValidationResult.fromJson(Map<String, dynamic>.from(json['validation_result'] as Map))
          : null,
      history: (json['history'] as List? ?? [])
          .map((e) => ImageHistoryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      historyIndex: (json['history_index'] as num?)?.toInt() ?? 0,
    );
  }
}

class VerifiedProductFacts {
  String? productName;
  String? category;
  double? lengthCm;
  double? widthCm;
  double? heightCm;
  double? weightGrams;
  String dimensionUnit;
  String? materialDetails;
  List<String> packageContents;
  List<String> usageInstructions;

  VerifiedProductFacts({
    this.productName,
    this.category,
    this.lengthCm,
    this.widthCm,
    this.heightCm,
    this.weightGrams,
    this.dimensionUnit = 'cm',
    this.materialDetails,
    this.packageContents = const [],
    this.usageInstructions = const [],
  });

  factory VerifiedProductFacts.fromJson(Map<String, dynamic> json) {
    return VerifiedProductFacts(
      productName: json['product_name']?.toString(),
      category: json['category']?.toString(),
      lengthCm: (json['length_cm'] as num?)?.toDouble(),
      widthCm: (json['width_cm'] as num?)?.toDouble(),
      heightCm: (json['height_cm'] as num?)?.toDouble(),
      weightGrams: (json['weight_grams'] as num?)?.toDouble(),
      dimensionUnit: json['dimension_unit']?.toString() ?? 'cm',
      materialDetails: json['material_details']?.toString(),
      packageContents: (json['package_contents'] as List? ?? []).map((e) => e.toString()).toList(),
      usageInstructions: (json['usage_instructions'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'product_name': productName,
        'category': category,
        'length_cm': lengthCm,
        'width_cm': widthCm,
        'height_cm': heightCm,
        'weight_grams': weightGrams,
        'dimension_unit': dimensionUnit,
        'material_details': materialDetails,
        'package_contents': packageContents,
        'usage_instructions': usageInstructions,
      };
}

class StudioProject {
  final String id;
  final String userId;
  final String marketplace;
  final String category;
  final String status;
  final Map<String, dynamic>? analysis;
  final VerifiedProductFacts verifiedFacts;
  final List<StudioImageCard> images;

  const StudioProject({
    required this.id,
    required this.userId,
    required this.marketplace,
    required this.category,
    required this.status,
    this.analysis,
    required this.verifiedFacts,
    required this.images,
  });

  factory StudioProject.fromJson(Map<String, dynamic> json) {
    return StudioProject(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? 'anonymous',
      marketplace: json['marketplace']?.toString() ?? 'amazon_india',
      category: json['category']?.toString() ?? 'handicrafts',
      status: json['status']?.toString() ?? 'draft',
      analysis: json['analysis'] is Map ? Map<String, dynamic>.from(json['analysis'] as Map) : null,
      verifiedFacts: json['verified_facts'] is Map
          ? VerifiedProductFacts.fromJson(Map<String, dynamic>.from(json['verified_facts'] as Map))
          : VerifiedProductFacts(),
      images: (json['images'] as List? ?? [])
          .map((e) => StudioImageCard.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}
