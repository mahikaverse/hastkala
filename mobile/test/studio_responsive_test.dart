import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hastkala/features/catalog/presentation/ai_product_background_studio_screen.dart';

void main() {
  testWidgets('Final photo preview keeps its white frame visible on narrow screens',
      (WidgetTester tester) async {
    const tinyPngBase64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    final tempDir = Directory.systemTemp.createTempSync('final_preview_test_');
    final imageFile = File('${tempDir.path}${Platform.pathSeparator}product.png')
      ..writeAsBytesSync(base64Decode(tinyPngBase64));
    addTearDown(() => tempDir.deleteSync(recursive: true));

    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        home: AIProductBackgroundStudioScreen(
          initialImagePath: imageFile.path,
          productCategory: 'Other Products',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview Final Photo'));
    await tester.pumpAndSettle();

    final card = tester.getRect(
      find.byKey(const ValueKey('final-photo-preview-card')),
    );
    final image = tester.getRect(
      find.byKey(const ValueKey('final-photo-preview-image')),
    );
    expect(find.text('Final Photo Preview'), findsOneWidget);
    expect(image.left - card.left, 9);
    expect(image.top - card.top, 9);
    expect(card.right - image.right, 9);
    expect(card.bottom - image.bottom, 9);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AIProductBackgroundStudioScreen has no RenderFlex overflow on 360x640 narrow screen',
      (WidgetTester tester) async {
    const tinyPngBase64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    base64Decode(tinyPngBase64);

    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: AIProductBackgroundStudioScreen(
          initialImagePath: '',
          initialTransparentBase64: tinyPngBase64,
          productCategory: 'Other Products',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lighting'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Position'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Dragging, zooming, and rotating product preserves layout without exceptions',
      (WidgetTester tester) async {
    const tinyPngBase64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: AIProductBackgroundStudioScreen(
          initialImagePath: '',
          initialTransparentBase64: tinyPngBase64,
          productCategory: 'Jewellery',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(GestureDetector).first, const Offset(30, -25));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.zoom_in));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+5°'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
