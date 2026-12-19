import 'circular_material.dart';

class PoolContributor {
  final String contributorLabel;
  final double availableQuantity;
  final String unit;
  final String condition;
  final String generalLocation;
  final String? colourType;
  final List<String> colours;
  final String? dominantColour;
  final String? backgroundColour;
  final DateTime? updatedAt;

  const PoolContributor({
    required this.contributorLabel,
    required this.availableQuantity,
    required this.unit,
    required this.condition,
    required this.generalLocation,
    this.colourType,
    this.colours = const [],
    this.dominantColour,
    this.backgroundColour,
    this.updatedAt,
  });

  factory PoolContributor.fromJson(Map<String, dynamic> json) {
    return PoolContributor(
      contributorLabel: (json['contributor_label'] ?? 'Artisan').toString(),
      availableQuantity: (json['available_quantity'] as num?)?.toDouble() ?? 0.0,
      unit: (json['unit'] ?? 'kg').toString(),
      condition: (json['condition'] ?? 'Clean').toString(),
      generalLocation: (json['general_location'] ?? '').toString(),
      colourType: json['colour_type']?.toString(),
      colours: (json['colours'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .where((s) => s.trim().isNotEmpty)
          .toList(),
      dominantColour: json['dominant_colour']?.toString(),
      backgroundColour: json['background_colour']?.toString(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  String get formattedQuantity =>
      '${CircularMaterial.formatNumber(availableQuantity)} $unit';
}

class MaterialPool {
  final String poolId;
  final String materialCategory;
  final String area;
  final String condition;
  final String unit;
  final String? colourType;
  final List<String> colours;
  final String? dominantColour;
  final double totalAvailableQuantity;
  final int contributorCount;
  final int listingCount;
  final Map<String, int> conditionDistribution;
  final DateTime? lastUpdatedAt;
  final List<PoolContributor> contributorsPreview;
  final bool isDemo;
  final String aggregationNote;

  const MaterialPool({
    required this.poolId,
    required this.materialCategory,
    required this.area,
    required this.condition,
    required this.unit,
    this.colourType,
    this.colours = const [],
    this.dominantColour,
    required this.totalAvailableQuantity,
    required this.contributorCount,
    required this.listingCount,
    required this.conditionDistribution,
    this.lastUpdatedAt,
    this.contributorsPreview = const [],
    this.isDemo = false,
    this.aggregationNote =
        'Digital Pool — materials remain with their respective artisans.',
  });

  factory MaterialPool.fromJson(Map<String, dynamic> json) {
    final distRaw = (json['condition_distribution'] as Map<String, dynamic>?) ?? {};
    final dist = distRaw.map(
      (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
    );
    final previewRaw = (json['contributors_preview'] as List<dynamic>?) ?? [];
    final preview = previewRaw
        .map((e) => PoolContributor.fromJson(e as Map<String, dynamic>))
        .toList();

    return MaterialPool(
      poolId: (json['pool_id'] ?? '').toString(),
      materialCategory: (json['material_category'] ?? '').toString(),
      area: (json['area'] ?? 'Location not specified').toString(),
      condition: (json['condition'] ?? 'Clean').toString(),
      unit: (json['unit'] ?? 'kg').toString(),
      colourType: json['colour_type']?.toString(),
      colours: (json['colours'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .where((s) => s.trim().isNotEmpty)
          .toList(),
      dominantColour: json['dominant_colour']?.toString(),
      totalAvailableQuantity:
          (json['total_available_quantity'] as num?)?.toDouble() ?? 0.0,
      contributorCount: (json['contributor_count'] as num?)?.toInt() ?? 0,
      listingCount: (json['listing_count'] as num?)?.toInt() ?? 0,
      conditionDistribution: dist,
      lastUpdatedAt: json['last_updated_at'] != null
          ? DateTime.tryParse(json['last_updated_at'].toString())
          : null,
      contributorsPreview: preview,
      isDemo: json['is_demo'] == true,
      aggregationNote: (json['aggregation_note'] ??
              'Digital Pool — materials remain with their respective artisans.')
          .toString(),
    );
  }

  String get formattedTotalQuantity =>
      '${CircularMaterial.formatNumber(totalAvailableQuantity)} $unit';

  String get formattedColourSummary {
    if (colourType == 'Pure White') return 'Pure White';
    if (colours.isNotEmpty) {
      return '${colourType ?? 'Colour'}: ${colours.join(', ')}';
    }
    if (dominantColour != null && dominantColour!.isNotEmpty) {
      return '${colourType ?? 'Colour'}: $dominantColour';
    }
    return colourType ?? '';
  }

  String get title => '$materialCategory – $area';
}

class MaterialPoolDetail {
  final MaterialPool pool;
  final List<PoolContributor> contributors;

  const MaterialPoolDetail({
    required this.pool,
    required this.contributors,
  });

  factory MaterialPoolDetail.fromJson(Map<String, dynamic> json) {
    final pool = MaterialPool.fromJson(json['pool'] as Map<String, dynamic>);
    final list = (json['contributors'] as List<dynamic>? ?? [])
        .map((e) => PoolContributor.fromJson(e as Map<String, dynamic>))
        .toList();
    return MaterialPoolDetail(pool: pool, contributors: list);
  }
}
