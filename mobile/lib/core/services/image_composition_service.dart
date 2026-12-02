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
          final res = await request.send().timeout(const Duration(seconds: 15));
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

  /// Composites a transparent or original product image over the selected background
  /// and saves the high-resolution result to a separate file.
  /// Original image is preserved and never overwritten.
  Future<String> compositeAndSave({
    required String originalPath,
    Uint8List? transparentBytes,
    required ProductBackground background,
    Offset position = Offset.zero,
    double scale = 1.0,
    double rotation = 0.0,
    int outputWidth = 1080,
    int outputHeight = 1080,
  }) async {
    // If user chose plain original without edits, return original
    if (background.isOriginal && position == Offset.zero && scale == 1.0 && rotation == 0.0) {
      return originalPath;
    }

    try {
      // Decode product subject image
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

        // Aspect-fill (BoxFit.cover)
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

        if (background.shadowIntensity > 0) {
          final shadowPainter = ProductContactShadowPainter(
            intensity: background.shadowIntensity,
            scale: scale,
            offset: Offset(
              position.dx * (outputWidth / 350.0),
              position.dy * (outputHeight / 350.0),
            ),
          );
          shadowPainter.paint(canvas, size);
        }
      } else if (!background.isTransparent) {
        final bgPainter = ProductBackgroundPainter(background: background);
        bgPainter.paint(canvas, size);

        // 2. Draw Realistic Ground Shadow
        if (background.shadowIntensity > 0) {
          final shadowPainter = ProductContactShadowPainter(
            intensity: background.shadowIntensity,
            scale: scale,
            offset: Offset(
              position.dx * (outputWidth / 350.0),
              position.dy * (outputHeight / 350.0),
            ),
          );
          shadowPainter.paint(canvas, size);
        }
      }

      // 3. Draw Product Subject on top
      final double targetMaxW = outputWidth * 0.75 * scale;
      final double targetMaxH = outputHeight * 0.75 * scale;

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

      final paint = Paint()..filterQuality = FilterQuality.high;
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

      // Finish picture & encode image
      final picture = recorder.endRecording();
      final finalImage = await picture.toImage(outputWidth, outputHeight);
      final byteData = await finalImage.toByteData(
        format: background.isTransparent ? ui.ImageByteFormat.png : ui.ImageByteFormat.png,
      );

      if (byteData != null) {
        final dir = await getApplicationDocumentsDirectory();
        final editDir = Directory('${dir.path}/product_studio_edits');
        if (!await editDir.exists()) {
          await editDir.create(recursive: true);
        }

        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final extension = background.isTransparent ? 'png' : 'jpg';
        final savedFile = File('${editDir.path}/rack_studio_${timestamp}_${background.id}.$extension');
        await savedFile.writeAsBytes(byteData.buffer.asUint8List());

        return savedFile.path;
      }
    } catch (e) {
      debugPrint('[IMAGE COMPOSITION] Composition failed: $e');
    }

    return originalPath;
  }
}
