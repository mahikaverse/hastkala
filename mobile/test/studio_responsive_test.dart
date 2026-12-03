import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hastkala/features/catalog/presentation/ai_product_background_studio_screen.dart';

void main() {
  testWidgets('AIProductBackgroundStudioScreen has no RenderFlex overflow on 360x640 narrow screen',
      (WidgetTester tester) async {
    // 1x1 transparent PNG base64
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

    // Open Lighting controls and Position controls on narrow 360px screen
    await tester.tap(find.text('Lighting'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Position'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
