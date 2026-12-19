import 'circular_material.dart';
import 'exchange_models.dart';

class BuyerCategoryUnitBreakdown {
  final String materialCategory;
  final String unit;
  final double totalQuantity;
  final int listingCount;
  final int sellerCount;
  final Map<String, double> conditionBreakdown;
  final Map<String, double> colourTypeBreakdown;

  const BuyerCategoryUnitBreakdown({
    required this.materialCategory,
    required this.unit,
    required this.totalQuantity,
    required this.listingCount,
    required this.sellerCount,
    this.conditionBreakdown = const {},
    this.colourTypeBreakdown = const {},
  });

  factory BuyerCategoryUnitBreakdown.fromJson(Map<String, dynamic> json) {
    return BuyerCategoryUnitBreakdown(
      materialCategory: (json['material_category'] ?? '').toString(),
      unit: (json['unit'] ?? 'kg').toString(),
      totalQuantity: (json['total_quantity'] as num?)?.toDouble() ?? 0.0,
      listingCount: (json['listing_count'] as num?)?.toInt() ?? 0,
      sellerCount: (json['seller_count'] as num?)?.toInt() ?? 0,
      conditionBreakdown: _parseDoubleMap(json['condition_breakdown']),
      colourTypeBreakdown: _parseDoubleMap(json['colour_type_breakdown']),
    );
  }

  String get formattedTotal =>
      '${CircularMaterial.formatNumber(totalQuantity)} $unit';
}

class BuyerAreaGroupSummary {
  final String groupId;
  final String groupKey;
  final String locality;
  final String? pincode;
  final double? distanceKm;
  final int contributorCount;
  final int listingCount;
  final Map<String, double> totalsByUnit;
  final List<BuyerCategoryUnitBreakdown> categoryUnitBreakdown;
  final Map<String, Map<String, double>> conditionBreakdownByUnit;
  final Map<String, Map<String, double>> colourBreakdownByUnit;
  final bool isSaved;
  final bool isDemo;

  const BuyerAreaGroupSummary({
    required this.groupId,
    required this.groupKey,
    required this.locality,
    this.pincode,
    this.distanceKm,
    required this.contributorCount,
    required this.listingCount,
    this.totalsByUnit = const {},
    this.categoryUnitBreakdown = const [],
    this.conditionBreakdownByUnit = const {},
    this.colourBreakdownByUnit = const {},
    this.isSaved = false,
    this.isDemo = false,
  });

  factory BuyerAreaGroupSummary.fromJson(Map<String, dynamic> json) {
    return BuyerAreaGroupSummary(
      groupId: (json['group_id'] ?? '').toString(),
      groupKey: (json['group_key'] ?? '').toString(),
      locality: (json['locality'] ?? 'Location not specified').toString(),
      pincode: json['pincode']?.toString(),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      contributorCount: (json['contributor_count'] as num?)?.toInt() ?? 0,
      listingCount: (json['listing_count'] as num?)?.toInt() ?? 0,
      totalsByUnit: _parseDoubleMap(json['totals_by_unit']),
      categoryUnitBreakdown:
          (json['category_unit_breakdown'] as List<dynamic>? ?? [])
              .map(
                (e) => BuyerCategoryUnitBreakdown.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList(),
      conditionBreakdownByUnit:
          _parseNestedDoubleMap(json['condition_breakdown_by_unit']),
      colourBreakdownByUnit:
          _parseNestedDoubleMap(json['colour_breakdown_by_unit']),
      isSaved: json['is_saved'] == true,
      isDemo: json['is_demo'] == true,
    );
  }

  String get title =>
      pincode != null && pincode!.isNotEmpty ? '$locality – $pincode' : locality;

  String get formattedTotals => totalsByUnit.entries
      .map((e) => '${CircularMaterial.formatNumber(e.value)} ${e.key}')
      .join(' • ');
}

class BuyerDashboardSummary {
  final int availableGroupsCount;
  final int nearbyAreasCount;
  final Map<String, double> totalAvailableByUnit;
  final int activeNegotiationsCount;
  final int pendingRequestsCount;
  final int confirmedExchangesCount;
  final int cartItemsCount;

  const BuyerDashboardSummary({
    this.availableGroupsCount = 0,
    this.nearbyAreasCount = 0,
    this.totalAvailableByUnit = const {},
    this.activeNegotiationsCount = 0,
    this.pendingRequestsCount = 0,
    this.confirmedExchangesCount = 0,
    this.cartItemsCount = 0,
  });

  factory BuyerDashboardSummary.fromJson(Map<String, dynamic> json) {
    return BuyerDashboardSummary(
      availableGroupsCount:
          (json['available_groups_count'] as num?)?.toInt() ?? 0,
      nearbyAreasCount: (json['nearby_areas_count'] as num?)?.toInt() ?? 0,
      totalAvailableByUnit: _parseDoubleMap(json['total_available_by_unit']),
      activeNegotiationsCount:
          (json['active_negotiations_count'] as num?)?.toInt() ?? 0,
      pendingRequestsCount:
          (json['pending_requests_count'] as num?)?.toInt() ?? 0,
      confirmedExchangesCount:
          (json['confirmed_exchanges_count'] as num?)?.toInt() ?? 0,
      cartItemsCount: (json['cart_items_count'] as num?)?.toInt() ?? 0,
    );
  }

  String get formattedAvailableByUnit {
    if (totalAvailableByUnit.isEmpty) return '0';
    return totalAvailableByUnit.entries
        .map((e) => '${CircularMaterial.formatNumber(e.value)} ${e.key}')
        .join(' • ');
  }
}

class BuyerGroupsResult {
  final BuyerDashboardSummary dashboard;
  final List<BuyerAreaGroupSummary> groups;

  const BuyerGroupsResult({
    required this.dashboard,
    required this.groups,
  });
}

class BuyerAreaGroupDetail {
  final BuyerAreaGroupSummary group;
  final List<NearbyMaterial> materials;

  const BuyerAreaGroupDetail({
    required this.group,
    required this.materials,
  });
}

class SavedAreaGroup {
  final String id;
  final String groupKey;
  final String locality;
  final String? pincode;
  final String? materialCategory;

  const SavedAreaGroup({
    required this.id,
    required this.groupKey,
    required this.locality,
    this.pincode,
    this.materialCategory,
  });

  factory SavedAreaGroup.fromJson(Map<String, dynamic> json) {
    return SavedAreaGroup(
      id: (json['id'] ?? '').toString(),
      groupKey: (json['group_key'] ?? '').toString(),
      locality: (json['locality'] ?? '').toString(),
      pincode: json['pincode']?.toString(),
      materialCategory: json['material_category']?.toString(),
    );
  }

  String get title =>
      pincode != null && pincode!.isNotEmpty ? '$locality – $pincode' : locality;
}

class BulkCartItem {
  final String id;
  final String materialId;
  final String sellerId;
  final String sellerName;
  final String materialCategory;
  final double requestedQuantity;
  final double availableQuantity;
  final String unit;
  final String condition;
  final String? colourType;
  final List<String> colours;
  final String locality;
  final String? pincode;
  final String areaKey;
  final String? imageUrl;
  final bool availabilityChanged;
  final bool isValid;

  const BulkCartItem({
    required this.id,
    required this.materialId,
    required this.sellerId,
    required this.sellerName,
    required this.materialCategory,
    required this.requestedQuantity,
    required this.availableQuantity,
    required this.unit,
    required this.condition,
    this.colourType,
    this.colours = const [],
    required this.locality,
    this.pincode,
    required this.areaKey,
    this.imageUrl,
    this.availabilityChanged = false,
    this.isValid = true,
  });

  factory BulkCartItem.fromJson(Map<String, dynamic> json) {
    return BulkCartItem(
      id: (json['id'] ?? '').toString(),
      materialId: (json['material_id'] ?? '').toString(),
      sellerId: (json['seller_id'] ?? '').toString(),
      sellerName: (json['seller_name'] ?? 'Artisan').toString(),
      materialCategory: (json['material_category'] ?? '').toString(),
      requestedQuantity:
          (json['requested_quantity'] as num?)?.toDouble() ?? 0.0,
      availableQuantity:
          (json['available_quantity'] as num?)?.toDouble() ?? 0.0,
      unit: (json['unit'] ?? 'kg').toString(),
      condition: (json['condition'] ?? 'Clean').toString(),
      colourType: json['colour_type']?.toString(),
      colours: (json['colours'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      locality: (json['locality'] ?? '').toString(),
      pincode: json['pincode']?.toString(),
      areaKey: (json['area_key'] ?? '').toString(),
      imageUrl: json['image_url']?.toString(),
      availabilityChanged: json['availability_changed'] == true,
      isValid: json['is_valid'] != false,
    );
  }

  String get formattedRequested =>
      '${CircularMaterial.formatNumber(requestedQuantity)} $unit';
  String get formattedAvailable =>
      '${CircularMaterial.formatNumber(availableQuantity)} $unit';
}

class BulkCartAreaGroup {
  final String areaKey;
  final String locality;
  final String? pincode;
  final String materialCategory;
  final String unit;
  final double combinedSelectedQuantity;
  final int sellerCount;
  final List<BulkCartItem> items;

  const BulkCartAreaGroup({
    required this.areaKey,
    required this.locality,
    this.pincode,
    required this.materialCategory,
    required this.unit,
    required this.combinedSelectedQuantity,
    required this.sellerCount,
    required this.items,
  });

  factory BulkCartAreaGroup.fromJson(Map<String, dynamic> json) {
    return BulkCartAreaGroup(
      areaKey: (json['area_key'] ?? '').toString(),
      locality: (json['locality'] ?? '').toString(),
      pincode: json['pincode']?.toString(),
      materialCategory: (json['material_category'] ?? '').toString(),
      unit: (json['unit'] ?? 'kg').toString(),
      combinedSelectedQuantity:
          (json['combined_selected_quantity'] as num?)?.toDouble() ?? 0.0,
      sellerCount: (json['seller_count'] as num?)?.toInt() ?? 0,
      items: (json['items'] as List<dynamic>? ?? [])
          .map((e) => BulkCartItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  String get header =>
      '${materialCategory.toUpperCase()} – ${locality.toUpperCase()}${pincode != null && pincode!.isNotEmpty ? ' ($pincode)' : ''}';

  String get formattedCombined =>
      '${CircularMaterial.formatNumber(combinedSelectedQuantity)} $unit';
}

class BulkCartData {
  final List<BulkCartItem> items;
  final List<BulkCartAreaGroup> groups;
  final Map<String, double> totalsByUnit;
  final int totalItems;

  const BulkCartData({
    this.items = const [],
    this.groups = const [],
    this.totalsByUnit = const {},
    this.totalItems = 0,
  });

  factory BulkCartData.fromJson(Map<String, dynamic> json) {
    return BulkCartData(
      items: (json['items'] as List<dynamic>? ?? [])
          .map((e) => BulkCartItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      groups: (json['groups'] as List<dynamic>? ?? [])
          .map((e) => BulkCartAreaGroup.fromJson(e as Map<String, dynamic>))
          .toList(),
      totalsByUnit: _parseDoubleMap(json['totals_by_unit']),
      totalItems: (json['total_items'] as num?)?.toInt() ?? 0,
    );
  }
}

class BulkRequestItem {
  final String id;
  final String sellerId;
  final String sellerName;
  final String materialId;
  final String materialCategory;
  final String locality;
  final String? pincode;
  final String? requestId;
  final String? exchangeId;
  final double requestedQuantity;
  final double acceptedQuantity;
  final String unit;
  final String negotiationStatus;

  const BulkRequestItem({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    required this.materialId,
    required this.materialCategory,
    required this.locality,
    this.pincode,
    this.requestId,
    this.exchangeId,
    required this.requestedQuantity,
    this.acceptedQuantity = 0,
    required this.unit,
    required this.negotiationStatus,
  });

  factory BulkRequestItem.fromJson(Map<String, dynamic> json) {
    return BulkRequestItem(
      id: (json['id'] ?? '').toString(),
      sellerId: (json['seller_id'] ?? '').toString(),
      sellerName: (json['seller_name'] ?? 'Artisan').toString(),
      materialId: (json['material_id'] ?? '').toString(),
      materialCategory: (json['material_category'] ?? '').toString(),
      locality: (json['locality'] ?? '').toString(),
      pincode: json['pincode']?.toString(),
      requestId: json['request_id']?.toString(),
      exchangeId: json['exchange_id']?.toString(),
      requestedQuantity:
          (json['requested_quantity'] as num?)?.toDouble() ?? 0.0,
      acceptedQuantity: (json['accepted_quantity'] as num?)?.toDouble() ?? 0.0,
      unit: (json['unit'] ?? 'kg').toString(),
      negotiationStatus: (json['negotiation_status'] ?? 'pending').toString(),
    );
  }
}

class BulkSourcingRequest {
  final String id;
  final String referenceCode;
  final String materialCategory;
  final double requiredQuantity;
  final String unit;
  final String? locality;
  final String? pincode;
  final double totalRequestedQuantity;
  final double totalAcceptedQuantity;
  final double pendingQuantity;
  final double rejectedQuantity;
  final double remainingQuantity;
  final int sellersContactedCount;
  final String status;
  final List<BulkRequestItem> items;
  final DateTime? createdAt;

  const BulkSourcingRequest({
    required this.id,
    required this.referenceCode,
    required this.materialCategory,
    required this.requiredQuantity,
    required this.unit,
    this.locality,
    this.pincode,
    this.totalRequestedQuantity = 0,
    this.totalAcceptedQuantity = 0,
    this.pendingQuantity = 0,
    this.rejectedQuantity = 0,
    this.remainingQuantity = 0,
    this.sellersContactedCount = 0,
    required this.status,
    this.items = const [],
    this.createdAt,
  });

  factory BulkSourcingRequest.fromJson(Map<String, dynamic> json) {
    return BulkSourcingRequest(
      id: (json['id'] ?? '').toString(),
      referenceCode: (json['reference_code'] ?? '').toString(),
      materialCategory: (json['material_category'] ?? '').toString(),
      requiredQuantity: (json['required_quantity'] as num?)?.toDouble() ?? 0.0,
      unit: (json['unit'] ?? 'kg').toString(),
      locality: json['locality']?.toString(),
      pincode: json['pincode']?.toString(),
      totalRequestedQuantity:
          (json['total_requested_quantity'] as num?)?.toDouble() ?? 0.0,
      totalAcceptedQuantity:
          (json['total_accepted_quantity'] as num?)?.toDouble() ?? 0.0,
      pendingQuantity: (json['pending_quantity'] as num?)?.toDouble() ?? 0.0,
      rejectedQuantity: (json['rejected_quantity'] as num?)?.toDouble() ?? 0.0,
      remainingQuantity:
          (json['remaining_quantity'] as num?)?.toDouble() ?? 0.0,
      sellersContactedCount:
          (json['sellers_contacted_count'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? 'open').toString(),
      items: (json['items'] as List<dynamic>? ?? [])
          .map((e) => BulkRequestItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class BuyerNegotiationMessage {
  final String senderRole;
  final String text;
  final double? quantity;
  final double? price;
  final DateTime? timestamp;

  const BuyerNegotiationMessage({
    required this.senderRole,
    required this.text,
    this.quantity,
    this.price,
    this.timestamp,
  });

  factory BuyerNegotiationMessage.fromJson(Map<String, dynamic> json) {
    return BuyerNegotiationMessage(
      senderRole: (json['sender_role'] ?? 'buyer').toString(),
      text: (json['text'] ?? '').toString(),
      quantity: (json['quantity'] as num?)?.toDouble(),
      price: (json['price'] as num?)?.toDouble(),
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString())
          : null,
    );
  }
}

class BuyerNegotiation {
  final String id;
  final String sellerName;
  final String buyerName;
  final String materialId;
  final String materialCategory;
  final double availableQuantity;
  final String unit;
  final String condition;
  final String? colourType;
  final List<String> colours;
  final String? imageUrl;
  final String generalLocation;
  final String? exchangeId;
  final double requestedQuantity;
  final double? proposedPrice;
  final double? counterQuantity;
  final double? counterPrice;
  final String status;
  final bool isBuyer;
  final bool isDemo;
  final List<BuyerNegotiationMessage> messages;

  const BuyerNegotiation({
    required this.id,
    required this.sellerName,
    required this.buyerName,
    required this.materialId,
    required this.materialCategory,
    required this.availableQuantity,
    required this.unit,
    required this.condition,
    this.colourType,
    this.colours = const [],
    this.imageUrl,
    required this.generalLocation,
    this.exchangeId,
    required this.requestedQuantity,
    this.proposedPrice,
    this.counterQuantity,
    this.counterPrice,
    required this.status,
    required this.isBuyer,
    this.isDemo = false,
    this.messages = const [],
  });

  factory BuyerNegotiation.fromJson(Map<String, dynamic> json) {
    return BuyerNegotiation(
      id: (json['id'] ?? '').toString(),
      sellerName: (json['seller_name'] ?? 'Artisan').toString(),
      buyerName: (json['buyer_name'] ?? 'Buyer').toString(),
      materialId: (json['material_id'] ?? '').toString(),
      materialCategory: (json['material_category'] ?? '').toString(),
      availableQuantity:
          (json['available_quantity'] as num?)?.toDouble() ?? 0.0,
      unit: (json['unit'] ?? 'kg').toString(),
      condition: (json['condition'] ?? 'Clean').toString(),
      colourType: json['colour_type']?.toString(),
      colours: (json['colours'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      imageUrl: json['image_url']?.toString(),
      generalLocation: (json['general_location'] ?? '').toString(),
      exchangeId: json['exchange_id']?.toString(),
      requestedQuantity:
          (json['requested_quantity'] as num?)?.toDouble() ?? 0.0,
      proposedPrice: (json['proposed_price'] as num?)?.toDouble(),
      counterQuantity: (json['counter_quantity'] as num?)?.toDouble(),
      counterPrice: (json['counter_price'] as num?)?.toDouble(),
      status: (json['status'] ?? 'open').toString(),
      isBuyer: json['is_buyer'] != false,
      isDemo: json['is_demo'] == true,
      messages: (json['messages'] as List<dynamic>? ?? [])
          .map(
            (e) => BuyerNegotiationMessage.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

Map<String, double> _parseDoubleMap(dynamic raw) {
  if (raw is! Map) return const {};
  return raw.map(
    (k, v) => MapEntry(k.toString(), (v as num?)?.toDouble() ?? 0.0),
  );
}

Map<String, Map<String, double>> _parseNestedDoubleMap(dynamic raw) {
  if (raw is! Map) return const {};
  return raw.map(
    (k, v) => MapEntry(k.toString(), _parseDoubleMap(v)),
  );
}
