/// Models for HastKala Smart Product Image Capture & Workflow Engine.
library;

class CaptureGuidance {
  String angle;
  String positioning;
  String distance;
  String lighting;
  String background;
  String mustBeVisible;
  String avoid;
  String referenceExample;

  CaptureGuidance({
    required this.angle,
    required this.positioning,
    required this.distance,
    required this.lighting,
    required this.background,
    required this.mustBeVisible,
    required this.avoid,
    required this.referenceExample,
  });

  factory CaptureGuidance.fromJson(Map<String, dynamic> json) {
    return CaptureGuidance(
      angle: json['angle']?.toString() ?? '',
      positioning: json['positioning']?.toString() ?? '',
      distance: json['distance']?.toString() ?? '',
      lighting: json['lighting']?.toString() ?? '',
      background: json['background']?.toString() ?? '',
      mustBeVisible: json['must_be_visible']?.toString() ?? '',
      avoid: json['avoid']?.toString() ?? '',
      referenceExample: json['reference_example']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'angle': angle,
        'positioning': positioning,
        'distance': distance,
        'lighting': lighting,
        'background': background,
        'must_be_visible': mustBeVisible,
        'avoid': avoid,
        'reference_example': referenceExample,
      };
}

class QualityReport {
  final bool passed;
  final double blurScore;
  final double brightness;
  final int width;
  final int height;
  final List<String> issues;
  final List<String> recommendations;

  const QualityReport({
    required this.passed,
    required this.blurScore,
    required this.brightness,
    required this.width,
    required this.height,
    required this.issues,
    required this.recommendations,
  });

  factory QualityReport.fromJson(Map<String, dynamic> json) {
    return QualityReport(
      passed: json['passed'] == true,
      blurScore: (json['blur_score'] as num?)?.toDouble() ?? 0,
      brightness: (json['brightness'] as num?)?.toDouble() ?? 0,
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      issues: (json['issues'] as List? ?? []).map((e) => e.toString()).toList(),
      recommendations: (json['recommendations'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class WorkflowSlot {
  final String id;
  final String projectId;
  final int sequence;
  final String role;
  final String title;
  final CaptureGuidance captureInstructions;
  final List<String> marketplaceRestrictions;
  final bool required;
  final String? originalUrl;
  final String? processedUrl;
  final String? thumbnailUrl;
  final String status;
  final QualityReport? qualityReport;
  final Map<String, dynamic>? validationReport;
  final int historyIndex;
  final int historyLength;

  const WorkflowSlot({
    required this.id,
    required this.projectId,
    required this.sequence,
    required this.role,
    required this.title,
    required this.captureInstructions,
    required this.marketplaceRestrictions,
    required this.required,
    this.originalUrl,
    this.processedUrl,
    this.thumbnailUrl,
    required this.status,
    this.qualityReport,
    this.validationReport,
    required this.historyIndex,
    required this.historyLength,
  });

  String? get displayUrl => processedUrl ?? thumbnailUrl ?? originalUrl;

  factory WorkflowSlot.fromJson(Map<String, dynamic> json) {
    final hist = (json['history'] as List?) ?? [];
    return WorkflowSlot(
      id: json['id']?.toString() ?? '',
      projectId: json['project_id']?.toString() ?? '',
      sequence: (json['sequence'] as num?)?.toInt() ?? 0,
      role: json['role']?.toString() ?? 'alternate_angle',
      title: json['title']?.toString() ?? 'Product View',
      captureInstructions: CaptureGuidance.fromJson(
        Map<String, dynamic>.from((json['capture_instructions'] as Map?) ?? {}),
      ),
      marketplaceRestrictions: (json['marketplace_restrictions'] as List? ?? []).map((e) => e.toString()).toList(),
      required: json['required'] == true,
      originalUrl: json['original_url']?.toString(),
      processedUrl: json['processed_url']?.toString(),
      thumbnailUrl: json['thumbnail_url']?.toString(),
      status: json['status']?.toString() ?? 'pending_capture',
      qualityReport: json['quality_report'] is Map
          ? QualityReport.fromJson(Map<String, dynamic>.from(json['quality_report'] as Map))
          : null,
      validationReport: json['validation_report'] is Map
          ? Map<String, dynamic>.from(json['validation_report'] as Map)
          : null,
      historyIndex: (json['history_index'] as num?)?.toInt() ?? 0,
      historyLength: hist.length,
    );
  }
}

class WorkflowProject {
  final String id;
  final String productName;
  final String category;
  final String subcategory;
  final String marketplace;
  final String status;
  final List<WorkflowSlot> slots;

  const WorkflowProject({
    required this.id,
    required this.productName,
    required this.category,
    required this.subcategory,
    required this.marketplace,
    required this.status,
    required this.slots,
  });

  factory WorkflowProject.fromJson(Map<String, dynamic> json) {
    return WorkflowProject(
      id: json['id']?.toString() ?? '',
      productName: json['product_name']?.toString() ?? '',
      category: json['category']?.toString() ?? 'Home Decor',
      subcategory: json['subcategory']?.toString() ?? '',
      marketplace: json['marketplace']?.toString() ?? 'amazon_india',
      status: json['status']?.toString() ?? 'building',
      slots: (json['slots'] as List? ?? [])
          .map((e) => WorkflowSlot.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class WorkflowTemplateItem {
  final String id;
  final String name;
  final String category;
  final String marketplace;
  final bool isSystem;

  const WorkflowTemplateItem({
    required this.id,
    required this.name,
    required this.category,
    required this.marketplace,
    required this.isSystem,
  });

  factory WorkflowTemplateItem.fromJson(Map<String, dynamic> json) {
    return WorkflowTemplateItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      marketplace: json['marketplace']?.toString() ?? 'amazon_india',
      isSystem: json['is_system'] == true,
    );
  }
}
