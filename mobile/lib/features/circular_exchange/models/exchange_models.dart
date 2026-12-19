import 'circular_material.dart';

class NearbyMaterial {
  final String id;
  final String materialCategory;
  final double originalQuantity;
  final double availableQuantity;
  final String unit;
  final String condition;
  final String generalLocation;
  final String locality;
  final String? subLocality;
  final String? pincode;
  final String? city;
  final String? state;
  final double? distanceKm;
  final String? colourType;
  final List<String> colours;
  final String? dominantColour;
  final String? backgroundColour;
  final String? description;
  final String? imageUrl;
  final List<String> imageUrls;
  final String status;
  final bool isDemo;
  final String contributorName;
  final String declarationNote;
  final DateTime? createdAt;

  const NearbyMaterial({
    required this.id,
    required this.materialCategory,
    required this.originalQuantity,
    required this.availableQuantity,
    required this.unit,
    required this.condition,
    required this.generalLocation,
    this.locality = '',
    this.subLocality,
    this.pincode,
    this.city,
    this.state,
    this.distanceKm,
    this.colourType,
    this.colours = const [],
    this.dominantColour,
    this.backgroundColour,
    this.description,
    this.imageUrl,
    this.imageUrls = const [],
    required this.status,
    this.isDemo = false,
    required this.contributorName,
    this.declarationNote =
        'Material condition and quantity are declared by the artisan and are not independently certified by HastKala.',
    this.createdAt,
  });

  factory NearbyMaterial.fromJson(Map<String, dynamic> json) {
    final rawDesc = json['description'] as String?;
    final rawImg = json['image_url'] as String?;
    final rawUrls = (json['image_urls'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .where((s) => s.trim().isNotEmpty)
        .toList();
    final primaryImg =
        (rawImg != null && rawImg.trim().isNotEmpty) ? rawImg.trim() : null;
    if (primaryImg != null && !rawUrls.contains(primaryImg)) {
      rawUrls.insert(0, primaryImg);
    }

    return NearbyMaterial(
      id: (json['id'] ?? '').toString(),
      materialCategory: (json['material_category'] ?? '').toString(),
      originalQuantity: (json['original_quantity'] as num?)?.toDouble() ?? 0.0,
      availableQuantity:
          (json['available_quantity'] as num?)?.toDouble() ?? 0.0,
      unit: (json['unit'] ?? 'kg').toString(),
      condition: (json['condition'] ?? 'Clean').toString(),
      generalLocation: (json['general_location'] ?? '').toString(),
      locality: (json['locality'] ?? '').toString(),
      subLocality: json['sub_locality']?.toString(),
      pincode: json['pincode']?.toString(),
      city: json['city']?.toString(),
      state: json['state']?.toString(),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      colourType: json['colour_type']?.toString(),
      colours: (json['colours'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .where((s) => s.trim().isNotEmpty)
          .toList(),
      dominantColour: json['dominant_colour']?.toString(),
      backgroundColour: json['background_colour']?.toString(),
      description:
          (rawDesc != null && rawDesc.trim().isNotEmpty) ? rawDesc.trim() : null,
      imageUrl: primaryImg ?? (rawUrls.isNotEmpty ? rawUrls.first : null),
      imageUrls: rawUrls,
      status: (json['status'] ?? 'available').toString(),
      isDemo: json['is_demo'] == true,
      contributorName: (json['contributor_name'] ?? 'Fellow Artisan').toString(),
      declarationNote: (json['declaration_note'] ??
              'Material condition and quantity are declared by the artisan and are not independently certified by HastKala.')
          .toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  String get formattedAvailable =>
      '${CircularMaterial.formatNumber(availableQuantity)} $unit';
  String get formattedOriginal =>
      '${CircularMaterial.formatNumber(originalQuantity)} $unit';
  String get formattedDistance =>
      distanceKm != null ? '${distanceKm!.toStringAsFixed(1)} km away' : '';

  String get formattedColourSummary {
    if (colourType == 'Pure White') return 'Pure White';
    if (colourType == 'Printed / Patterned') {
      final bg = backgroundColour ?? dominantColour;
      final extras = colours.where((c) => c != bg).toList();
      if (bg != null && extras.isNotEmpty) {
        return 'Printed ($bg base + ${extras.join(', ')})';
      }
      if (bg != null) return 'Printed ($bg base)';
    }
    if (colours.isNotEmpty) {
      return '${colourType ?? 'Colour'}: ${colours.join(', ')}';
    }
    if (dominantColour != null && dominantColour!.isNotEmpty) {
      return '${colourType ?? 'Colour'}: $dominantColour';
    }
    return colourType ?? '';
  }
}

class NearbyLocalityGroup {
  final String groupKey;
  final String locality;
  final String? pincode;
  final double? distanceKm;
  final Map<String, double> totalsByUnit;
  final int contributorCount;
  final int listingCount;
  final Map<String, int> categoryBreakdown;
  final List<NearbyMaterial> materials;

  const NearbyLocalityGroup({
    required this.groupKey,
    required this.locality,
    this.pincode,
    this.distanceKm,
    required this.totalsByUnit,
    required this.contributorCount,
    required this.listingCount,
    required this.categoryBreakdown,
    required this.materials,
  });

  factory NearbyLocalityGroup.fromJson(Map<String, dynamic> json) {
    final totalsRaw = (json['totals_by_unit'] as Map<String, dynamic>?) ?? {};
    final catsRaw = (json['category_breakdown'] as Map<String, dynamic>?) ?? {};
    return NearbyLocalityGroup(
      groupKey: (json['group_key'] ?? '').toString(),
      locality: (json['locality'] ?? '').toString(),
      pincode: json['pincode']?.toString(),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      totalsByUnit: totalsRaw.map((k, v) => MapEntry(k, (v as num).toDouble())),
      contributorCount: (json['contributor_count'] as num?)?.toInt() ?? 0,
      listingCount: (json['listing_count'] as num?)?.toInt() ?? 0,
      categoryBreakdown: catsRaw.map((k, v) => MapEntry(k, (v as num).toInt())),
      materials: (json['materials'] as List<dynamic>? ?? [])
          .map((e) => NearbyMaterial.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  String get title {
    final pinText = (pincode != null && pincode!.trim().isNotEmpty)
        ? 'PIN ${pincode!.trim()}'
        : 'PIN code unavailable';
    return '$locality – $pinText';
  }

  String get formattedTotalsByUnit {
    if (totalsByUnit.isEmpty) return '0';
    return totalsByUnit.entries
        .map((e) => '${CircularMaterial.formatNumber(e.value)} ${e.key}')
        .join(' • ');
  }
}

class NearbyMaterialsResult {
  final List<NearbyMaterial> materials;
  final List<NearbyLocalityGroup> groups;
  final int total;
  final bool hasMore;

  const NearbyMaterialsResult({
    required this.materials,
    required this.groups,
    required this.total,
    this.hasMore = false,
  });
}

class ExchangeRequest {
  final String id;
  final String materialId;
  final String materialCategory;
  final String generalLocation;
  final String? colourType;
  final List<String> colours;
  final String? dominantColour;
  final String? backgroundColour;
  final String providerId;
  final String requesterId;
  final String providerName;
  final String requesterName;
  final double requestedQuantity;
  final String unit;
  final String? message;
  final String status;
  final bool isDemo;
  final String? exchangeId;
  final DateTime? createdAt;

  const ExchangeRequest({
    required this.id,
    required this.materialId,
    required this.materialCategory,
    required this.generalLocation,
    this.colourType,
    this.colours = const [],
    this.dominantColour,
    this.backgroundColour,
    required this.providerId,
    required this.requesterId,
    required this.providerName,
    required this.requesterName,
    required this.requestedQuantity,
    required this.unit,
    this.message,
    required this.status,
    this.isDemo = false,
    this.exchangeId,
    this.createdAt,
  });

  factory ExchangeRequest.fromJson(Map<String, dynamic> json) {
    final rawMsg = json['message'] as String?;
    return ExchangeRequest(
      id: (json['id'] ?? '').toString(),
      materialId: (json['material_id'] ?? '').toString(),
      materialCategory: (json['material_category'] ?? '').toString(),
      generalLocation: (json['general_location'] ?? '').toString(),
      colourType: json['colour_type']?.toString(),
      colours: (json['colours'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .where((s) => s.trim().isNotEmpty)
          .toList(),
      dominantColour: json['dominant_colour']?.toString(),
      backgroundColour: json['background_colour']?.toString(),
      providerId: (json['provider_id'] ?? '').toString(),
      requesterId: (json['requester_id'] ?? '').toString(),
      providerName: (json['provider_name'] ?? 'Artisan').toString(),
      requesterName: (json['requester_name'] ?? 'Artisan').toString(),
      requestedQuantity:
          (json['requested_quantity'] as num?)?.toDouble() ?? 0.0,
      unit: (json['unit'] ?? 'kg').toString(),
      message: (rawMsg != null && rawMsg.trim().isNotEmpty) ? rawMsg.trim() : null,
      status: (json['status'] ?? 'pending').toString(),
      isDemo: json['is_demo'] == true,
      exchangeId: json['exchange_id']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  String get formattedQuantity =>
      '${CircularMaterial.formatNumber(requestedQuantity)} $unit';

  String get statusLabel =>
      status.isEmpty ? 'Pending' : '${status[0].toUpperCase()}${status.substring(1)}';
}

class ExchangeTimelineEvent {
  final String status;
  final String label;
  final String actorRole;
  final String? note;
  final DateTime? timestamp;

  const ExchangeTimelineEvent({
    required this.status,
    required this.label,
    required this.actorRole,
    this.note,
    this.timestamp,
  });

  factory ExchangeTimelineEvent.fromJson(Map<String, dynamic> json) {
    return ExchangeTimelineEvent(
      status: (json['status'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      actorRole: (json['actor_role'] ?? '').toString(),
      note: json['note']?.toString(),
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString())
          : null,
    );
  }
}

class MaterialExchange {
  final String id;
  final String requestId;
  final String materialId;
  final String materialCategory;
  final double agreedQuantity;
  final String unit;
  final String generalLocation;
  final String providerName;
  final String requesterName;
  final String otherArtisanName;
  final String userRole;
  final String status;
  final String statusLabel;
  final bool providerConfirmedHandover;
  final bool requesterConfirmedReceipt;
  final String? handoverNote;
  final String? issueDescription;
  final List<ExchangeTimelineEvent> timeline;
  final bool isDemo;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const MaterialExchange({
    required this.id,
    required this.requestId,
    required this.materialId,
    required this.materialCategory,
    required this.agreedQuantity,
    required this.unit,
    required this.generalLocation,
    required this.providerName,
    required this.requesterName,
    required this.otherArtisanName,
    required this.userRole,
    required this.status,
    required this.statusLabel,
    required this.providerConfirmedHandover,
    required this.requesterConfirmedReceipt,
    this.handoverNote,
    this.issueDescription,
    required this.timeline,
    this.isDemo = false,
    this.createdAt,
    this.updatedAt,
  });

  factory MaterialExchange.fromJson(Map<String, dynamic> json) {
    final tlRaw = (json['timeline'] as List<dynamic>? ?? []);
    return MaterialExchange(
      id: (json['id'] ?? '').toString(),
      requestId: (json['request_id'] ?? '').toString(),
      materialId: (json['material_id'] ?? '').toString(),
      materialCategory: (json['material_category'] ?? '').toString(),
      agreedQuantity: (json['agreed_quantity'] as num?)?.toDouble() ?? 0.0,
      unit: (json['unit'] ?? 'kg').toString(),
      generalLocation: (json['general_location'] ?? '').toString(),
      providerName: (json['provider_name'] ?? 'Artisan').toString(),
      requesterName: (json['requester_name'] ?? 'Artisan').toString(),
      otherArtisanName: (json['other_artisan_name'] ?? 'Artisan').toString(),
      userRole: (json['user_role'] ?? 'provider').toString(),
      status: (json['status'] ?? 'request_accepted').toString(),
      statusLabel: (json['status_label'] ?? 'Request Accepted').toString(),
      providerConfirmedHandover: json['provider_confirmed_handover'] == true,
      requesterConfirmedReceipt: json['requester_confirmed_receipt'] == true,
      handoverNote: json['handover_note']?.toString(),
      issueDescription: json['issue_description']?.toString(),
      timeline: tlRaw
          .map((e) => ExchangeTimelineEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
      isDemo: json['is_demo'] == true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  String get formattedQuantity =>
      '${CircularMaterial.formatNumber(agreedQuantity)} $unit';

  bool get isProvider => userRole == 'provider';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';
  bool get isActive => !isCompleted && !isCancelled;
}

class UnitQuantityTotal {
  final String unit;
  final double totalQuantity;

  const UnitQuantityTotal({required this.unit, required this.totalQuantity});

  factory UnitQuantityTotal.fromJson(Map<String, dynamic> json) {
    return UnitQuantityTotal(
      unit: (json['unit'] ?? '').toString(),
      totalQuantity: (json['total_quantity'] as num?)?.toDouble() ?? 0.0,
    );
  }

  String get formatted => '${CircularMaterial.formatNumber(totalQuantity)} $unit';
}

class CategoryImpactItem {
  final String materialCategory;
  final String unit;
  final double totalQuantity;
  final int exchangeCount;

  const CategoryImpactItem({
    required this.materialCategory,
    required this.unit,
    required this.totalQuantity,
    required this.exchangeCount,
  });

  factory CategoryImpactItem.fromJson(Map<String, dynamic> json) {
    return CategoryImpactItem(
      materialCategory: (json['material_category'] ?? '').toString(),
      unit: (json['unit'] ?? '').toString(),
      totalQuantity: (json['total_quantity'] as num?)?.toDouble() ?? 0.0,
      exchangeCount: (json['exchange_count'] as num?)?.toInt() ?? 0,
    );
  }

  String get formatted => '${CircularMaterial.formatNumber(totalQuantity)} $unit';
}

class MonthlyImpactItem {
  final String month;
  final String unit;
  final double totalQuantity;
  final int exchangeCount;

  const MonthlyImpactItem({
    required this.month,
    required this.unit,
    required this.totalQuantity,
    required this.exchangeCount,
  });

  factory MonthlyImpactItem.fromJson(Map<String, dynamic> json) {
    return MonthlyImpactItem(
      month: (json['month'] ?? '').toString(),
      unit: (json['unit'] ?? '').toString(),
      totalQuantity: (json['total_quantity'] as num?)?.toDouble() ?? 0.0,
      exchangeCount: (json['exchange_count'] as num?)?.toInt() ?? 0,
    );
  }

  String get formatted => '${CircularMaterial.formatNumber(totalQuantity)} $unit';
}

class ArtisanImpact {
  final int completedExchanges;
  final List<UnitQuantityTotal> materialsReused;
  final List<UnitQuantityTotal> materialsShared;
  final List<UnitQuantityTotal> materialsReceived;
  final List<CategoryImpactItem> categories;
  final bool hasDemoData;
  final String methodologyNote;

  const ArtisanImpact({
    required this.completedExchanges,
    required this.materialsReused,
    required this.materialsShared,
    required this.materialsReceived,
    required this.categories,
    this.hasDemoData = false,
    required this.methodologyNote,
  });

  factory ArtisanImpact.fromJson(Map<String, dynamic> json) {
    List<UnitQuantityTotal> parseUnits(String key) {
      return (json[key] as List<dynamic>? ?? [])
          .map((e) => UnitQuantityTotal.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    return ArtisanImpact(
      completedExchanges: (json['completed_exchanges'] as num?)?.toInt() ?? 0,
      materialsReused: parseUnits('materials_reused'),
      materialsShared: parseUnits('materials_shared'),
      materialsReceived: parseUnits('materials_received'),
      categories: (json['categories'] as List<dynamic>? ?? [])
          .map((e) => CategoryImpactItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasDemoData: json['has_demo_data'] == true,
      methodologyNote: (json['methodology_note'] ?? '').toString(),
    );
  }

  static String formatUnitTotals(List<UnitQuantityTotal> totals) {
    if (totals.isEmpty) return '0';
    return totals.map((t) => t.formatted).join(' • ');
  }
}
