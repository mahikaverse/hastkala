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
  final String? suggestedTitle;
  final CaptureGuidance captureInstructions;
  final List<String> marketplaceRestrictions;
  final bool required;
  final String? originalUrl;
  final String? processedUrl;
  final String? cutoutUrl;
  final String? thumbnailUrl;
  final String status;
  final QualityReport? qualityReport;
  final Map<String, dynamic>? validationReport;
  final Map<String, dynamic> editParams;
  final int historyIndex;
  final int historyLength;
  final String? updatedAt;

  const WorkflowSlot({
    required this.id,
    required this.projectId,
    required this.sequence,
    required this.role,
    required this.title,
    this.suggestedTitle,
    required this.captureInstructions,
    required this.marketplaceRestrictions,
    required this.required,
    this.originalUrl,
    this.processedUrl,
    this.cutoutUrl,
    this.thumbnailUrl,
    required this.status,
    this.qualityReport,
    this.validationReport,
    this.editParams = const {},
    required this.historyIndex,
    required this.historyLength,
    this.updatedAt,
  });

  String? get displayUrl => processedUrl ?? thumbnailUrl ?? originalUrl;

  String get cacheVersion =>
      '${historyIndex}_${historyLength}_${Uri.encodeComponent(updatedAt ?? '')}';

  factory WorkflowSlot.fromJson(Map<String, dynamic> json) {
    final hist = (json['history'] as List?) ?? [];
    return WorkflowSlot(
      id: json['id']?.toString() ?? '',
      projectId: json['project_id']?.toString() ?? '',
      sequence: (json['sequence'] as num?)?.toInt() ?? 0,
      role: json['role']?.toString() ?? 'alternate_angle',
      title: json['title']?.toString() ?? 'Product View',
      suggestedTitle: json['suggested_title']?.toString(),
      captureInstructions: CaptureGuidance.fromJson(
        Map<String, dynamic>.from((json['capture_instructions'] as Map?) ?? {}),
      ),
      marketplaceRestrictions: (json['marketplace_restrictions'] as List? ?? []).map((e) => e.toString()).toList(),
      required: json['required'] == true,
      originalUrl: json['original_url']?.toString(),
      processedUrl: json['processed_url']?.toString(),
      cutoutUrl: json['cutout_url']?.toString(),
      thumbnailUrl: json['thumbnail_url']?.toString(),
      status: json['status']?.toString() ?? 'pending_capture',
      qualityReport: json['quality_report'] is Map
          ? QualityReport.fromJson(Map<String, dynamic>.from(json['quality_report'] as Map))
          : null,
      validationReport: json['validation_report'] is Map
          ? Map<String, dynamic>.from(json['validation_report'] as Map)
          : null,
      editParams: json['edit_params'] is Map
          ? Map<String, dynamic>.from(json['edit_params'] as Map)
          : const {},
      historyIndex: (json['history_index'] as num?)?.toInt() ?? 0,
      historyLength: hist.length,
      updatedAt: json['updated_at']?.toString() ?? '',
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

class AIQualityIssue {
  final String id;
  final String slotId;
  final String slotTitle;
  final String? imageUrl;
  final String category;
  final String severity; // 'critical', 'warning', 'suggestion'
  final String problemEn;
  final String problemHi;
  final String spokenEn;
  final String spokenHi;
  final String recommendationEn;
  final String recommendationHi;
  final String? fixAction;
  final String? fixLabelEn;
  final String? fixLabelHi;

  const AIQualityIssue({
    required this.id,
    required this.slotId,
    required this.slotTitle,
    this.imageUrl,
    required this.category,
    required this.severity,
    required this.problemEn,
    required this.problemHi,
    required this.spokenEn,
    required this.spokenHi,
    required this.recommendationEn,
    required this.recommendationHi,
    this.fixAction,
    this.fixLabelEn,
    this.fixLabelHi,
  });

  factory AIQualityIssue.fromJson(Map<String, dynamic> json) {
    return AIQualityIssue(
      id: json['id']?.toString() ?? '',
      slotId: json['slot_id']?.toString() ?? '',
      slotTitle: json['slot_title']?.toString() ?? '',
      imageUrl: json['image_url']?.toString(),
      category: json['category']?.toString() ?? 'general',
      severity: json['severity']?.toString() ?? 'suggestion',
      problemEn: json['problem_en']?.toString() ?? '',
      problemHi: json['problem_hi']?.toString() ?? '',
      spokenEn: json['spoken_en']?.toString() ?? '',
      spokenHi: json['spoken_hi']?.toString() ?? '',
      recommendationEn: json['recommendation_en']?.toString() ?? '',
      recommendationHi: json['recommendation_hi']?.toString() ?? '',
      fixAction: json['fix_action']?.toString(),
      fixLabelEn: json['fix_label_en']?.toString(),
      fixLabelHi: json['fix_label_hi']?.toString(),
    );
  }
}

class AIQualityReview {
  final int totalImages;
  final int issueCount;
  final bool hasCritical;
  final String summaryHi;
  final String summaryEn;
  final List<AIQualityIssue> issues;

  const AIQualityReview({
    required this.totalImages,
    required this.issueCount,
    required this.hasCritical,
    required this.summaryHi,
    required this.summaryEn,
    required this.issues,
  });

  factory AIQualityReview.fromJson(Map<String, dynamic> json) {
    return AIQualityReview(
      totalImages: (json['total_images'] as num?)?.toInt() ?? 0,
      issueCount: (json['issue_count'] as num?)?.toInt() ?? 0,
      hasCritical: json['has_critical'] == true,
      summaryHi: json['summary_hi']?.toString() ?? '',
      summaryEn: json['summary_en']?.toString() ?? '',
      issues: (json['issues'] as List? ?? [])
          .map((e) => AIQualityIssue.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}
