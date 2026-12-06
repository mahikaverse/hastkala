import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hastkala/features/image_workflow/models/image_workflow_models.dart';
import 'package:hastkala/features/image_workflow/presentation/editors/dimensions_overlay_painter.dart';
import 'package:hastkala/features/image_workflow/presentation/editors/free_gifts_editor_panel.dart';
import 'package:hastkala/features/image_workflow/presentation/workflow_slot_editor_screen.dart';

WorkflowProject _mockProject(WorkflowSlot slot) {
  return WorkflowProject(
    id: 'wf_test',
    category: 'Home Decor',
    subcategory: '',
    marketplace: 'amazon_india',
    productName: 'Mini Camera',
    status: 'capturing',
    slots: [slot],
  );
}

WorkflowSlot _mockSlot(String role, String title) {
  return WorkflowSlot(
    id: 'slot_$role',
    projectId: 'wf_test',
    sequence: 0,
    role: role,
    title: title,
    captureInstructions: CaptureGuidance(
      angle: 'Front',
      positioning: 'Center',
      distance: '2ft',
      lighting: 'Daylight',
      background: 'Plain',
      mustBeVisible: 'All',
      avoid: 'Blur',
      referenceExample: 'Clean',
    ),
    marketplaceRestrictions: const [],
    required: true,
    originalUrl: '',
    status: 'captured',
    historyIndex: 0,
    historyLength: 1,
  );
}

void main() {
  testWidgets('Main Image editor shows ONLY background/crop/lighting, NOT dimensions', (tester) async {
    final slot = _mockSlot('main_image', 'Main Product Image');
    await tester.pumpWidget(
      MaterialApp(
        home: WorkflowSlotEditorScreen(
          project: _mockProject(slot),
          slot: slot,
          verifiedFacts: const {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Pure White'), findsOneWidget);
    expect(find.text('Professional Background Presets'), findsOneWidget);
    expect(find.text('Generate Measurement Graphic'), findsNothing);
    expect(find.text('Add Item / Free Gift'), findsNothing);
  });

  testWidgets('Dimensions editor shows ONLY dimension controls, NOT backgrounds', (tester) async {
    final slot = _mockSlot('dimensions', 'Dimensions');
    await tester.pumpWidget(
      MaterialApp(
        home: WorkflowSlotEditorScreen(
          project: _mockProject(slot),
          slot: slot,
          verifiedFacts: const {'width_cm': 10, 'height_cm': 15},
        ),
      ),
    );
    await tester.pump();

    expect(find.widgetWithText(TextField, 'Width'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Height'), findsOneWidget);
    expect(find.text('Pure White'), findsNothing);
    expect(find.text('Lifestyle Scene Selection'), findsNothing);
  });

  testWidgets('FreeGiftsEditorPanel renders actual items without inventing extras', (tester) async {
    final items = [
      WorkflowIncludedItem(id: '1', name: 'Memory Card', label: '32GB', isFreeGift: false),
      WorkflowIncludedItem(id: '2', name: 'Free Charm', label: 'Bonus', isFreeGift: true),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FreeGiftsEditorPanel(
            items: items,
            layout: 'main_with_accessories',
            selectedIndex: 0,
            bgHex: '#FFFFFF',
            isHi: false,
            busy: false,
            onLayoutChanged: (_) {},
            onSelectedIndexChanged: (_) {},
            onBgHexChanged: (_) {},
            onAddItem: () {},
            onPickImage: (_, __) async {},
            onRemoveItem: (_) {},
            onReorder: (_, __) {},
            onChanged: () {},
            onGenerateInfographic: () {},
            resolveUrl: (u) => u ?? '',
          ),
        ),
      ),
    );

    expect(find.text('Memory Card'), findsOneWidget);
    expect(find.text('Free Charm'), findsOneWidget);
    expect(find.text('Add Item / Free Gift'), findsOneWidget);
  });

  test('DimensionStyleState converts to backend style dict', () {
    final st = DimensionStyleState(
      width: '12',
      height: '8',
      arrowThickness: 4.0,
      fontSize: 20.0,
    );
    final dict = st.toBackendStyle();
    expect(dict['arrow_thickness'], closeTo(5.6, 0.01));
    expect(dict['font_size'], closeTo(32.0, 0.01));
    expect(dict['arrow_color'], '#1F2937');
  });
}
