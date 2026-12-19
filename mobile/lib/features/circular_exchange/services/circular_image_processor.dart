import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class CircularImageProcessor {
  /// Lightweight, appearance-preserving image enhancement off the main thread:
  /// - Corrects EXIF orientation
  /// - Resizes max dimension to 1280px
  /// - Gently improves brightness & contrast
  /// - Applies subtle sharpness
  /// - Compresses to JPEG (quality 82)
  /// Does NOT remove background or alter actual material appearance.
  static Future<File> enhanceAndCompress(File inputFile) async {
    final bytes = await inputFile.readAsBytes();
    final processedBytes = await compute(_processBytes, bytes);

    final dir = await getTemporaryDirectory();
    final outPath =
        '${dir.path}/ce_enhanced_${DateTime.now().microsecondsSinceEpoch}.jpg';
    final outFile = File(outPath);
    await outFile.writeAsBytes(processedBytes, flush: true);
    return outFile;
  }

  static Uint8List _processBytes(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return rawBytes;

    var image = img.bakeOrientation(decoded);

    const maxDim = 960;
    if (image.width > maxDim || image.height > maxDim) {
      if (image.width >= image.height) {
        image = img.copyResize(image, width: maxDim);
      } else {
        image = img.copyResize(image, height: maxDim);
      }
    }

    // Gentle brightness/contrast adjustment for inspection clarity
    image = img.adjustColor(
      image,
      brightness: 1.03,
      contrast: 1.06,
    );

    // Subtle 3x3 sharpening kernel
    image = img.convolution(
      image,
      filter: [
        0, -0.2, 0,
        -0.2, 1.8, -0.2,
        0, -0.2, 0,
      ],
    );

    return Uint8List.fromList(img.encodeJpg(image, quality: 75));
  }

  /// Suggest up to 3 visible colour names from an image off the main thread.
  /// Never assumes Pure White from brightness alone; suggestions are advisory only.
  static Future<List<String>> suggestColours(File inputFile) async {
    try {
      final bytes = await inputFile.readAsBytes();
      return await compute(_suggestColoursFromBytes, bytes);
    } catch (_) {
      return const [];
    }
  }

  static List<String> _suggestColoursFromBytes(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return const [];
    final small = img.copyResize(decoded, width: 48);

    final counts = <String, int>{};
    final startX = (small.width * 0.2).round();
    final endX = (small.width * 0.8).round();
    final startY = (small.height * 0.2).round();
    final endY = (small.height * 0.8).round();

    for (var y = startY; y < endY; y++) {
      for (var x = startX; x < endX; x++) {
        final pixel = small.getPixel(x, y);
        final r = pixel.r.toInt();
        final g = pixel.g.toInt();
        final b = pixel.b.toInt();
        final name = _classifyRgb(r, g, b);
        counts[name] = (counts[name] ?? 0) + 1;
      }
    }

    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(3).map((e) => e.key).toList();
  }

  static String _classifyRgb(int r, int g, int b) {
    final maxC = [r, g, b].reduce((a, c) => a > c ? a : c);
    final minC = [r, g, b].reduce((a, c) => a < c ? a : c);
    final diff = maxC - minC;
    final brightness = (r + g + b) / 3.0;

    if (brightness < 55 && diff < 35) return 'Black';
    if (diff < 24) {
      if (brightness > 210) return 'White';
      if (brightness > 175) return 'Beige';
      return 'Grey';
    }

    // Hue in [0, 360)
    double hue;
    if (maxC == r) {
      hue = 60 * (((g - b) / diff) % 6);
    } else if (maxC == g) {
      hue = 60 * (((b - r) / diff) + 2);
    } else {
      hue = 60 * (((r - g) / diff) + 4);
    }
    if (hue < 0) hue += 360;

    if (hue < 18 || hue >= 340) {
      return (brightness > 180 && r > 190 && g > 110) ? 'Pink' : 'Red';
    }
    if (hue < 42) {
      return brightness < 130 ? 'Brown' : 'Orange';
    }
    if (hue < 68) return 'Yellow';
    if (hue < 165) return 'Green';
    if (hue < 255) return 'Blue';
    if (hue < 305) return 'Purple';
    return 'Pink';
  }
}
