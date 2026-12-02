import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../models/product_background.dart';

/// Renders professional studio, lifestyle, commercial, and nature backgrounds
/// with realistic floor planes, diffuse lighting, platforms, and textural patterns.
class ProductBackgroundPainter extends CustomPainter {
  final ProductBackground background;
  final bool isThumbnail;

  ProductBackgroundPainter({
    required this.background,
    this.isThumbnail = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);

    if (background.isTransparent) {
      _drawCheckerboard(canvas, size);
      return;
    }

    if (background.isOriginal) {
      _drawOriginalPlaceholder(canvas, size);
      return;
    }

    switch (background.id) {
      // ── 12 New Premium Professional Photography Backgrounds ──
      case 'luxury_nude_curtain_studio':
        _drawLuxuryNudeCurtainStudio(canvas, size);
        break;
      case 'minimal_beige_display_table':
        _drawMinimalBeigeDisplayTable(canvas, size);
        break;
      case 'luxury_shoe_showcase':
        _drawLuxuryShoeShowcase(canvas, size);
        break;
      case 'premium_marble_studio':
        _drawPremiumMarbleStudio(canvas, size);
        break;
      case 'modern_arch_display':
        _drawModernArchDisplay(canvas, size);
        break;
      case 'luxury_pedestal_showcase':
        _drawLuxuryPedestalShowcase(canvas, size);
        break;
      case 'soft_fabric_draped_studio':
        _drawSoftFabricDrapedStudio(canvas, size);
        break;
      case 'wooden_lifestyle_display':
        _drawWoodenLifestyleDisplay(canvas, size);
        break;
      case 'modern_concrete_studio':
        _drawModernConcreteStudio(canvas, size);
        break;
      case 'luxury_black_display_studio':
        _drawLuxuryBlackDisplayStudio(canvas, size);
        break;
      case 'premium_glass_display':
        _drawPremiumGlassDisplay(canvas, size);
        break;
      case 'minimal_lifestyle_shelf':
        _drawMinimalLifestyleShelf(canvas, size);
        break;

      // ── Classic Studio ──────────────────────────────────────
      case 'clean_white_studio':
        _drawCleanWhiteStudio(canvas, size);
        break;
      case 'soft_grey_studio':
        _drawStudioSweep(canvas, size, const Color(0xFFEDEFF2), const Color(0xFFD6DBE0));
        break;
      case 'warm_beige_studio':
        _drawStudioSweep(canvas, size, const Color(0xFFF7F4EE), const Color(0xFFEADBCE));
        break;
      case 'minimal_neutral_backdrop':
        _drawNeutralBackdrop(canvas, size);
        break;
      case 'soft_gradient_background':
        _drawSoftGradient(canvas, size);
        break;

      // ── Classic Lifestyle ───────────────────────────────────
      case 'modern_home_interior':
        _drawModernInterior(canvas, size);
        break;
      case 'luxury_display_setup':
        _drawLuxuryDisplay(canvas, size);
        break;
      case 'minimal_aesthetic_tabletop':
        _drawAestheticTabletop(canvas, size);
        break;
      case 'natural_daylight_setting':
        _drawDaylightSetting(canvas, size);
        break;
      case 'elegant_shelf_display':
        _drawShelfDisplay(canvas, size);
        break;

      // ── Classic Commercial ──────────────────────────────────
      case 'premium_product_photography':
        _drawPodiumStage(canvas, size);
        break;
      case 'luxury_brand_presentation':
        _drawLuxuryBrand(canvas, size);
        break;
      case 'ecommerce_catalogue':
        _drawEcommerceCatalogue(canvas, size);
        break;
      case 'minimal_promotional_setup':
        _drawPromotionalSetup(canvas, size);
        break;
      case 'professional_product_showcase':
        _drawShowcaseRiser(canvas, size);
        break;

      // ── Classic Nature-Inspired ─────────────────────────────
      case 'soft_stone_texture':
        _drawStoneTexture(canvas, size);
        break;
      case 'marble_surface':
        _drawMarbleSurface(canvas, size);
        break;
      case 'wooden_surface':
        _drawWoodPlanks(canvas, size);
        break;
      case 'subtle_concrete_texture':
        _drawConcreteTexture(canvas, size);
        break;

      default:
        final paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: background.colors,
          ).createShader(rect);
        canvas.drawRect(rect, paint);
    }
  }

  void _drawCheckerboard(Canvas canvas, Size size) {
    const squareSize = 14.0;
    final paint1 = Paint()..color = const Color(0xFFFFFFFF);
    final paint2 = Paint()..color = const Color(0xFFECEFF1);

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint1);

    for (double y = 0; y < size.height; y += squareSize) {
      for (double x = 0; x < size.width; x += squareSize) {
        if (((x / squareSize).floor() + (y / squareSize).floor()) % 2 == 0) {
          canvas.drawRect(Rect.fromLTWH(x, y, squareSize, squareSize), paint2);
        }
      }
    }
  }

  void _drawOriginalPlaceholder(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF0ECE8), Color(0xFFE2DDD8)],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  // ════════════════════════════════════════════════════════════
  // 12 NEW PREMIUM PROFESSIONAL PHOTOGRAPHY PAINTERS
  // ════════════════════════════════════════════════════════════

  /// 1. Luxury Nude Curtain Studio
  /// Full-height nude/beige fabric curtain in background, elegant soft folds, beige display surface.
  void _drawLuxuryNudeCurtainStudio(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final floorY = h * 0.70;

    // Floor plane
    final floorPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFE5D9CC), Color(0xFFD6C6B5)],
      ).createShader(Rect.fromLTWH(0, floorY, w, h - floorY));
    canvas.drawRect(Rect.fromLTWH(0, floorY, w, h - floorY), floorPaint);

    // Floor occlusion shadow right beneath curtain hem
    final shadowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black.withValues(alpha: 0.22), Colors.transparent],
      ).createShader(Rect.fromLTWH(0, floorY, w, 24));
    canvas.drawRect(Rect.fromLTWH(0, floorY, w, 24), shadowPaint);

    // Base background wall tint
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, floorY),
      Paint()..color = const Color(0xFFEADBCE),
    );

    // Vertical curtain fabric folds
    final foldCount = isThumbnail ? 5 : 8;
    final foldWidth = w / foldCount;

    for (int i = 0; i < foldCount; i++) {
      final xStart = i * foldWidth;
      final foldRect = Rect.fromLTWH(xStart, 0, foldWidth, floorY);

      // Gradient simulating 3D cylinder/ripple of fabric fold
      final foldShader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: const [
          Color(0xFFD0BEAF), // shadow valley
          Color(0xFFF7F0E8), // peak highlight
          Color(0xFFE8DDD2), // midtone body
          Color(0xFFC7B3A2), // adjacent shadow
        ],
        stops: const [0.0, 0.38, 0.75, 1.0],
      ).createShader(foldRect);

      canvas.drawRect(foldRect, Paint()..shader = foldShader);

      // Scalloped / undulating hem at the bottom of each fold
      final hemPath = Path()
        ..moveTo(xStart, floorY)
        ..quadraticBezierTo(
          xStart + foldWidth * 0.5,
          floorY + 6.0,
          xStart + foldWidth,
          floorY,
        );
      canvas.drawPath(
        hemPath,
        Paint()
          ..color = const Color(0xFFBCA998)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // Soft key studio light sweep from top-left
    final lightSweep = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.4, -0.6),
        radius: 1.1,
        colors: [
          Colors.white.withValues(alpha: 0.35),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), lightSweep);
  }

  /// 2. Minimal Beige Display Table
  /// Beige stone or matte tabletop, neutral textured wall, directional studio lighting.
  void _drawMinimalBeigeDisplayTable(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final tableTopY = h * 0.67;
    final tableEdgeH = h * 0.12;

    // Neutral textured wall behind table
    final wallPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF2EFEA), Color(0xFFE4DFD6)],
      ).createShader(Rect.fromLTWH(0, 0, w, tableTopY));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, tableTopY), wallPaint);

    // Wall soft ambient light circle
    final wallLight = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.2, -0.4),
        radius: 0.9,
        colors: [
          Colors.white.withValues(alpha: 0.45),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, tableTopY));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, tableTopY), wallLight);

    // Stone Tabletop Surface
    final topRect = Rect.fromLTWH(0, tableTopY, w, tableEdgeH);
    final topPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFE3D9CC), Color(0xFFD2C5B6)],
      ).createShader(topRect);
    canvas.drawRect(topRect, topPaint);

    // Tabletop top bevel highlight line
    canvas.drawLine(
      Offset(0, tableTopY),
      Offset(w, tableTopY),
      Paint()
        ..color = const Color(0xFFF8F5EE)
        ..strokeWidth = 1.5,
    );

    // Front vertical apron of table
    final apronY = tableTopY + tableEdgeH;
    final apronRect = Rect.fromLTWH(0, apronY, w, h - apronY);
    final apronPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFB1A291), Color(0xFF8F8070)],
      ).createShader(apronRect);
    canvas.drawRect(apronRect, apronPaint);

    // Sharp drop shadow under the tabletop edge
    final edgeShadow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black.withValues(alpha: 0.35), Colors.transparent],
      ).createShader(Rect.fromLTWH(0, apronY, w, 28));
    canvas.drawRect(Rect.fromLTWH(0, apronY, w, 28), edgeShadow);

    // Front chamfer highlight
    canvas.drawLine(
      Offset(0, apronY),
      Offset(w, apronY),
      Paint()
        ..color = const Color(0xFFEFE8DE)
        ..strokeWidth = 1.0,
    );
  }

  /// 3. Luxury Shoe Showcase
  /// Dedicated footwear photography setup with elevated display platform, neutral architectural backdrop, commercial lighting.
  void _drawLuxuryShoeShowcase(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Architectural dual-tone studio backdrop
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEBE7E1), Color(0xFFD6D0C7)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // Vertical architectural recess line on right
    final recessX = w * 0.74;
    final recessPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Color(0xFFC7C1B7), Color(0xFFDED8D0)],
      ).createShader(Rect.fromLTWH(recessX, 0, w - recessX, h));
    canvas.drawRect(Rect.fromLTWH(recessX, 0, w - recessX, h), recessPaint);

    canvas.drawLine(
      Offset(recessX, 0),
      Offset(recessX, h),
      Paint()
        ..color = const Color(0xFFB5ADA2)
        ..strokeWidth = 1.5,
    );

    // Elevated Shoe Platform
    final platW = w * 0.72;
    final platX = (w - platW) / 2.0;
    final platTopY = h * 0.68;
    final platThickness = h * 0.08;

    // Platform drop shadow on floor
    final platShadowPath = Path()
      ..moveTo(platX - 20, platTopY + platThickness + 14)
      ..lineTo(platX + platW + 36, platTopY + platThickness + 22)
      ..lineTo(platX + platW + 10, platTopY + platThickness)
      ..lineTo(platX, platTopY + platThickness)
      ..close();
    canvas.drawPath(
      platShadowPath,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // Platform Top Surface
    final topRect = Rect.fromLTWH(platX, platTopY, platW, platThickness * 0.5);
    final topPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF7F5F0), Color(0xFFE4DFD6)],
      ).createShader(topRect);
    canvas.drawRRect(RRect.fromRectAndRadius(topRect, const Radius.circular(6)), topPaint);

    // Platform Front Edge
    final frontRect = Rect.fromLTWH(platX, platTopY + platThickness * 0.45, platW, platThickness * 0.75);
    final frontPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFC9C1B5), Color(0xFFA89F93)],
      ).createShader(frontRect);
    canvas.drawRRect(RRect.fromRectAndRadius(frontRect, const Radius.circular(6)), frontPaint);

    // Top edge highlight
    canvas.drawLine(
      Offset(platX + 4, platTopY),
      Offset(platX + platW - 4, platTopY),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.5,
    );

    // Directional commercial spotlight from top-left
    final spotPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.65),
        radius: 1.0,
        colors: [
          Colors.white.withValues(alpha: 0.4),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), spotPaint);
  }

  /// 4. Premium Marble Studio
  /// White/beige marble tabletop, subtle natural marble veins, elegant neutral wall.
  void _drawPremiumMarbleStudio(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final tableY = h * 0.65;

    // Neutral studio wall
    final wallPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF6F4F0), Color(0xFFE5E0D8)],
      ).createShader(Rect.fromLTWH(0, 0, w, tableY));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, tableY), wallPaint);

    // Marble tabletop slab
    final marbleRect = Rect.fromLTWH(0, tableY, w, h - tableY);
    final marbleBase = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFAF9F6), Color(0xFFF1EFEA), Color(0xFFEAE6DF)],
      ).createShader(marbleRect);
    canvas.drawRect(marbleRect, marbleBase);

    // Procedural delicate marble veins
    final veinPaint1 = Paint()
      ..color = const Color(0xFFB5ADA0).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final veinPaint2 = Paint()
      ..color = const Color(0xFF8E8475).withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    // Vein 1: Diagonal sweeping branching vein
    final veinPath1 = Path()
      ..moveTo(w * 0.05, tableY + 12)
      ..cubicTo(w * 0.25, tableY + 28, w * 0.38, tableY + 54, w * 0.62, tableY + 70)
      ..cubicTo(w * 0.78, tableY + 82, w * 0.90, tableY + 110, w * 0.98, tableY + 130);
    canvas.drawPath(veinPath1, veinPaint1);

    // Branch off vein 1
    final branch1 = Path()
      ..moveTo(w * 0.38, tableY + 54)
      ..cubicTo(w * 0.44, tableY + 38, w * 0.52, tableY + 32, w * 0.60, tableY + 26);
    canvas.drawPath(branch1, veinPaint2);

    // Vein 2: Secondary subtle vein
    final veinPath2 = Path()
      ..moveTo(w * 0.20, h - 20)
      ..cubicTo(w * 0.35, h - 50, w * 0.55, h - 65, w * 0.72, h - 45)
      ..cubicTo(w * 0.85, h - 30, w * 0.92, h - 15, w, h - 10);
    canvas.drawPath(veinPath2, veinPaint2);

    // Marble polished specular highlight sheen band
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: const Alignment(-0.8, -0.6),
        end: const Alignment(0.8, 0.6),
        colors: [
          Colors.transparent,
          Colors.white.withValues(alpha: 0.25),
          Colors.white.withValues(alpha: 0.0),
        ],
        stops: const [0.2, 0.5, 0.8],
      ).createShader(marbleRect);
    canvas.drawRect(marbleRect, sheenPaint);

    // Crisp marble table edge line
    canvas.drawLine(
      Offset(0, tableY),
      Offset(w, tableY),
      Paint()
        ..color = const Color(0xFFC7BFAF)
        ..strokeWidth = 1.5,
    );
  }

  /// 5. Modern Arch Display
  /// Minimal architectural arches in background, layered beige & warm neutral platforms, realistic depth.
  void _drawModernArchDisplay(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Wall base
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFEAE5DE),
    );

    // Central Architectural Roman Arch Niche
    final archW = w * 0.62;
    final archX = (w - archW) / 2.0;
    final archTopY = h * 0.12;
    final archBottomY = h * 0.78;
    final archRadius = archW / 2.0;

    final archPath = Path()
      ..moveTo(archX, archBottomY)
      ..lineTo(archX, archTopY + archRadius)
      ..arcTo(
        Rect.fromCircle(center: Offset(archX + archRadius, archTopY + archRadius), radius: archRadius),
        math.pi,
        math.pi,
        false,
      )
      ..lineTo(archX + archW, archBottomY)
      ..close();

    // Arch Recess Interior Gradient (gives 3D depth)
    final archShader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: const [Color(0xFFD2C9BD), Color(0xFFBDB2A4)],
    ).createShader(Rect.fromLTWH(archX, archTopY, archW, archBottomY - archTopY));
    canvas.drawPath(archPath, Paint()..shader = archShader);

    // Inner Arch Shadow
    final innerShadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawPath(archPath, innerShadowPaint);

    // Step 1: Lower Back Platform (Beige tone #D0BEA3)
    final backPlatW = w * 0.80;
    final backPlatX = (w - backPlatW) / 2.0;
    final backPlatY = h * 0.70;
    final backPlatH = h * 0.10;

    final backPlatRect = Rect.fromLTWH(backPlatX, backPlatY, backPlatW, backPlatH);
    canvas.drawRRect(
      RRect.fromRectAndRadius(backPlatRect, const Radius.circular(8)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD5C4AA), Color(0xFFBEAB90)],
        ).createShader(backPlatRect),
    );

    // Step 2: Foreground Primary Platform (Blush tone #EBDBD3)
    final frontPlatW = w * 0.58;
    final frontPlatX = (w - frontPlatW) / 2.0;
    final frontPlatY = h * 0.74;
    final frontPlatH = h * 0.14;

    final frontShadow = Rect.fromLTWH(frontPlatX - 8, frontPlatY + 6, frontPlatW + 16, frontPlatH);
    canvas.drawRRect(
      RRect.fromRectAndRadius(frontShadow, const Radius.circular(8)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    final frontPlatRect = Rect.fromLTWH(frontPlatX, frontPlatY, frontPlatW, frontPlatH);
    canvas.drawRRect(
      RRect.fromRectAndRadius(frontPlatRect, const Radius.circular(8)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF5EBE4), Color(0xFFDFCEC4)],
        ).createShader(frontPlatRect),
    );

    // Platform highlight rim
    canvas.drawLine(
      Offset(frontPlatX + 8, frontPlatY),
      Offset(frontPlatX + frontPlatW - 8, frontPlatY),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.5,
    );
  }

  /// 6. Luxury Pedestal Showcase
  /// Cylindrical or geometric pedestal, soft beige textured background, professional spotlight effect.
  void _drawLuxuryPedestalShowcase(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Background wall
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFEDE6DC), Color(0xFFDDD2C4)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // Professional overhead conical spotlight
    final spotPath = Path()
      ..moveTo(w * 0.5, 0)
      ..lineTo(w * 0.88, h * 0.90)
      ..lineTo(w * 0.12, h * 0.90)
      ..close();
    canvas.drawPath(
      spotPath,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.0, -0.9),
          radius: 1.1,
          colors: [
            Colors.white.withValues(alpha: 0.42),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // 3D Cylindrical Pedestal
    final pedW = w * 0.56;
    final pedCenter = Offset(w * 0.5, h * 0.72);
    final topRadiusX = pedW / 2.0;
    final topRadiusY = h * 0.065;
    final pedHeight = h * 0.22;

    // Pedestal floor ground shadow
    final baseShadow = Rect.fromCenter(
      center: Offset(pedCenter.dx, pedCenter.dy + pedHeight),
      width: pedW * 1.35,
      height: topRadiusY * 2.2,
    );
    canvas.drawOval(
      baseShadow,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    // Pedestal Cylinder Body
    final bodyPath = Path()
      ..moveTo(pedCenter.dx - topRadiusX, pedCenter.dy)
      ..lineTo(pedCenter.dx - topRadiusX, pedCenter.dy + pedHeight)
      ..arcTo(
        Rect.fromCenter(
          center: Offset(pedCenter.dx, pedCenter.dy + pedHeight),
          width: pedW,
          height: topRadiusY * 2,
        ),
        math.pi,
        -math.pi,
        false,
      )
      ..lineTo(pedCenter.dx + topRadiusX, pedCenter.dy)
      ..close();

    final bodyShader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: const [
        Color(0xFFA19280), // left dark edge
        Color(0xFFE5D9CB), // center highlight
        Color(0xFFC7B9A7), // midtone body
        Color(0xFF8E806E), // right shadow
      ],
      stops: const [0.0, 0.45, 0.75, 1.0],
    ).createShader(Rect.fromLTWH(pedCenter.dx - topRadiusX, pedCenter.dy, pedW, pedHeight));
    canvas.drawPath(bodyPath, Paint()..shader = bodyShader);

    // Pedestal Top Ellipse Face
    final topEllipse = Rect.fromCenter(
      center: pedCenter,
      width: pedW,
      height: topRadiusY * 2,
    );
    final topShader = RadialGradient(
      center: const Alignment(-0.2, -0.4),
      radius: 0.8,
      colors: const [
        Color(0xFFFAF6EF),
        Color(0xFFE0D4C5),
      ],
    ).createShader(topEllipse);
    canvas.drawOval(topEllipse, Paint()..shader = topShader);

    // Rim highlight stroke
    canvas.drawOval(
      topEllipse,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  /// 7. Soft Fabric Draped Studio
  /// Flowing fabric cascades behind product, natural folds and layered fabric textures, nude & warm beige.
  void _drawSoftFabricDrapedStudio(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Studio wall base
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFEBDED2),
    );

    // 4 Layered flowing organic drapery curves
    final folds = [
      {'color1': 0xFFD8C7B8, 'color2': 0xFFBBA795, 'dx': 0.0, 'dy': 0.0},
      {'color1': 0xFFF3E9DF, 'color2': 0xFFD2BFAC, 'dx': w * 0.15, 'dy': h * 0.08},
      {'color1': 0xFFE9DACB, 'color2': 0xFFC7B19D, 'dx': w * 0.32, 'dy': h * 0.16},
      {'color1': 0xFFFAF3EC, 'color2': 0xFFDFCDBC, 'dx': w * 0.50, 'dy': h * 0.25},
    ];

    for (final f in folds) {
      final double dx = (f['dx']! as num).toDouble();
      final path = Path()
        ..moveTo(dx, 0)
        ..cubicTo(dx + w * 0.25, h * 0.35, dx - w * 0.15, h * 0.65, dx + w * 0.40, h)
        ..lineTo(w, h)
        ..lineTo(w, 0)
        ..close();

      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(f['color1']!.toInt()), Color(f['color2']!.toInt())],
        ).createShader(Rect.fromLTWH(0, 0, w, h));
      canvas.drawPath(path, paint);

      // Fold shadow line
      final shadowPath = Path()
        ..moveTo(dx, 0)
        ..cubicTo(dx + w * 0.25, h * 0.35, dx - w * 0.15, h * 0.65, dx + w * 0.40, h);
      canvas.drawPath(
        shadowPath,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.15)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }

    // Floor pooling fabric gradient
    final floorPool = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, const Color(0xFFBFA997).withValues(alpha: 0.4)],
      ).createShader(Rect.fromLTWH(0, h * 0.75, w, h * 0.25));
    canvas.drawRect(Rect.fromLTWH(0, h * 0.75, w, h * 0.25), floorPool);
  }

  /// 8. Wooden Lifestyle Display
  /// Natural wooden tabletop, warm neutral wall, soft daylight and realistic shadows.
  void _drawWoodenLifestyleDisplay(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final tableY = h * 0.66;

    // Neutral Wall with daylight cast
    final wallPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF3EFE9), Color(0xFFE4DDD2)],
      ).createShader(Rect.fromLTWH(0, 0, w, tableY));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, tableY), wallPaint);

    // Diagonal Window Daylight Shadow pattern on wall
    final windowShadow = Path()
      ..moveTo(w * 0.15, 0)
      ..lineTo(w * 0.55, 0)
      ..lineTo(w * 0.35, tableY)
      ..lineTo(w * 0.0, tableY)
      ..close();
    canvas.drawPath(
      windowShadow,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // Natural Oak Wooden Tabletop
    final woodRect = Rect.fromLTWH(0, tableY, w, h - tableY);
    final woodBase = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFCBA983), Color(0xFFB69066)],
      ).createShader(woodRect);
    canvas.drawRect(woodRect, woodBase);

    // Procedural Wood Grain horizontal lines
    final grainPaint = Paint()
      ..color = const Color(0xFF8A653E).withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final grainCount = isThumbnail ? 4 : 8;
    for (int i = 1; i <= grainCount; i++) {
      final y = tableY + (h - tableY) * (i / (grainCount + 1));
      final grainPath = Path()
        ..moveTo(0, y)
        ..quadraticBezierTo(w * 0.35, y - 4, w * 0.70, y + 3)
        ..quadraticBezierTo(w * 0.88, y - 2, w, y);
      canvas.drawPath(grainPath, grainPaint);
    }

    // Wooden edge highlight & drop bevel
    canvas.drawLine(
      Offset(0, tableY),
      Offset(w, tableY),
      Paint()
        ..color = const Color(0xFFECD5B8)
        ..strokeWidth = 1.5,
    );

    final edgeShadow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black.withValues(alpha: 0.25), Colors.transparent],
      ).createShader(Rect.fromLTWH(0, tableY, w, 12));
    canvas.drawRect(Rect.fromLTWH(0, tableY, w, 12), edgeShadow);
  }

  /// 9. Modern Concrete Studio
  /// Architectural light-grey concrete wall, clean display platform, directional studio lighting.
  void _drawModernConcreteStudio(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Concrete Wall with subtle micro-texture
    final wallPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE4E7EB), Color(0xFFCED3DA)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), wallPaint);

    // Architectural Formwork Seam
    canvas.drawLine(
      Offset(0, h * 0.38),
      Offset(w, h * 0.38),
      Paint()
        ..color = const Color(0xFFB5BAC2)
        ..strokeWidth = 1.2,
    );

    // Concrete Plinth / Display Platform Block
    final plinthW = w * 0.74;
    final plinthX = (w - plinthW) / 2.0;
    final plinthTopY = h * 0.69;
    final plinthH = h * 0.22;

    // Concrete Platform Drop Shadow
    final shadowRect = Rect.fromLTWH(plinthX + 16, plinthTopY + 14, plinthW, plinthH);
    canvas.drawRRect(
      RRect.fromRectAndRadius(shadowRect, const Radius.circular(4)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // Plinth Top Surface
    final topRect = Rect.fromLTWH(plinthX, plinthTopY, plinthW, plinthH * 0.35);
    final topPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF0F3F7), Color(0xFFDFE3E8)],
      ).createShader(topRect);
    canvas.drawRect(topRect, topPaint);

    // Plinth Front Face
    final frontRect = Rect.fromLTWH(plinthX, plinthTopY + plinthH * 0.35, plinthW, plinthH * 0.65);
    final frontPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFB9BFC7), Color(0xFFA1A8B2)],
      ).createShader(frontRect);
    canvas.drawRect(frontRect, frontPaint);

    // Clean Chamfer Highlights
    canvas.drawLine(
      Offset(plinthX, plinthTopY),
      Offset(plinthX + plinthW, plinthTopY),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.5,
    );
  }

  /// 10. Luxury Black Display Studio
  /// Deep charcoal textured backdrop, matte black display platform, controlled studio spotlight.
  void _drawLuxuryBlackDisplayStudio(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Deep Obsidian / Charcoal Textured Backdrop
    final bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0.0, -0.4),
        radius: 0.9,
        colors: [Color(0xFF25252A), Color(0xFF111113)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // Focused studio spotlight beam
    final spotPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.3),
        radius: 0.8,
        colors: [
          Colors.white.withValues(alpha: 0.14),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), spotPaint);

    // Matte Black Display Podium Platform
    final podW = w * 0.64;
    final podCenter = Offset(w * 0.5, h * 0.72);
    final radX = podW / 2.0;
    final radY = h * 0.07;
    final podH = h * 0.16;

    // Shadow below podium
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(podCenter.dx, podCenter.dy + podH + 4),
        width: podW * 1.25,
        height: radY * 2.0,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.65)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );

    // Front edge of podium
    final frontPath = Path()
      ..moveTo(podCenter.dx - radX, podCenter.dy)
      ..lineTo(podCenter.dx - radX, podCenter.dy + podH)
      ..arcTo(
        Rect.fromCenter(center: Offset(podCenter.dx, podCenter.dy + podH), width: podW, height: radY * 2),
        math.pi,
        -math.pi,
        false,
      )
      ..lineTo(podCenter.dx + radX, podCenter.dy)
      ..close();

    final frontShader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: const [Color(0xFF1E1E23), Color(0xFF32323A), Color(0xFF18181C)],
    ).createShader(Rect.fromLTWH(podCenter.dx - radX, podCenter.dy, podW, podH));
    canvas.drawPath(frontPath, Paint()..shader = frontShader);

    // Top surface ellipse
    final topRect = Rect.fromCenter(center: podCenter, width: podW, height: radY * 2);
    final topShader = RadialGradient(
      center: const Alignment(0.0, -0.2),
      radius: 0.75,
      colors: const [Color(0xFF383842), Color(0xFF222228)],
    ).createShader(topRect);
    canvas.drawOval(topRect, Paint()..shader = topShader);

    // Titanium rim highlight
    canvas.drawOval(
      topRect,
      Paint()
        ..color = const Color(0xFF686878).withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  /// 11. Premium Glass Display
  /// Transparent or frosted glass platform, subtle neutral background, soft reflections & realistic lighting.
  void _drawPremiumGlassDisplay(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Neutral refined background sweep
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF1ECE5), Color(0xFFDFD7CC)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // Diffuse glass shadow on surface beneath
    final glassW = w * 0.72;
    final glassX = (w - glassW) / 2.0;
    final glassY = h * 0.70;
    final glassH = h * 0.045;

    final shadowRect = Rect.fromLTWH(glassX, glassY + 22, glassW, 16);
    canvas.drawOval(
      shadowRect,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // Translucent Frosted Glass Plate
    final glassRect = Rect.fromLTWH(glassX, glassY, glassW, glassH);
    final glassPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.55),
          const Color(0xFFD6E8ED).withValues(alpha: 0.45),
        ],
      ).createShader(glassRect);
    canvas.drawRRect(RRect.fromRectAndRadius(glassRect, const Radius.circular(4)), glassPaint);

    // Refractive cyan/aquamarine tinted edge bevel
    canvas.drawRRect(
      RRect.fromRectAndRadius(glassRect, const Radius.circular(4)),
      Paint()
        ..color = const Color(0xFF90C2CE).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Specular highlight gleam line along top rim
    canvas.drawLine(
      Offset(glassX + 6, glassY),
      Offset(glassX + glassW - 6, glassY),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.8,
    );
  }

  /// 12. Minimal Lifestyle Shelf
  /// Modern built-in display shelf, neutral textured wall, multiple levels & subtle depth.
  void _drawMinimalLifestyleShelf(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Background plaster wall
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFECE7E0),
    );

    // Recessed Niche Alcove
    final nicheRect = Rect.fromLTWH(w * 0.10, h * 0.14, w * 0.80, h * 0.76);
    final nicheShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: const [Color(0xFFDDD5C8), Color(0xFFCEC4B4)],
    ).createShader(nicheRect);
    canvas.drawRRect(RRect.fromRectAndRadius(nicheRect, const Radius.circular(8)), Paint()..shader = nicheShader);

    // Alcove top inner shadow
    final topShadow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black.withValues(alpha: 0.22), Colors.transparent],
      ).createShader(Rect.fromLTWH(w * 0.10, h * 0.14, w * 0.80, 24));
    canvas.drawRect(Rect.fromLTWH(w * 0.10, h * 0.14, w * 0.80, 24), topShadow);

    // Floating Shelf Platform Slab
    final shelfY = h * 0.70;
    final shelfW = w * 0.88;
    final shelfX = (w - shelfW) / 2.0;
    final shelfThickness = h * 0.055;

    // Shelf bottom shadow
    final shelfShadow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black.withValues(alpha: 0.26), Colors.transparent],
      ).createShader(Rect.fromLTWH(shelfX, shelfY + shelfThickness, shelfW, 20));
    canvas.drawRect(Rect.fromLTWH(shelfX, shelfY + shelfThickness, shelfW, 20), shelfShadow);

    // Shelf Slab Top
    final shelfTopRect = Rect.fromLTWH(shelfX, shelfY, shelfW, shelfThickness * 0.5);
    final shelfTopPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF7F4EE), Color(0xFFE8E2D6)],
      ).createShader(shelfTopRect);
    canvas.drawRect(shelfTopRect, shelfTopPaint);

    // Shelf Front Apron
    final shelfFrontRect = Rect.fromLTWH(shelfX, shelfY + shelfThickness * 0.5, shelfW, shelfThickness * 0.5);
    final shelfFrontPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFC9BFB0), Color(0xFFB5AA9A)],
      ).createShader(shelfFrontRect);
    canvas.drawRect(shelfFrontRect, shelfFrontPaint);

    // Shelf rim highlight
    canvas.drawLine(
      Offset(shelfX, shelfY),
      Offset(shelfX + shelfW, shelfY),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.5,
    );
  }

  // ════════════════════════════════════════════════════════════
  // CLASSIC STUDIO PAINTER METHODS
  // ════════════════════════════════════════════════════════════

  void _drawCleanWhiteStudio(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFAFAFA), Color(0xFFFFFFFF), Color(0xFFF3F3F5)],
        stops: [0.0, 0.65, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    final lightPaint = Paint()
      ..shader = RadialGradient(
        colors: [Colors.white, Colors.white.withValues(alpha: 0.0)],
      ).createShader(Rect.fromCircle(center: Offset(w * 0.5, h * 0.35), radius: w * 0.65));
    canvas.drawCircle(Offset(w * 0.5, h * 0.35), w * 0.65, lightPaint);

    final linePaint = Paint()
      ..color = const Color(0xFFE0E0E0).withValues(alpha: 0.4)
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, h * 0.72), Offset(w, h * 0.72), linePaint);
  }

  void _drawStudioSweep(Canvas canvas, Size size, Color topColor, Color bottomColor) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);

    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, bottomColor],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    final lightPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.2, -0.4),
        radius: 0.8,
        colors: [Colors.white.withValues(alpha: 0.5), Colors.white.withValues(alpha: 0.0)],
      ).createShader(rect);
    canvas.drawRect(rect, lightPaint);

    final linePaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.05)
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(0, h * 0.70), Offset(w, h * 0.70), linePaint);
  }

  void _drawNeutralBackdrop(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF8F7FA), Color(0xFFEFECE9), Color(0xFFE4E1EA)],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  void _drawSoftGradient(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF2F4F7), Color(0xFFE8ECF2), Color(0xFFDEE4EB)],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  void _drawModernInterior(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final wallPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFAF7F2), Color(0xFFEFEAE2)],
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.70));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.70), wallPaint);

    final floorPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFE0D8CE), Color(0xFFC7BBAE)],
      ).createShader(Rect.fromLTWH(0, h * 0.70, w, h * 0.30));
    canvas.drawRect(Rect.fromLTWH(0, h * 0.70, w, h * 0.30), floorPaint);

    canvas.drawLine(
      Offset(0, h * 0.70),
      Offset(w, h * 0.70),
      Paint()
        ..color = const Color(0xFF8D8173).withValues(alpha: 0.4)
        ..strokeWidth = 2.0,
    );
  }

  void _drawLuxuryDisplay(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);

    final bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0.0, -0.2),
        radius: 0.9,
        colors: [Color(0xFF32303A), Color(0xFF1B1A20)],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    final spotPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.3),
        radius: 0.6,
        colors: [
          Colors.white.withValues(alpha: 0.15),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, spotPaint);
  }

  void _drawAestheticTabletop(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final wallPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF9F7F5), Color(0xFFEDE7E1)],
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.68));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.68), wallPaint);

    final tableRect = Rect.fromLTWH(0, h * 0.68, w, h * 0.32);
    final tablePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF0E5DB), Color(0xFFDCC8B6)],
      ).createShader(tableRect);
    canvas.drawRect(tableRect, tablePaint);

    canvas.drawLine(
      Offset(0, h * 0.68),
      Offset(w, h * 0.68),
      Paint()
        ..color = const Color(0xFFB39F8C)
        ..strokeWidth = 1.5,
    );
  }

  void _drawDaylightSetting(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFFDF8), Color(0xFFFBF4E8), Color(0xFFF1E6D4)],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);
  }

  void _drawShelfDisplay(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFF5F3F6),
    );

    final shelfY = h * 0.72;
    final shelfRect = Rect.fromLTWH(0, shelfY, w, 18);
    canvas.drawRect(
      shelfRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFE2DEE6)],
        ).createShader(shelfRect),
    );

    canvas.drawRect(
      Rect.fromLTWH(0, shelfY + 18, w, 16),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black.withValues(alpha: 0.18), Colors.transparent],
        ).createShader(Rect.fromLTWH(0, shelfY + 18, w, 16)),
    );
  }

  void _drawPodiumStage(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFECEFF3)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    final podiumCenter = Offset(w * 0.5, h * 0.74);
    final podiumW = w * 0.65;
    final podiumH = h * 0.14;

    canvas.drawOval(
      Rect.fromCenter(center: podiumCenter, width: podiumW, height: podiumH),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFDEE3EA)],
        ).createShader(Rect.fromCenter(center: podiumCenter, width: podiumW, height: podiumH)),
    );
  }

  void _drawLuxuryBrand(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF201E24), Color(0xFF2E2A34), Color(0xFF19171C)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  void _drawEcommerceCatalogue(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }

  void _drawPromotionalSetup(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEFF2EE), Color(0xFFDFE6DD)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  void _drawShowcaseRiser(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFAFAFA), Color(0xFFE5E9EE)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  void _drawStoneTexture(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEDE8DF), Color(0xFFDDD5C7)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  void _drawMarbleSurface(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFAF9F6), Color(0xFFF1EFEA)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    final veinPaint = Paint()
      ..color = const Color(0xFFBDB5A8).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final path = Path()
      ..moveTo(0, h * 0.4)
      ..quadraticBezierTo(w * 0.4, h * 0.6, w * 0.8, h * 0.5)
      ..quadraticBezierTo(w * 0.9, h * 0.7, w, h * 0.8);
    canvas.drawPath(path, veinPaint);
  }

  void _drawWoodPlanks(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFDECAAA), Color(0xFFC0A278)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  void _drawConcreteTexture(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE2E4E8), Color(0xFFCED2D7)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  @override
  bool shouldRepaint(covariant ProductBackgroundPainter oldDelegate) {
    return oldDelegate.background.id != background.id ||
        oldDelegate.isThumbnail != isThumbnail;
  }
}

/// Renders a realistic contact drop shadow beneath the product
class ProductContactShadowPainter extends CustomPainter {
  final double intensity;
  final double scale;
  final Offset offset;

  ProductContactShadowPainter({
    required this.intensity,
    this.scale = 1.0,
    this.offset = Offset.zero,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (intensity <= 0.0) return;

    final w = size.width;
    final h = size.height;

    // Shadow position at the base of the product
    final shadowCenter = Offset(
      w * 0.5 + offset.dx,
      h * 0.74 + offset.dy,
    );

    final rx = (w * 0.32) * scale;
    final ry = (h * 0.045) * scale;

    // Soft outer ground shadow
    final outerPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.black.withValues(alpha: (0.35 * intensity).clamp(0.0, 1.0)),
          Colors.black.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCenter(center: shadowCenter, width: rx * 2.2, height: ry * 2.8));
    canvas.drawOval(
      Rect.fromCenter(center: shadowCenter, width: rx * 2.2, height: ry * 2.8),
      outerPaint,
    );

    // Crisp inner contact occlusion shadow
    final innerPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.black.withValues(alpha: (0.60 * intensity).clamp(0.0, 1.0)),
          Colors.black.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCenter(center: shadowCenter, width: rx * 1.2, height: ry * 1.5));
    canvas.drawOval(
      Rect.fromCenter(center: shadowCenter, width: rx * 1.2, height: ry * 1.5),
      innerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant ProductContactShadowPainter oldDelegate) {
    return oldDelegate.intensity != intensity ||
        oldDelegate.scale != scale ||
        oldDelegate.offset != offset;
  }
}
