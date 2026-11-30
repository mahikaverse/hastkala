class ProductDraft {
  String? imagePath;
  List<String> additionalImages;
  bool useEnhanced;
  String voiceTranscript;
  String voiceLanguage;
  String? productType; // 'Handmade', 'Ready-made', 'Imported/Trading'

  // Common Product Details
  String? productName;
  String? category;
  String? material;
  String? color;
  String? size;
  String? weight;
  String? description;

  // Inventory & Stock Details (Dynamic per Product Type)
  int? quantity; // Current available stock (Handmade) / Ready stock (Ready-made) / Warehouse stock (Imported)
  int? minOrderQuantity; // Minimum order quantity (Ready-made & Imported)
  String? restockingTime; // Restocking / production time (Handmade & Ready-made)
  String? leadTime; // Sourcing / Import lead time (Imported)
  String? productionCapacity; // Capacity per month/week (Handmade)
  String? makingTime; // Time to craft one item (Handmade)
  String? makingProcess; // Crafting method/steps (Handmade)
  bool? customizationAvailable; // Customization available (Handmade)
  bool? bulkOrderAvailable; // Bulk order available (Handmade)
  bool? reorderAvailable; // Can be re-ordered from supplier (Ready-made)
  bool? bulkAvailable; // Bulk order availability (Imported)

  // Handmade Specifics
  String? craft; // Craft technique (e.g. Blue Pottery, Chikankari)
  String? craftStory; // Origin or heritage story (Optional)
  String? culturalSignificance; // Cultural significance (Optional)
  String? artisanName;
  String? artisanCraft;
  String? artisanLocation;
  String? artisanIntro; // Artisan personal story (Optional)
  String? location; // Workshop or studio location

  // Ready-made / Reselling Specifics
  String? brand; // Brand name
  String? supplierDetails; // Supplier or vendor details

  // Imported / Trading Specifics
  String? countryOfOrigin; // Country of origin (e.g. Germany, Japan, Vietnam)
  String? sourcingLocation; // Sourcing location / wholesale hub
  String? productGrade; // Product grade / technical spec
  String? warehouseLocation; // Warehouse / depot location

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
    this.voiceLanguage = 'hi_IN',
    this.productType = 'Handmade',
    this.productName,
    this.category,
    this.material,
    this.color,
    this.size,
    this.weight,
    this.description,
    this.quantity,
    this.minOrderQuantity,
    this.restockingTime,
    this.leadTime,
    this.productionCapacity,
    this.makingTime,
    this.makingProcess,
    this.customizationAvailable,
    this.bulkOrderAvailable,
    this.reorderAvailable,
    this.bulkAvailable,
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
    this.countryOfOrigin,
    this.sourcingLocation,
    this.productGrade,
    this.warehouseLocation,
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
  });

  bool get isHandmade =>
      productType == null ||
      productType == 'Handmade' ||
      productType!.toLowerCase().startsWith('handmade');

  bool get isReadyMade =>
      productType != null &&
      (productType == 'Ready-made' ||
          productType!.toLowerCase().startsWith('ready-made') ||
          productType!.toLowerCase().startsWith('readymade') ||
          productType!.toLowerCase().contains('reselling'));

  bool get isImported =>
      productType != null &&
      (productType == 'Imported/Trading' ||
          productType == 'Imported' ||
          productType!.toLowerCase().startsWith('imported') ||
          productType!.toLowerCase().contains('trading'));

  bool get isBase64Image => imagePath != null && imagePath!.startsWith('data:');

  List<String> get allImages {
    final list = <String>[];
    if (imagePath != null && imagePath!.isNotEmpty) list.add(imagePath!);
    for (final img in additionalImages) {
      if (!list.contains(img) && img.isNotEmpty) list.add(img);
    }
    return list;
  }

  /// Safely switches product type and cleans up obsolete fields from previous type
  void setProductType(String newType) {
    if (productType == newType) return;
    final wasHandmade = isHandmade;
    final wasReadyMade = isReadyMade;
    final wasImported = isImported;

    productType = newType;
    final nowHandmade = isHandmade;
    final nowReadyMade = isReadyMade;
    final nowImported = isImported;

    // If leaving Handmade, clear craft-exclusive details
    if (wasHandmade && !nowHandmade) {
      craft = null;
      craftStory = null;
      culturalSignificance = null;
      makingTime = null;
      makingProcess = null;
      productionCapacity = null;
      customizationAvailable = null;
      artisanIntro = null;
    }

    // If leaving Ready-made, clear ready-made exclusive details
    if (wasReadyMade && !nowReadyMade) {
      brand = null;
      supplierDetails = null;
      reorderAvailable = null;
    }

    // If leaving Imported, clear imported exclusive details
    if (wasImported && !nowImported) {
      countryOfOrigin = null;
      sourcingLocation = null;
      productGrade = null;
      warehouseLocation = null;
      leadTime = null;
      bulkAvailable = null;
    }
  }

  /// Shallow clone / copy
  ProductDraft copyWith({
    String? imagePath,
    List<String>? additionalImages,
    bool? useEnhanced,
    String? voiceTranscript,
    String? voiceLanguage,
    String? productType,
    String? productName,
    String? category,
    String? material,
    String? color,
    String? size,
    String? weight,
    String? description,
    int? quantity,
    int? minOrderQuantity,
    String? restockingTime,
    String? leadTime,
    String? productionCapacity,
    String? makingTime,
    String? makingProcess,
    bool? customizationAvailable,
    bool? bulkOrderAvailable,
    bool? reorderAvailable,
    bool? bulkAvailable,
    String? craft,
    String? craftStory,
    String? culturalSignificance,
    String? artisanName,
    String? artisanCraft,
    String? artisanLocation,
    String? artisanIntro,
    String? location,
    String? brand,
    String? supplierDetails,
    String? countryOfOrigin,
    String? sourcingLocation,
    String? productGrade,
    String? warehouseLocation,
    int? price,
    int? expectedPrice,
    int? suggestedPrice,
    int? marketMin,
    int? marketMax,
    int? recommendedMin,
    int? recommendedMax,
  }) {
    return ProductDraft(
      imagePath: imagePath ?? this.imagePath,
      additionalImages: additionalImages ?? List.from(this.additionalImages),
      useEnhanced: useEnhanced ?? this.useEnhanced,
      voiceTranscript: voiceTranscript ?? this.voiceTranscript,
      voiceLanguage: voiceLanguage ?? this.voiceLanguage,
      productType: productType ?? this.productType,
      productName: productName ?? this.productName,
      category: category ?? this.category,
      material: material ?? this.material,
      color: color ?? this.color,
      size: size ?? this.size,
      weight: weight ?? this.weight,
      description: description ?? this.description,
      quantity: quantity ?? this.quantity,
      minOrderQuantity: minOrderQuantity ?? this.minOrderQuantity,
      restockingTime: restockingTime ?? this.restockingTime,
      leadTime: leadTime ?? this.leadTime,
      productionCapacity: productionCapacity ?? this.productionCapacity,
      makingTime: makingTime ?? this.makingTime,
      makingProcess: makingProcess ?? this.makingProcess,
      customizationAvailable: customizationAvailable ?? this.customizationAvailable,
      bulkOrderAvailable: bulkOrderAvailable ?? this.bulkOrderAvailable,
      reorderAvailable: reorderAvailable ?? this.reorderAvailable,
      bulkAvailable: bulkAvailable ?? this.bulkAvailable,
      craft: craft ?? this.craft,
      craftStory: craftStory ?? this.craftStory,
      culturalSignificance: culturalSignificance ?? this.culturalSignificance,
      artisanName: artisanName ?? this.artisanName,
      artisanCraft: artisanCraft ?? this.artisanCraft,
      artisanLocation: artisanLocation ?? this.artisanLocation,
      artisanIntro: artisanIntro ?? this.artisanIntro,
      location: location ?? this.location,
      brand: brand ?? this.brand,
      supplierDetails: supplierDetails ?? this.supplierDetails,
      countryOfOrigin: countryOfOrigin ?? this.countryOfOrigin,
      sourcingLocation: sourcingLocation ?? this.sourcingLocation,
      productGrade: productGrade ?? this.productGrade,
      warehouseLocation: warehouseLocation ?? this.warehouseLocation,
      price: price ?? this.price,
      expectedPrice: expectedPrice ?? this.expectedPrice,
      suggestedPrice: suggestedPrice ?? this.suggestedPrice,
      marketMin: marketMin ?? this.marketMin,
      marketMax: marketMax ?? this.marketMax,
      recommendedMin: recommendedMin ?? this.recommendedMin,
      recommendedMax: recommendedMax ?? this.recommendedMax,
      priceReason: priceReason,
      comparablesFound: comparablesFound,
      priceSources: priceSources,
    );
  }
}
