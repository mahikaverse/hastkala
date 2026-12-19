class CircularMaterial {
  static const List<String> categories = [
    'Cotton Fabric',
    'Silk Fabric',
    'Denim',
    'Wool',
    'Synthetic Fabric',
    'Yarn / Thread',
    'Mixed Textile',
    'Other',
  ];

  static const List<String> units = [
    'kg',
    'grams',
    'metres',
    'pieces',
  ];

  static const List<String> conditions = [
    'Clean',
    'Slightly Dirty',
    'Mixed',
    'Damaged',
  ];

  static const List<String> colourTypes = [
    'Single Colour',
    'Multiple Colours / Mixed',
    'Pure White',
    'Natural / Unbleached',
    'Printed / Patterned',
    'Other',
    'Not Sure',
  ];

  static const List<String> colourOptions = [
    'White',
    'Black',
    'Red',
    'Blue',
    'Green',
    'Yellow',
    'Pink',
    'Orange',
    'Purple',
    'Brown',
    'Grey',
    'Beige',
    'Other',
  ];

  final String id;
  final String artisanId;
  final String materialCategory;
  final double quantity;
  final double originalQuantity;
  final String unit;
  final String condition;
  final String location;
  final String? description;
  final String? imageUrl;
  final List<String> imageUrls;
  final double availableQuantity;
  final String status;
  final bool isDemo;
  final double? latitude;
  final double? longitude;
  final String? pincode;
  final String? locality;
  final String? subLocality;
  final String? city;
  final String? state;
  final String? colourType;
  final List<String> colours;
  final String? dominantColour;
  final String? backgroundColour;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CircularMaterial({
    required this.id,
    required this.artisanId,
    required this.materialCategory,
    required this.quantity,
    double? originalQuantity,
    required this.unit,
    required this.condition,
    required this.location,
    this.description,
    this.imageUrl,
    this.imageUrls = const [],
    required this.availableQuantity,
    required this.status,
    this.isDemo = false,
    this.latitude,
    this.longitude,
    this.pincode,
    this.locality,
    this.subLocality,
    this.city,
    this.state,
    this.colourType,
    this.colours = const [],
    this.dominantColour,
    this.backgroundColour,
    this.createdAt,
    this.updatedAt,
  }) : originalQuantity = originalQuantity ?? quantity;

  factory CircularMaterial.fromJson(Map<String, dynamic> json) {
    final qty = (json['quantity'] as num?)?.toDouble() ?? 0.0;
    final orig = (json['original_quantity'] as num?)?.toDouble() ?? qty;
    final avail = (json['available_quantity'] as num?)?.toDouble() ?? orig;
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

    return CircularMaterial(
      id: (json['id'] ?? '').toString(),
      artisanId: (json['artisan_id'] ?? '').toString(),
      materialCategory: (json['material_category'] ?? '').toString(),
      quantity: qty,
      originalQuantity: orig,
      unit: (json['unit'] ?? 'kg').toString(),
      condition: (json['condition'] ?? 'Clean').toString(),
      location: (json['location'] ?? '').toString(),
      description:
          (rawDesc != null && rawDesc.trim().isNotEmpty) ? rawDesc.trim() : null,
      imageUrl: primaryImg ?? (rawUrls.isNotEmpty ? rawUrls.first : null),
      imageUrls: rawUrls,
      availableQuantity: avail,
      status: (json['status'] ?? 'available').toString(),
      isDemo: json['is_demo'] == true,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      pincode: json['pincode']?.toString(),
      locality: json['locality']?.toString(),
      subLocality: json['sub_locality']?.toString(),
      city: json['city']?.toString(),
      state: json['state']?.toString(),
      colourType: json['colour_type']?.toString(),
      colours: (json['colours'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .where((s) => s.trim().isNotEmpty)
          .toList(),
      dominantColour: json['dominant_colour']?.toString(),
      backgroundColour: json['background_colour']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  bool get hasColourInfo =>
      (colourType != null && colourType!.trim().isNotEmpty) ||
      colours.isNotEmpty ||
      (dominantColour != null && dominantColour!.trim().isNotEmpty);

  String get formattedColourSummary {
    if (!hasColourInfo) return '';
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

  List<String> get allImages {
    if (imageUrls.isNotEmpty) return imageUrls;
    if (imageUrl != null && imageUrl!.trim().isNotEmpty) return [imageUrl!];
    return const [];
  }

  String get formattedLocalityAndPin {
    final loc = (locality != null && locality!.trim().isNotEmpty)
        ? locality!.trim()
        : location;
    if (pincode != null && pincode!.trim().isNotEmpty) {
      return '$loc • PIN ${pincode!.trim()}';
    }
    return loc;
  }

  static String formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  String get formattedQuantity => '${formatNumber(quantity)} $unit';

  String get formattedOriginalQuantity => '${formatNumber(originalQuantity)} $unit';

  String get formattedAvailableQuantity =>
      '${formatNumber(availableQuantity)} $unit';

  bool get isListedForExchange =>
      status == 'available' || status == 'partially_available';

  bool get canDelete => status != 'reserved' && status != 'claimed';

  String get statusLabel {
    switch (status.toLowerCase()) {
      case 'available':
        return 'Available';
      case 'partially_available':
        return 'Partially Available';
      case 'fully_used':
        return 'Fully Used';
      case 'unavailable':
        return 'Unavailable';
      case 'reserved':
        return 'Reserved';
      case 'claimed':
        return 'Claimed';
      default:
        return status.isEmpty
            ? 'Available'
            : '${status[0].toUpperCase()}${status.substring(1)}';
    }
  }
}
