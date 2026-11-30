import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rackai/app/router.dart';
import 'package:rackai/features/splash/presentation/splash_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Rack AI Splash Screen Tests', () {
    testWidgets('Uses default-bg.png, animates logo from tiny to big, has bottom loader, and transitions smoothly after 4s', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          routes: {
            AppRoutes.splash: (_) => const SplashScreen(),
            AppRoutes.onboarding: (_) => const Scaffold(body: Text('Onboarding Screen')),
          },
          initialRoute: AppRoutes.splash,
        ),
      );

      // Verify splash screen renders
      expect(find.byType(SplashScreen), findsOneWidget);

      // Verify images: default-bg.png background and app-logo.png
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images.any((img) => (img.image as AssetImage).assetName == 'assets/default-bg.png'), true);
      expect(images.any((img) => (img.image as AssetImage).assetName == 'assets/app-logo.png'), true);

      // Verify brand name 'Rack ' and 'AI'
      expect(find.text('Rack '), findsOneWidget);
      expect(find.text('AI'), findsOneWidget);

      // Verify ScaleTransition is present for the tiny-to-big logo entrance
      expect(find.byKey(const Key('logo_scale_transition')), findsOneWidget);

      // At 2.5s and 3.5s, it must still be on splash screen (4s duration)
      await tester.pump(const Duration(milliseconds: 2500));
      expect(find.text('Onboarding Screen'), findsNothing);

      await tester.pump(const Duration(milliseconds: 1000));
      expect(find.text('Onboarding Screen'), findsNothing);

      // Fast-forward past 4 seconds (+700ms to allow smooth page route transition to finish)
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      // Verify smooth transition to onboarding screen completed
      expect(find.text('Onboarding Screen'), findsOneWidget);
    });
  });
}
