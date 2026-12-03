import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hastkala/features/catalog/presentation/ai_product_background_studio_screen.dart';

void main() {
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
