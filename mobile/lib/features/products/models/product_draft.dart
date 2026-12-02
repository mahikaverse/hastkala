class ProductDraft {
  String? imagePath;
  List<String> additionalImages;
  bool useEnhanced;
  String voiceTranscript;
  String voiceLanguage;
  String? productType; // 'Handmade' or 'Ready-made'

  // Common Product Details
  String? productName;
  String? category;
  String? material;
  String? color;
  String? size;
  String? weight;
  String? description;

  // Category-specific dynamic attributes (e.g. purity, fit, sole_type, model, compatibility)
  Map<String, String> categorySpecs;

  // Inventory & Stock Details (Dynamic per Product Type)
  int? quantity;
  int? minOrderQuantity;
  String? restockingTime;
  String? productionCapacity;
  String? makingTime;
  String? makingProcess;
  bool? customizationAvailable;
  bool? bulkOrderAvailable;
  bool? reorderAvailable;

  // Handmade Specifics
  String? craft;
  String? craftStory;
  String? culturalSignificance;
  String? artisanName;
  String? artisanCraft;
  String? artisanLocation;
  String? artisanIntro;
  String? location;

  // Ready-made / Reselling Specifics
  String? brand;
  String? supplierDetails;

  // Pricing & AI Market Guidance
  int? price;
  int? expectedPrice;
  int? suggestedPrice;
  int? marketMin;
  int? marketMax;
  int? recommendedMin;
  int? recommendedMax;
  String? priceReason;
  int? comparablesFound;
  List<dynamic>? priceSources;

  ProductDraft({
    this.imagePath,
    this.additionalImages = const [],
    this.useEnhanced = false,
    this.voiceTranscript = '',
    this.voiceLanguage = 'en_IN',
    this.productType = 'Handmade',
    this.productName,
    this.category,
    this.material,
    this.color,
    this.size,
    this.weight,
    this.description,
    Map<String, String>? categorySpecs,
    this.quantity,
    this.minOrderQuantity,
    this.restockingTime,
    this.productionCapacity,
    this.makingTime,
    this.makingProcess,
    this.customizationAvailable,
    this.bulkOrderAvailable,
    this.reorderAvailable,
    this.craft,
    this.craftStory,
    this.culturalSignificance,
    this.artisanName,
    this.artisanCraft,
    this.artisanLocation,
    this.artisanIntro,
    this.location,
    this.brand,
    this.supplierDetails,
    this.price,
    this.expectedPrice,
    this.suggestedPrice,
    this.marketMin,
    this.marketMax,
    this.recommendedMin,
    this.recommendedMax,
    this.priceReason,
    this.comparablesFound,
    this.priceSources,
  }) : categorySpecs = categorySpecs ?? {};

  bool get isHandmade =>
      productType == null ||
      productType == 'Handmade' ||
      productType!.toLowerCase().startsWith('handmade');

  bool get isReadyMade =>
      productType != null &&
      (productType == 'Ready-made' ||
          productType!.toLowerCase().contains('ready') ||
          productType!.toLowerCase().contains('resell'));

  bool get isBase64Image => imagePath != null && imagePath!.startsWith('data:');

  List<String> get allImages {
    final list = <String>[];
    if (imagePath != null && imagePath!.isNotEmpty) list.add(imagePath!);
    for (final img in additionalImages) {
      if (!list.contains(img) && img.isNotEmpty) list.add(img);
    }
    return list;
  }

  /// Safely switches product type between 'Handmade' and 'Ready-made'
  /// and cleans up obsolete fields from the previous type.
  void setProductType(String newType) {
    if (productType == newType) return;
    final wasHandmade = isHandmade;
    final wasReadyMade = isReadyMade;

    productType = newType;
    final nowHandmade = isHandmade;
    final nowReadyMade = isReadyMade;

    if (wasHandmade && !nowHandmade) {
      craft = null;
      craftStory = null;
      culturalSignificance = null;
      artisanIntro = null;
      makingTime = null;
      makingProcess = null;
      productionCapacity = null;
      customizationAvailable = null;
      bulkOrderAvailable = null;
    }

    if (wasReadyMade && !nowReadyMade) {
      brand = null;
      supplierDetails = null;
      minOrderQuantity = null;
      reorderAvailable = null;
    }
  }
}
