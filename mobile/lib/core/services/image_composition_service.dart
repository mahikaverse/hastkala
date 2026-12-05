import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path_provider/path_provider.dart';

import '../models/product_background.dart';
import '../widgets/product_background_painter.dart';
import 'api_config.dart';

class ImageCompositionService {
  static final ImageCompositionService _instance = ImageCompositionService._internal();
  factory ImageCompositionService() => _instance;
  ImageCompositionService._internal();

  /// Removes background from a local image file using backend AI endpoint
  Future<Map<String, dynamic>> removeBackground(String imagePath) async {
    try {
      final file = File(imagePath);
      final bytes = await file.readAsBytes();

      http.StreamedResponse? response;
      for (final host in ApiConfig.candidateUrls) {
        try {
          final uri = Uri.parse('$host/api/ai/enhance-image');
          final request = http.MultipartRequest('POST', uri);
          request.files.add(
            http.MultipartFile.fromBytes(
              'file',
              bytes,
              filename: 'photo.jpg',
              contentType: MediaType('image', 'jpeg'),
            ),
          );
          final res = await request.send().timeout(const Duration(seconds: 90));
          if (res.statusCode == 200) {
            response = res;
            break;
          }
        } catch (_) {
          continue;
        }
      }

      if (response != null && response.statusCode == 200) {
        final body = await response.stream.bytesToString();
        final data = jsonDecode(body) as Map<String, dynamic>;
        if (data['success'] == true) {
          return {
            'success': true,
            'transparentBase64': data['transparent_image'],
            'enhancedBase64': data['enhanced_image'],
            'originalBase64': data['original_image'],
          };
        }
      }
    } catch (e) {
      debugPrint('[IMAGE COMPOSITION] Background removal error: $e');
    }

    // Fallback: return success false so caller can use original image
    return {
      'success': false,
      'transparentBase64': null,
      'enhancedBase64': null,
      'originalBase64': null,
    };
  }

  /// Builds a ColorFilter matrix for real-time studio relighting & warmth preview.
  /// Preserves 100% original product colours by default (when sliders are neutral).
  static ColorFilter buildLightingColorFilter({
    required double lightingIntensity,
    required double warmth,
    required ProductBackground background,
    String lightingPreset = 'soft_studio',
  }) {
    final effWarm = warmth.clamp(-1.0, 1.0);
    final li = lightingIntensity.clamp(0.5, 1.5);
    if ((li - 1.0).abs() < 0.01 && effWarm.abs() < 0.01) {
      return const ColorFilter.matrix(<double>[
        1, 0, 0, 0, 0,
        0, 1, 0, 0, 0,
        0, 0, 1, 0, 0,
        0, 0, 0, 1, 0,
      ]);
    }

    final rGain = li * (1.0 + effWarm * 0.08);
    final gGain = li;
    final bGain = li * (1.0 - effWarm * 0.08);

    return ColorFilter.matrix(<double>[
      rGain, 0, 0, 0, 0,
      0, gGain, 0, 0, 0,
      0, 0, bGain, 0, 0,
      0, 0, 0, 1, 0,
    ]);
  }

  /// Calls backend AI Scene Generation (/api/ai/generate-scene) to generate a
  /// realistic editorial photography environment tailored to the product while
  /// preserving 100% of the original product cutout.
  Future<Map<String, dynamic>?> generateAIScene({
    required Uint8List subjectBytes,
    String category = '',
    int seed = 42,
    double shadowIntensity = 0.82,
    int outputSize = 1080,
  }) async {
    try {
      for (final host in ApiConfig.candidateUrls) {
        try {
          final uri = Uri.parse('$host/api/ai/generate-scene');
          final req = http.MultipartRequest('POST', uri);
          req.files.add(http.MultipartFile.fromBytes(
            'file',
            subjectBytes,
            filename: 'subject.png',
            contentType: MediaType('image', 'png'),
          ));
          req.fields.addAll({
            'category': category,
            'seed': seed.toString(),
            'shadow_intensity': shadowIntensity.toStringAsFixed(2),
            'output_size': outputSize.toString(),
          });

          final res = await req.send().timeout(const Duration(seconds: 30));
          if (res.statusCode == 200) {
            final body = await res.stream.bytesToString();
            final data = jsonDecode(body) as Map<String, dynamic>;
            if (data['success'] == true && data['generated_image'] != null) {
              final rawGen = data['generated_image'].toString();
              final genB64 = rawGen.contains(',') ? rawGen.split(',').last : rawGen;
              final generatedBytes = base64Decode(genB64);

              String? bgPath;
              if (data['scene_background_image'] != null) {
                final rawBg = data['scene_background_image'].toString();
                final bgB64 = rawBg.contains(',') ? rawBg.split(',').last : rawBg;
                final bgBytes = base64Decode(bgB64);
                final dir = await getApplicationDocumentsDirectory();
                final editDir = Directory('${dir.path}/product_studio_edits');
                if (!await editDir.exists()) {
                  await editDir.create(recursive: true);
                }
                final bgFile = File('${editDir.path}/ai_scene_bg_${DateTime.now().millisecondsSinceEpoch}.jpg');
                await bgFile.writeAsBytes(bgBytes);
                bgPath = bgFile.path;
              }

              return {
                'generatedBytes': generatedBytes,
                'sceneBackgroundPath': bgPath,
                'scenePrompt': data['scene_prompt']?.toString(),
                'aiModel': data['ai_model']?.toString(),
              };
            }
          }
        } catch (_) {
          continue;
        }
      }
    } catch (e) {
      debugPrint('[IMAGE COMPOSITION] AI scene generation error: $e');
    }
    return null;
  }

  /// Calls backend AI Scene Harmonization (/api/ai/harmonize-scene) to blend
  /// the product cutout realistically into the selected studio/custom background.
  Future<Uint8List?> harmonizeScene({
    required Uint8List subjectBytes,
    required ProductBackground background,
    double shadowIntensity = 0.75,
    double lightingIntensity = 1.0,
    double warmth = 0.0,
    String lightingPreset = 'soft_studio',
    bool enableReflection = false,
    Offset position = Offset.zero,
    double scale = 1.0,
    double rotation = 0.0,
    int outputSize = 1080,
  }) async {
    try {
      String toHex(Color c) {
        final argb = c.toARGB32();
        return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      }

      final topColor = background.colors.isNotEmpty ? toHex(background.colors.first) : '#EFE6DD';
      final botColor = background.colors.length > 1 ? toHex(background.colors.last) : topColor;

      // Render the exact studio background (with all elements like curtains,
      // marble, tables, arches, shelves, etc.) or read custom image bytes.
      Uint8List? renderedBgBytes;
      if (background.isCustomImage) {
        renderedBgBytes = await File(background.customImagePath!).readAsBytes();
      } else if (!background.isTransparent && !background.isOriginal) {
        renderedBgBytes = await _renderBackgroundToPng(background, outputSize);
      }

      for (final host in ApiConfig.candidateUrls) {
        try {
          final uri = Uri.parse('$host/api/ai/harmonize-scene');
          final req = http.MultipartRequest('POST', uri);
          req.files.add(http.MultipartFile.fromBytes(
            'file',
            subjectBytes,
            filename: 'subject.png',
            contentType: MediaType('image', 'png'),
          ));
          if (renderedBgBytes != null && renderedBgBytes.isNotEmpty) {
            req.files.add(http.MultipartFile.fromBytes(
              'bg_file',
              renderedBgBytes,
              filename: background.isCustomImage ? 'bg.jpg' : 'bg.png',
              contentType: MediaType('image', background.isCustomImage ? 'jpeg' : 'png'),
            ));
          }
          req.fields.addAll({
            'bg_top_color': topColor,
            'bg_bottom_color': botColor,
            'shadow_intensity': shadowIntensity.toStringAsFixed(2),
            'lighting_intensity': lightingIntensity.toStringAsFixed(2),
            'warmth': warmth.toStringAsFixed(2),
            'lighting_preset': lightingPreset,
            'enable_reflection': enableReflection.toString(),
            'scale': scale.toStringAsFixed(3),
            'offset_x': position.dx.toStringAsFixed(2),
            'offset_y': position.dy.toStringAsFixed(2),
            'rotation': rotation.toStringAsFixed(4),
            'output_size': outputSize.toString(),
          });

          final res = await req.send().timeout(const Duration(seconds: 20));
          if (res.statusCode == 200) {
            final body = await res.stream.bytesToString();
            final data = jsonDecode(body) as Map<String, dynamic>;
            if (data['success'] == true && data['harmonized_image'] != null) {
              final raw = data['harmonized_image'].toString();
              final b64 = raw.contains(',') ? raw.split(',').last : raw;
              return base64Decode(b64);
            }
          }
        } catch (_) {
          continue;
        }
      }
    } catch (e) {
      debugPrint('[IMAGE COMPOSITION] Backend harmonize error: $e');
    }
    return null;
  }

  Future<Uint8List?> _renderBackgroundToPng(ProductBackground background, int sizePx) async {
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, sizePx.toDouble(), sizePx.toDouble()),
      );
      final bgPainter = ProductBackgroundPainter(background: background);
      bgPainter.paint(canvas, Size(sizePx.toDouble(), sizePx.toDouble()));
      final picture = recorder.endRecording();
      final img = await picture.toImage(sizePx, sizePx);
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('[IMAGE COMPOSITION] Render bg painter error: $e');
      return null;
    }
  }

  /// Loads saved studio project sidecar so user can reopen a saved image and
  /// change its background without losing the original cutout.
  Future<Map<String, dynamic>?> loadStudioProject(String imagePath) async {
    try {
      final sidecar = File('$imagePath.studio.json');
      if (!await sidecar.exists()) return null;
      final data = jsonDecode(await sidecar.readAsString()) as Map<String, dynamic>;
      Uint8List? cutoutBytes;
      final cutoutPath = data['cutoutPath']?.toString();
      if (cutoutPath != null && cutoutPath.isNotEmpty) {
        final f = File(cutoutPath);
        if (await f.exists()) {
          cutoutBytes = await f.readAsBytes();
        }
      }
      data['cutoutBytes'] = cutoutBytes;
      return data;
    } catch (_) {
      return null;
    }
  }

  /// Composites a transparent or original product image over the selected background
  /// using AI scene harmonization (or controlled local relighting fallback) and
  /// saves the high-resolution result + cutout sidecar.
  Future<String> compositeAndSave({
    required String originalPath,
    Uint8List? transparentBytes,
    Uint8List? preHarmonizedBytes,
    required ProductBackground background,
    Offset position = Offset.zero,
    double scale = 1.0,
    double rotation = 0.0,
    double? shadowIntensity,
    double lightingIntensity = 1.0,
    double warmth = 0.0,
    String lightingPreset = 'soft_studio',
    bool enableReflection = false,
    int outputWidth = 1080,
    int outputHeight = 1080,
  }) async {
    // If user chose plain original without edits, return original
    if (background.isOriginal &&
        position == Offset.zero &&
        scale == 1.0 &&
        rotation == 0.0 &&
        lightingIntensity == 1.0 &&
        warmth == 0.0) {
      return originalPath;
    }

    final effShadow = shadowIntensity ?? background.shadowIntensity;

    try {
      final dir = await getApplicationDocumentsDirectory();
      final editDir = Directory('${dir.path}/product_studio_edits');
      if (!await editDir.exists()) {
        await editDir.create(recursive: true);
      }
      final timestamp = DateTime.now().millisecondsSinceEpoch;

      // Persist lossless transparent cutout so user can reopen and re-edit anytime
      String? savedCutoutPath;
      if (transparentBytes != null && transparentBytes.isNotEmpty) {
        final cutoutFile = File('${editDir.path}/cutout_$timestamp.png');
        await cutoutFile.writeAsBytes(transparentBytes);
        savedCutoutPath = cutoutFile.path;
      }

      // If the user already previewed and approved the exact harmonized image,
      // save those exact bytes without regenerating or altering them.
      if (preHarmonizedBytes != null && preHarmonizedBytes.isNotEmpty) {
        final savedFile = File('${editDir.path}/hastkala_studio_${timestamp}_${background.id}.jpg');
        await savedFile.writeAsBytes(preHarmonizedBytes);
        await _writeStudioSidecar(
          savedPath: savedFile.path,
          originalPath: originalPath,
          cutoutPath: savedCutoutPath,
          backgroundId: background.id,
          shadowIntensity: effShadow,
          lightingIntensity: lightingIntensity,
          warmth: warmth,
          lightingPreset: lightingPreset,
          enableReflection: enableReflection,
          scale: scale,
          position: position,
          rotation: rotation,
        );
        return savedFile.path;
      }

      // Try backend AI Scene Harmonization first when a scene background is selected
      if (!background.isTransparent && !background.isOriginal && transparentBytes != null) {
        final harmonizedBytes = await harmonizeScene(
          subjectBytes: transparentBytes,
          background: background,
          shadowIntensity: effShadow,
          lightingIntensity: lightingIntensity,
          warmth: warmth,
          lightingPreset: lightingPreset,
          enableReflection: enableReflection,
          position: position,
          scale: scale,
          rotation: rotation,
          outputSize: outputWidth,
        );
        if (harmonizedBytes != null && harmonizedBytes.isNotEmpty) {
          final savedFile = File('${editDir.path}/hastkala_studio_${timestamp}_${background.id}.jpg');
          await savedFile.writeAsBytes(harmonizedBytes);
          await _writeStudioSidecar(
            savedPath: savedFile.path,
            originalPath: originalPath,
            cutoutPath: savedCutoutPath,
            backgroundId: background.id,
            shadowIntensity: effShadow,
            lightingIntensity: lightingIntensity,
            warmth: warmth,
            lightingPreset: lightingPreset,
            enableReflection: enableReflection,
            scale: scale,
            position: position,
            rotation: rotation,
          );
          return savedFile.path;
        }
      }

      // Controlled local compositing + ColorFilter relighting fallback
      final Uint8List subjectBytes = transparentBytes ?? await File(originalPath).readAsBytes();
      final codec = await ui.instantiateImageCodec(subjectBytes);
      final frame = await codec.getNextFrame();
      final ui.Image subjectImage = frame.image;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, outputWidth.toDouble(), outputHeight.toDouble()),
      );
      final size = Size(outputWidth.toDouble(), outputHeight.toDouble());

      // 1. Draw Background
      if (background.isCustomImage) {
        final bgBytes = await File(background.customImagePath!).readAsBytes();
        final bgCodec = await ui.instantiateImageCodec(bgBytes);
        final bgFrame = await bgCodec.getNextFrame();
        final ui.Image bgImg = bgFrame.image;

        final srcAspect = bgImg.width / bgImg.height;
        final dstAspect = outputWidth / outputHeight;
        Rect srcRect;
        if (srcAspect > dstAspect) {
          final cropW = bgImg.height * dstAspect;
          srcRect = Rect.fromLTWH((bgImg.width - cropW) / 2, 0, cropW, bgImg.height.toDouble());
        } else {
          final cropH = bgImg.width / dstAspect;
          srcRect = Rect.fromLTWH(0, (bgImg.height - cropH) / 2, bgImg.width.toDouble(), cropH);
        }
        canvas.drawImageRect(
          bgImg,
          srcRect,
          Rect.fromLTWH(0, 0, outputWidth.toDouble(), outputHeight.toDouble()),
          Paint()..filterQuality = FilterQuality.high,
        );
      } else if (!background.isTransparent) {
        final bgPainter = ProductBackgroundPainter(background: background);
        bgPainter.paint(canvas, size);
      }

      // 2. Compute Product Placement (consistent 80% framing) & Grounded Shadow
      final double targetMaxW = outputWidth * 0.80 * scale;
      final double targetMaxH = outputHeight * 0.80 * scale;

      final double scaleFactor = math.min(
        targetMaxW / subjectImage.width,
        targetMaxH / subjectImage.height,
      );

      final double drawW = subjectImage.width * scaleFactor;
      final double drawH = subjectImage.height * scaleFactor;

      final double drawX = (outputWidth - drawW) / 2.0 + (position.dx * (outputWidth / 350.0));
      final double drawY = (outputHeight - drawH) / 2.0 + (position.dy * (outputHeight / 350.0));

      final srcRect = Rect.fromLTWH(
        0,
        0,
        subjectImage.width.toDouble(),
        subjectImage.height.toDouble(),
      );
      final dstRect = Rect.fromLTWH(drawX, drawY, drawW, drawH);

      // Draw Realistic Contact Shadow + Ambient Occlusion directly under dstRect.bottom
      if (!background.isTransparent && !background.isOriginal && effShadow > 0) {
        final contactRect = Rect.fromCenter(
          center: Offset(dstRect.center.dx, dstRect.bottom - 2),
          width: drawW * 0.88,
          height: math.max(18.0, drawH * 0.12),
        );
        final castRect = Rect.fromCenter(
          center: Offset(dstRect.center.dx + 10, dstRect.bottom + 4),
          width: drawW * 1.02,
          height: math.max(28.0, drawH * 0.18),
        );
        canvas.drawOval(
          castRect,
          Paint()
            ..color = Colors.black.withValues(alpha: (0.22 * effShadow).clamp(0.0, 0.45))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
        );
        canvas.drawOval(
          contactRect,
          Paint()
            ..color = Colors.black.withValues(alpha: (0.42 * effShadow).clamp(0.0, 0.70))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
        );
      }

      // 3. Draw Product Subject with ColorFilter relighting & temperature matching

      final paint = Paint()
        ..filterQuality = FilterQuality.high
        ..colorFilter = background.isOriginal
            ? null
            : buildLightingColorFilter(
                lightingIntensity: lightingIntensity,
                warmth: warmth,
                background: background,
                lightingPreset: lightingPreset,
              );

      if (rotation != 0.0) {
        canvas.save();
        final center = dstRect.center;
        canvas.translate(center.dx, center.dy);
        canvas.rotate(rotation);
        canvas.translate(-center.dx, -center.dy);
        canvas.drawImageRect(subjectImage, srcRect, dstRect, paint);
        canvas.restore();
      } else {
        canvas.drawImageRect(subjectImage, srcRect, dstRect, paint);
      }

      final picture = recorder.endRecording();
      final finalImage = await picture.toImage(outputWidth, outputHeight);
      final byteData = await finalImage.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        final extension = background.isTransparent ? 'png' : 'jpg';
        final savedFile = File('${editDir.path}/hastkala_studio_${timestamp}_${background.id}.$extension');
        await savedFile.writeAsBytes(byteData.buffer.asUint8List());
        await _writeStudioSidecar(
          savedPath: savedFile.path,
          originalPath: originalPath,
          cutoutPath: savedCutoutPath,
          backgroundId: background.id,
          shadowIntensity: effShadow,
          lightingIntensity: lightingIntensity,
          warmth: warmth,
          lightingPreset: lightingPreset,
          enableReflection: enableReflection,
          scale: scale,
          position: position,
          rotation: rotation,
        );
        return savedFile.path;
      }
    } catch (e) {
      debugPrint('[IMAGE COMPOSITION] Composition failed: $e');
    }

    return originalPath;
  }

  Future<void> _writeStudioSidecar({
    required String savedPath,
    required String originalPath,
    required String? cutoutPath,
    required String backgroundId,
    required double shadowIntensity,
    required double lightingIntensity,
    required double warmth,
    required String lightingPreset,
    required bool enableReflection,
    required double scale,
    required Offset position,
    required double rotation,
  }) async {
    try {
      final sidecar = File('$savedPath.studio.json');
      await sidecar.writeAsString(jsonEncode({
        'originalPath': originalPath,
        'cutoutPath': cutoutPath,
        'backgroundId': backgroundId,
        'shadowIntensity': shadowIntensity,
        'lightingIntensity': lightingIntensity,
        'warmth': warmth,
        'lightingPreset': lightingPreset,
        'enableReflection': enableReflection,
        'scale': scale,
        'dx': position.dx,
        'dy': position.dy,
        'rotation': rotation,
      }));
    } catch (_) {}
  }
}
