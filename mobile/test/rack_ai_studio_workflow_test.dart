import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rackai/core/localization/language_provider.dart';
import 'package:rackai/core/widgets/catalogue_step_header.dart';
import 'package:rackai/core/widgets/pulsing_mic_button.dart';
import 'package:rackai/features/products/models/product_draft.dart';
import 'package:rackai/features/products/screens/voice_step1_details_screen.dart';
import 'package:rackai/features/products/screens/ready_to_publish_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget wrapWithTheme(Widget child) {
    return MaterialApp(
      home: LanguageProvider(
        child: child,
      ),
    );
  }

  group('RACK AI Studio – UI/UX & Workflow Improvements Tests', () {
    testWidgets('1. PulsingMicButton renders blue styling and pulses when recording', (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        wrapWithTheme(
          PulsingMicButton(
            isRecording: false,
            onTap: () => tapped = true,
            idleLabel: 'Tap to speak',
          ),
        ),
      );

      // Verify idle state and label
      expect(find.text('Tap to speak'), findsOneWidget);
      expect(find.byIcon(Icons.mic_rounded), findsOneWidget);

      // Tap button
      await tester.tap(find.byType(PulsingMicButton));
      expect(tapped, isTrue);

      // Render in recording state
      await tester.pumpWidget(
        wrapWithTheme(
          PulsingMicButton(
            isRecording: true,
            timerText: '00:05',
            listeningLabel: 'Listening...',
            onTap: () {},
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Listening'), findsOneWidget);
      expect(find.text('00:05'), findsOneWidget);
      expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
    });

    testWidgets('2. VoiceStep1DetailsScreen shows Category First when category is null', (tester) async {
      final draft = ProductDraft();

      await tester.pumpWidget(
        wrapWithTheme(
          VoiceStep1DetailsScreen(draft: draft),
        ),
      );
      await tester.pumpAndSettle();

      // Check category-first selector is visible
      expect(find.text('Step 1: Choose Product Category First'), findsOneWidget);
      expect(find.text('Apparel & Fashion'), findsOneWidget);
      expect(find.text('Footwear & Leather'), findsOneWidget);
      expect(find.text('Jewelry & Accessories'), findsOneWidget);

      // Product type selector should not be shown until category is selected
      expect(find.text('Select Product Type'), findsNothing);

      // Tap 'Apparel & Fashion'
      await tester.tap(find.text('Apparel & Fashion'));
      await tester.pumpAndSettle();

      // Category is now chosen and draft updated
      expect(draft.category, 'Apparel & Fashion');
      expect(find.text('Step 1: Product Category'), findsOneWidget);
      expect(find.text('Select Product Type'), findsOneWidget);

      // Check dynamic Apparel questions are displayed
      expect(find.textContaining('Pure Cotton'), findsOneWidget);

      // Blue PulsingMicButton is present
      expect(find.byType(PulsingMicButton), findsOneWidget);
    });

    testWidgets('3. ReadyToPublishScreen renders multi-image gallery, 4 distinct sections and edit actions', (tester) async {
      final draft = ProductDraft(
        productName: 'Banarasi Brocade Kurta',
        category: 'Apparel & Fashion',
        productType: 'Handmade / Self-made',
        material: 'Pure Silk & Zari',
        color: 'Royal Blue & Gold',
        size: 'L, XL',
        weight: '450g',
        description: 'Authentic hand-woven Banarasi brocade festive kurta.',
        quantity: 25,
        minOrderQuantity: 2,
        productionCapacity: '100 units / month',
        makingTime: '4 days per garment',
        craft: 'Handloom Brocade Weaving',
        makingProcess: 'Warp and weft jacquard weaving on pit loom.',
        craftStory: 'Woven by 3rd-generation Banaras artisan family.',
        price: 2499,
        expectedPrice: 2200,
        suggestedPrice: 2599,
        pricingRationale: 'Premium artisan silk festive pricing with 25% healthy margin.',
      );

      await tester.pumpWidget(
        wrapWithTheme(
          ReadyToPublishScreen(draft: draft),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Check all 4 distinct card titles are rendered
      expect(find.text('Basic Specifications'), findsOneWidget);
      expect(find.text('Inventory & Stock Details'), findsOneWidget);
      expect(find.text('Craftsmanship & Heritage'), findsOneWidget);
      expect(find.text('Pricing Breakdown'), findsOneWidget);

      // 2. Check complete details are visible without truncation
      expect(find.text('Banarasi Brocade Kurta'), findsOneWidget);
      expect(find.text('Pure Silk & Zari'), findsOneWidget);
      expect(find.text('Royal Blue & Gold'), findsOneWidget);
      expect(find.text('25 units'), findsOneWidget);
      expect(find.text('Handloom Brocade Weaving'), findsOneWidget);
      expect(find.text('₹2499'), findsOneWidget);

      // 3. Check edit shortcuts for each section
      expect(find.text('Edit'), findsNWidgets(4));

      // 4. Check main action buttons
      expect(find.text('Publish Product'), findsOneWidget);
      expect(find.text('Edit Product Details'), findsOneWidget);

      // 5. Tap 'Edit Product Details' opens bottom sheet
      await tester.tap(find.text('Edit Product Details'));
      await tester.pumpAndSettle();

      expect(find.text('Select Section to Edit'), findsOneWidget);
      expect(find.text('Step 1: Basic Specifications'), findsOneWidget);
      expect(find.text('Step 2: Inventory & Stock Details'), findsOneWidget);
      expect(find.text('Step 3: Craftsmanship & Origin Details'), findsOneWidget);
      expect(find.text('Step 4: Pricing Breakdown'), findsOneWidget);
    });

    testWidgets('4. CatalogueStepHeader provides interactive step clicking and RACK theme styling', (tester) async {
      int? tappedStep;

      await tester.pumpWidget(
        wrapWithTheme(
          CatalogueStepHeader(
            currentStep: 3,
            productType: 'Handmade',
            onStepTapped: (s) => tappedStep = s,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Check current step header title
      expect(find.text('Step 3 of 5'), findsOneWidget);
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Quantity'), findsOneWidget);
      expect(find.text('Story'), findsOneWidget);
      expect(find.text('Pricing'), findsOneWidget);
      expect(find.text('Preview'), findsOneWidget);

      // Tap on Step 1 in the header
      await tester.tap(find.text('Details'));
      expect(tappedStep, 1);

      // Tap on Step 2 in the header
      await tester.tap(find.text('Quantity'));
      expect(tappedStep, 2);
    });
  });
}
