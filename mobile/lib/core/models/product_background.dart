import 'package:flutter/material.dart';

/// Categories of professional backgrounds available in the studio
enum BackgroundCategory {
  all,
  recommended,
  studio,
  lifestyle,
  commercial,
  nature,
  plain,
}

extension BackgroundCategoryExtension on BackgroundCategory {
  String get displayName {
    switch (this) {
      case BackgroundCategory.all:
        return 'All';
      case BackgroundCategory.recommended:
        return 'Recommended';
      case BackgroundCategory.studio:
        return 'Studio';
      case BackgroundCategory.lifestyle:
        return 'Lifestyle';
      case BackgroundCategory.commercial:
        return 'Commercial';
      case BackgroundCategory.nature:
        return 'Nature-Inspired';
      case BackgroundCategory.plain:
        return 'Plain';
    }
  }

  IconData get icon {
    switch (this) {
      case BackgroundCategory.all:
        return Icons.auto_awesome_mosaic_rounded;
      case BackgroundCategory.recommended:
        return Icons.star_rounded;
      case BackgroundCategory.studio:
        return Icons.camera_alt_outlined;
      case BackgroundCategory.lifestyle:
        return Icons.chair_outlined;
      case BackgroundCategory.commercial:
        return Icons.shopping_bag_outlined;
      case BackgroundCategory.nature:
        return Icons.forest_outlined;
      case BackgroundCategory.plain:
        return Icons.crop_free_rounded;
    }
  }
}

/// A professional product background definition
class ProductBackground {
  final String id;
  final String name;
  final BackgroundCategory category;
  final String description;
  final List<Color> colors;
  final bool isTransparent;
  final bool isOriginal;
  final double shadowIntensity; // 0.0 to 1.0
  final List<String> recommendedCategories;
  final String? customImagePath;

  const ProductBackground({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.colors,
    this.isTransparent = false,
    this.isOriginal = false,
    this.shadowIntensity = 0.5,
    this.recommendedCategories = const [],
    this.customImagePath,
  });

  bool get isCustomImage => customImagePath != null && customImagePath!.isNotEmpty;

  /// The 12 core premium realistic product photography background templates
  static const List<ProductBackground> premium12 = [
    // 1. Luxury Nude Curtain Studio
    ProductBackground(
      id: 'luxury_nude_curtain_studio',
      name: 'Luxury Nude Curtain Studio',
      category: BackgroundCategory.studio,
      description: 'Full-height nude fabric curtain with elegant soft folds & beige display surface',
      colors: [Color(0xFFEFE6DD), Color(0xFFD5C2B2)],
      shadowIntensity: 0.6,
      recommendedCategories: ['bags', 'handbag', 'clothing', 'apparel', 'fashion', 'jewellery', 'jewelry', 'luxury'],
    ),

    // 2. Minimal Beige Display Table
    ProductBackground(
      id: 'minimal_beige_display_table',
      name: 'Minimal Beige Display Table',
      category: BackgroundCategory.lifestyle,
      description: 'Beige stone or matte tabletop with neutral textured wall and soft studio lighting',
      colors: [Color(0xFFEDE8E1), Color(0xFFD9CDBF)],
      shadowIntensity: 0.65,
      recommendedCategories: ['cosmetics', 'beauty', 'skincare', 'perfume', 'decor', 'handicrafts', 'bags'],
    ),

    // 3. Luxury Shoe Showcase
    ProductBackground(
      id: 'luxury_shoe_showcase',
      name: 'Luxury Shoe Showcase',
      category: BackgroundCategory.commercial,
      description: 'Elevated footwear display platform with neutral backdrop and commercial lighting',
      colors: [Color(0xFFE6E3DE), Color(0xFFB8B1A8)],
      shadowIntensity: 0.75,
      recommendedCategories: ['shoes', 'footwear', 'sneakers', 'sandals', 'boots', 'accessories'],
    ),

    // 4. Premium Marble Studio
    ProductBackground(
      id: 'premium_marble_studio',
      name: 'Premium Marble Studio',
      category: BackgroundCategory.nature,
      description: 'White & beige marble tabletop with delicate natural veins and neutral wall',
      colors: [Color(0xFFFAFAF8), Color(0xFFDFDBD5)],
      shadowIntensity: 0.65,
      recommendedCategories: ['cosmetics', 'skincare', 'perfume', 'jewellery', 'jewelry', 'luxury'],
    ),

    // 5. Modern Arch Display
    ProductBackground(
      id: 'modern_arch_display',
      name: 'Modern Arch Display',
      category: BackgroundCategory.lifestyle,
      description: 'Minimal architectural arches with layered warm neutral display platforms',
      colors: [Color(0xFFEAE5DE), Color(0xFFD0BEA3)],
      shadowIntensity: 0.7,
      recommendedCategories: ['accessories', 'cosmetics', 'decor', 'fashion', 'handicrafts'],
    ),

    // 6. Luxury Pedestal Showcase
    ProductBackground(
      id: 'luxury_pedestal_showcase',
      name: 'Luxury Pedestal Showcase',
      category: BackgroundCategory.commercial,
      description: 'Cylindrical showcase pedestal with soft textured background and top spotlight',
      colors: [Color(0xFFF5F0E8), Color(0xFFA89B8C)],
      shadowIntensity: 0.8,
      recommendedCategories: ['bags', 'handbag', 'shoes', 'jewellery', 'watches', 'perfume', 'luxury'],
    ),

    // 7. Soft Fabric Draped Studio
    ProductBackground(
      id: 'soft_fabric_draped_studio',
      name: 'Soft Fabric Draped Studio',
      category: BackgroundCategory.studio,
      description: 'Flowing draped fabric cascades with natural folds in warm nude & neutral shades',
      colors: [Color(0xFFF3ECE5), Color(0xFFC2B1A0)],
      shadowIntensity: 0.6,
      recommendedCategories: ['clothing', 'apparel', 'fashion', 'textiles', 'saree', 'dress', 'jewellery'],
    ),

    // 8. Wooden Lifestyle Display
    ProductBackground(
      id: 'wooden_lifestyle_display',
      name: 'Wooden Lifestyle Display',
      category: BackgroundCategory.nature,
      description: 'Natural oak wooden tabletop with warm neutral wall and soft daylight',
      colors: [Color(0xFFECE6DC), Color(0xFFA8865C)],
      shadowIntensity: 0.7,
      recommendedCategories: ['home decor', 'home', 'decor', 'electronics', 'pottery', 'handicrafts', 'lifestyle'],
    ),

    // 9. Modern Concrete Studio
    ProductBackground(
      id: 'modern_concrete_studio',
      name: 'Modern Concrete Studio',
      category: BackgroundCategory.studio,
      description: 'Architectural light-grey concrete wall with plinth platform and directional shadows',
      colors: [Color(0xFFDCDFE3), Color(0xFFB2B7BE)],
      shadowIntensity: 0.75,
      recommendedCategories: ['shoes', 'footwear', 'electronics', 'gadgets', 'watches', 'modern'],
    ),

    // 10. Luxury Black Display Studio
    ProductBackground(
      id: 'luxury_black_display_studio',
      name: 'Luxury Black Display Studio',
      category: BackgroundCategory.commercial,
      description: 'Deep charcoal textured backdrop with matte black platform and studio spotlight',
      colors: [Color(0xFF1E1E22), Color(0xFF111113)],
      shadowIntensity: 0.85,
      recommendedCategories: ['jewellery', 'jewelry', 'watches', 'electronics', 'shoes', 'luxury'],
    ),

    // 11. Premium Glass Display
    ProductBackground(
      id: 'premium_glass_display',
      name: 'Premium Glass Display',
      category: BackgroundCategory.commercial,
      description: 'Translucent tempered glass platform with subtle reflections and refractive edges',
      colors: [Color(0xFFECE8E2), Color(0xFFB4D2DC)],
      shadowIntensity: 0.55,
      recommendedCategories: ['cosmetics', 'beauty', 'perfume', 'skincare', 'jewellery', 'accessories'],
    ),

    // 12. Minimal Lifestyle Shelf
    ProductBackground(
      id: 'minimal_lifestyle_shelf',
      name: 'Minimal Lifestyle Shelf',
      category: BackgroundCategory.lifestyle,
      description: 'Built-in architectural display shelf niche with multi-level depth & soft shadow',
      colors: [Color(0xFFEFECE6), Color(0xFFDDD8D0)],
      shadowIntensity: 0.7,
      recommendedCategories: ['home decor', 'home', 'decor', 'pottery', 'ceramics', 'lifestyle', 'electronics'],
    ),
  ];

  /// All available professional backgrounds library
  static const List<ProductBackground> library = [
    // ── Plain / Original Options ─────────────────────────────
    ProductBackground(
      id: 'plain_original',
      name: 'Plain / Original',
      category: BackgroundCategory.plain,
      description: 'Keep original background without AI changes',
      colors: [Color(0xFFE8E8E8), Color(0xFFD4D4D4)],
      isOriginal: true,
      shadowIntensity: 0.0,
    ),
    ProductBackground(
      id: 'transparent_cutout',
      name: 'Transparent',
      category: BackgroundCategory.plain,
      description: 'Pure transparent PNG cut-out subject',
      colors: [Color(0xFFE0E0E0), Color(0xFFBDBDBD)],
      isTransparent: true,
      shadowIntensity: 0.0,
    ),

    // ── 12 New Premium Professional Photography Backgrounds ──
    ...premium12,

    // ── Classic Studio Backgrounds ───────────────────────────
    ProductBackground(
      id: 'clean_white_studio',
      name: 'Clean White Studio',
      category: BackgroundCategory.studio,
      description: 'Seamless white cyc backdrop with soft contact floor',
      colors: [Color(0xFFFFFFFF), Color(0xFFF6F6F6)],
      shadowIntensity: 0.6,
    ),
    ProductBackground(
      id: 'soft_grey_studio',
      name: 'Soft Grey Studio',
      category: BackgroundCategory.studio,
      description: 'Professional neutral grey sweep with subtle horizon',
      colors: [Color(0xFFEDEFF2), Color(0xFFD9DEE3)],
      shadowIntensity: 0.65,
    ),
    ProductBackground(
      id: 'warm_beige_studio',
      name: 'Warm Beige Studio',
      category: BackgroundCategory.studio,
      description: 'Soft linen beige wall with warm studio lighting',
      colors: [Color(0xFFF7F3EE), Color(0xFFEADBCE)],
      shadowIntensity: 0.55,
    ),
    ProductBackground(
      id: 'minimal_neutral_backdrop',
      name: 'Minimal Neutral Backdrop',
      category: BackgroundCategory.studio,
      description: 'Understated porcelain backdrop matching RACK theme',
      colors: [Color(0xFFF5F4F7), Color(0xFFE4E1EA)],
      shadowIntensity: 0.5,
    ),
    ProductBackground(
      id: 'soft_gradient_background',
      name: 'Soft Gradient Background',
      category: BackgroundCategory.studio,
      description: 'Gentle pastel vertical lighting sweep',
      colors: [Color(0xFFF2F4F7), Color(0xFFDEE4EB)],
      shadowIntensity: 0.55,
    ),

    // ── Classic Lifestyle Backgrounds ────────────────────────
    ProductBackground(
      id: 'modern_home_interior',
      name: 'Modern Home Interior',
      category: BackgroundCategory.lifestyle,
      description: 'Architectural daylight interior with warm neutral tones',
      colors: [Color(0xFFFBF8F5), Color(0xFFEFE9E2)],
      shadowIntensity: 0.6,
    ),
    ProductBackground(
      id: 'luxury_display_setup',
      name: 'Luxury Display Setup',
      category: BackgroundCategory.lifestyle,
      description: 'Deep charcoal velvet ambience with top spotlight',
      colors: [Color(0xFF2C2A33), Color(0xFF1B1A20)],
      shadowIntensity: 0.8,
    ),
    ProductBackground(
      id: 'minimal_aesthetic_tabletop',
      name: 'Minimal Aesthetic Tabletop',
      category: BackgroundCategory.lifestyle,
      description: 'Smooth natural wood tabletop with diffuse window light',
      colors: [Color(0xFFF4ECE4), Color(0xFFDFCFC2)],
      shadowIntensity: 0.65,
    ),
    ProductBackground(
      id: 'natural_daylight_setting',
      name: 'Natural Daylight Setting',
      category: BackgroundCategory.lifestyle,
      description: 'Morning sun cast with gentle ambient glow',
      colors: [Color(0xFFFFFDF8), Color(0xFFF5EDE0)],
      shadowIntensity: 0.55,
    ),
    ProductBackground(
      id: 'elegant_shelf_display',
      name: 'Elegant Shelf Display',
      category: BackgroundCategory.lifestyle,
      description: 'Gallery pedestal shelf with architectural depth',
      colors: [Color(0xFFF7F6F8), Color(0xFFE5E2E8)],
      shadowIntensity: 0.7,
    ),

    // ── Classic Commercial Backgrounds ───────────────────────
    ProductBackground(
      id: 'premium_product_photography',
      name: 'Premium Product Photography',
      category: BackgroundCategory.commercial,
      description: 'Circular commercial stage podium with soft reflections',
      colors: [Color(0xFFFFFFFF), Color(0xFFE9EDF2)],
      shadowIntensity: 0.7,
    ),
    ProductBackground(
      id: 'luxury_brand_presentation',
      name: 'Luxury Brand Presentation',
      category: BackgroundCategory.commercial,
      description: 'Champagne gold accents on deep slate background',
      colors: [Color(0xFF222026), Color(0xFF332F3B)],
      shadowIntensity: 0.8,
    ),
    ProductBackground(
      id: 'ecommerce_catalogue',
      name: 'E-commerce Catalogue',
      category: BackgroundCategory.commercial,
      description: 'Pure high-key standard marketplace white',
      colors: [Color(0xFFFFFFFF), Color(0xFFFBFBFB)],
      shadowIntensity: 0.5,
    ),
    ProductBackground(
      id: 'minimal_promotional_setup',
      name: 'Minimal Promotional Setup',
      category: BackgroundCategory.commercial,
      description: 'Modern geometric studio with sage & linen blocks',
      colors: [Color(0xFFEFF2EE), Color(0xFFDFE6DD)],
      shadowIntensity: 0.6,
    ),
    ProductBackground(
      id: 'professional_product_showcase',
      name: 'Professional Showcase',
      category: BackgroundCategory.commercial,
      description: 'Glass-acrylic riser with soft rim illumination',
      colors: [Color(0xFFF9FAFB), Color(0xFFE2E7ED)],
      shadowIntensity: 0.65,
    ),

    // ── Classic Nature-Inspired Backgrounds ──────────────────
    ProductBackground(
      id: 'soft_stone_texture',
      name: 'Soft Stone Texture',
      category: BackgroundCategory.nature,
      description: 'Warm limestone & travertine mineral surface',
      colors: [Color(0xFFEBE6DC), Color(0xFFDDD5C7)],
      shadowIntensity: 0.6,
    ),
    ProductBackground(
      id: 'marble_surface',
      name: 'Marble Surface',
      category: BackgroundCategory.nature,
      description: 'Carrara white marble with delicate grey veins',
      colors: [Color(0xFFFAFAFA), Color(0xFFECEEF0)],
      shadowIntensity: 0.65,
    ),
    ProductBackground(
      id: 'wooden_surface',
      name: 'Wooden Surface',
      category: BackgroundCategory.nature,
      description: 'Warm natural timber oak grain with horizontal planks',
      colors: [Color(0xFFDDBF9B), Color(0xFFC7A57F)],
      shadowIntensity: 0.7,
    ),
    ProductBackground(
      id: 'subtle_concrete_texture',
      name: 'Subtle Concrete Texture',
      category: BackgroundCategory.nature,
      description: 'Polished modern micro-cement surface',
      colors: [Color(0xFFE0E2E5), Color(0xFFCDD1D6)],
      shadowIntensity: 0.6,
    ),
  ];

  static ProductBackground get defaultBackground => library[2]; // Luxury Nude Curtain Studio

  /// Returns recommended background templates based on product category
  static List<ProductBackground> getRecommended(String? category) {
    if (category == null || category.trim().isEmpty) {
      // Default recommended: return top featured premium templates
      return premium12.take(6).toList();
    }

    final catLower = category.toLowerCase().trim();
    final matched = <ProductBackground>[];

    for (final bg in premium12) {
      for (final keyword in bg.recommendedCategories) {
        if (catLower.contains(keyword) || keyword.contains(catLower)) {
          matched.add(bg);
          break;
        }
      }
    }

    if (matched.isNotEmpty) {
      return matched;
    }

    // Heuristics fallback
    if (catLower.contains('shoe') || catLower.contains('footwear')) {
      return library.where((b) => b.id == 'luxury_shoe_showcase' || b.id == 'modern_concrete_studio' || b.id == 'luxury_display_setup').toList();
    } else if (catLower.contains('bag') || catLower.contains('purse') || catLower.contains('leather')) {
      return library.where((b) => b.id == 'luxury_nude_curtain_studio' || b.id == 'luxury_pedestal_showcase').toList();
    } else if (catLower.contains('cloth') || catLower.contains('apparel') || catLower.contains('dress') || catLower.contains('saree')) {
      return library.where((b) => b.id == 'soft_fabric_draped_studio' || b.id == 'luxury_nude_curtain_studio').toList();
    } else if (catLower.contains('cosmetic') || catLower.contains('beauty') || catLower.contains('skincare') || catLower.contains('perfume')) {
      return library.where((b) => b.id == 'premium_glass_display' || b.id == 'premium_marble_studio').toList();
    } else if (catLower.contains('tech') || catLower.contains('electric') || catLower.contains('gadget') || catLower.contains('phone')) {
      return library.where((b) => b.id == 'modern_concrete_studio' || b.id == 'luxury_black_display_studio').toList();
    } else if (catLower.contains('home') || catLower.contains('decor') || catLower.contains('wood') || catLower.contains('pottery')) {
      return library.where((b) => b.id == 'wooden_lifestyle_display' || b.id == 'minimal_lifestyle_shelf').toList();
    } else if (catLower.contains('jewel') || catLower.contains('ring') || catLower.contains('necklace') || catLower.contains('gold')) {
      return library.where((b) => b.id == 'luxury_black_display_studio' || b.id == 'luxury_nude_curtain_studio').toList();
    }

    return premium12.take(6).toList();
  }
}
