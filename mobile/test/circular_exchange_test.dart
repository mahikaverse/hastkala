import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:hastkala/app/router.dart';
import 'package:hastkala/app/theme/app_theme.dart';
import 'package:hastkala/features/circular_exchange/presentation/screens/bulk_buyer_marketplace_screen.dart';
import 'package:hastkala/features/circular_exchange/presentation/screens/bulk_cart_screen.dart';
import 'package:hastkala/features/circular_exchange/presentation/screens/circular_exchange_home_screen.dart';
import 'package:hastkala/features/circular_exchange/presentation/screens/circular_impact_screen.dart';
import 'package:hastkala/features/circular_exchange/presentation/screens/material_inventory_screen.dart';
import 'package:hastkala/features/circular_exchange/presentation/screens/material_pools_screen.dart';
import 'package:hastkala/features/circular_exchange/presentation/screens/my_exchanges_screen.dart';
import 'package:hastkala/features/circular_exchange/presentation/screens/nearby_materials_screen.dart';
import 'package:hastkala/features/circular_exchange/presentation/screens/report_material_screen.dart';
import 'package:hastkala/features/circular_exchange/services/circular_exchange_service.dart';
import 'package:hastkala/features/circular_exchange/services/circular_location_service.dart';
import 'package:hastkala/features/circular_exchange/services/circular_voice_parser.dart';

void main() {
  group('Circular Exchange UX, Voice, GPS & Geo Tests', () {
    test('CircularVoiceParser handles Hindi & English speech accurately', () {
      expect(
        CircularVoiceParser.parseCategory('Cotton fabric hai'),
        'Cotton Fabric',
      );
      expect(
        CircularVoiceParser.parseCategory('mere paas resham hai'),
        'Silk Fabric',
      );
      expect(CircularVoiceParser.parseCategory('unknown xyz'), isNull);

      final q1 = CircularVoiceParser.parseQuantityAndUnit('Lagbhag 5 kilogram');
      expect(q1.quantity, 5.0);
      expect(q1.unit, 'kg');

      final q2 = CircularVoiceParser.parseQuantityAndUnit('do metre');
      expect(q2.quantity, 2.0);
      expect(q2.unit, 'metres');

      expect(CircularVoiceParser.parseCondition('Clean hai'), 'Clean');
      expect(
        CircularVoiceParser.parseCondition('thoda ganda hai'),
        'Slightly Dirty',
      );
      expect(CircularVoiceParser.parseCondition('phata hua'), 'Damaged');
    });

    test('CircularLocationService handles GPS capture & permission denied', () async {
      final deniedSvc = CircularLocationService(
        isServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.denied,
        requestPermission: () async => LocationPermission.denied,
      );
      final deniedRes = await deniedSvc.captureCurrentLocation();
      expect(deniedRes.permissionDenied, isTrue);
      expect(deniedRes.hasCoordinates, isFalse);

      final okSvc = CircularLocationService(
        isServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.whileInUse,
        getCurrentPosition: () async => Position(
          longitude: 72.8697,
          latitude: 19.1136,
          timestamp: DateTime(2026, 12, 18),
          accuracy: 5,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        ),
        reverseGeocode: (_, _) async => [
          const Placemark(
            subLocality: 'Marol',
            locality: 'Andheri East',
            administrativeArea: 'Maharashtra',
            postalCode: '400069',
          ),
        ],
      );
      final okRes = await okSvc.captureCurrentLocation();
      expect(okRes.hasCoordinates, isTrue);
      expect(okRes.locality, 'Andheri East');
      expect(okRes.pincode, '400069');
    });

    test('CircularVoiceParser handles fabric colour types and colours', () {
      expect(
        CircularVoiceParser.parseColourType('Mixed colours hain'),
        'Multiple Colours / Mixed',
      );
      expect(
        CircularVoiceParser.parseColourType('Bilkul safed hai'),
        'Pure White',
      );
      expect(
        CircularVoiceParser.parseColourType('Ek hi colour hai'),
        'Single Colour',
      );
      expect(
        CircularVoiceParser.parseColours('Red, blue aur yellow'),
        ['Red', 'Blue', 'Yellow'],
      );
      expect(
        CircularVoiceParser.parseColours('Laal aur hara'),
        ['Red', 'Green'],
      );
    });

    testWidgets('CircularExchangeHomeScreen displays all 7 main actions', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const CircularExchangeHomeScreen(),
        ),
      );

      expect(find.text('Report Leftover Material'), findsNWidgets(2));
      expect(find.text('My Inventory'), findsOneWidget);
      expect(find.text('Nearby Materials'), findsOneWidget);
      expect(find.text('Material Pool'), findsOneWidget);
      expect(find.text('My Exchanges'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Requests'), 200);
      expect(find.text('Requests'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('My Circular Impact'), 200);
      expect(find.text('My Circular Impact'), findsOneWidget);
    });

    testWidgets('ReportMaterialScreen step-by-step flow submits and navigates to inventory', (tester) async {
      Map<String, dynamic>? capturedPayload;

      final mockClient = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path.endsWith('/api/circular-exchange/materials')) {
          capturedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'Material reported successfully.',
              'material': {
                'id': 'mat-1',
                'artisan_id': 'artisan-1',
                'material_category': capturedPayload!['material_category'],
                'quantity': capturedPayload!['quantity'],
                'original_quantity': capturedPayload!['quantity'],
                'unit': capturedPayload!['unit'],
                'condition': capturedPayload!['condition'],
                'location': capturedPayload!['location'],
                'pincode': capturedPayload!['pincode'],
                'locality': capturedPayload!['locality'],
                'description': capturedPayload!['description'],
                'image_url': null,
                'image_urls': [],
                'available_quantity': capturedPayload!['quantity'],
                'status': 'available',
                'created_at': '2026-12-18T10:00:00Z',
                'updated_at': '2026-12-18T10:00:00Z',
              },
            }),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.method == 'GET' &&
            request.url.path.endsWith('/api/circular-exchange/materials/my')) {
          return http.Response(
            jsonEncode({
              'materials': [
                {
                  'id': 'mat-1',
                  'artisan_id': 'artisan-1',
                  'material_category': 'Cotton Fabric',
                  'quantity': 5,
                  'original_quantity': 5,
                  'unit': 'kg',
                  'condition': 'Slightly Dirty',
                  'location': 'Andheri East, Maharashtra',
                  'locality': 'Andheri East',
                  'pincode': '400069',
                  'available_quantity': 5,
                  'status': 'available',
                  'created_at': '2026-12-18T10:00:00Z',
                  'updated_at': '2026-12-18T10:00:00Z',
                }
              ],
              'total': 1,
              'has_more': false,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final locService = CircularLocationService(
        isServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.whileInUse,
        getCurrentPosition: () async => Position(
          longitude: 72.8697,
          latitude: 19.1136,
          timestamp: DateTime(2026, 12, 18),
          accuracy: 5,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        ),
        reverseGeocode: (_, _) async => [
          const Placemark(
            locality: 'Andheri East',
            administrativeArea: 'Maharashtra',
            postalCode: '400069',
          ),
        ],
      );

      final service = CircularExchangeService(
        client: mockClient,
        tokenProvider: () => 'valid-supabase-jwt',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          routes: {
            AppRoutes.circularExchangeInventory: (_) =>
                MaterialInventoryScreen(service: service),
          },
          home: ReportMaterialScreen(
            service: service,
            locationService: locService,
            enableVoiceOnStart: false,
          ),
        ),
      );

      // Step 1 -> Step 2 (Category)
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 2: Enter Quantity
      await tester.enterText(find.byType(TextFormField).first, '5');
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 3: Select Condition 'Slightly Dirty'
      await tester.ensureVisible(find.text('Slightly Dirty'));
      await tester.tap(find.text('Slightly Dirty'));
      await tester.pump();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 4: Fabric Colour
      await tester.ensureVisible(find.text('Multiple Colours / Mixed'));
      await tester.tap(find.text('Multiple Colours / Mixed'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Red'));
      await tester.tap(find.text('Red'));
      await tester.ensureVisible(find.text('Blue'));
      await tester.tap(find.text('Blue'));
      await tester.pump();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 5: GPS auto-captured Andheri East & 400069
      expect(find.textContaining('Andheri East'), findsWidgets);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 6: Photos & Notes -> Review Details
      await tester.tap(find.text('Review Details'));
      await tester.pumpAndSettle();

      // Step 7: Confirmation screen
      expect(find.text('Edit Details'), findsOneWidget);
      expect(find.text('Submit Material'), findsOneWidget);
      await tester.tap(find.text('Submit Material'));
      await tester.pumpAndSettle();

      expect(capturedPayload, isNotNull);
      expect(capturedPayload!['condition'], 'Slightly Dirty');
      expect(capturedPayload!['colour_type'], 'Multiple Colours / Mixed');
      expect(capturedPayload!['colours'], ['Red', 'Blue']);
      expect(capturedPayload!['latitude'], 19.1136);
      expect(capturedPayload!['pincode'], '400069');

      expect(find.text('My Material Inventory'), findsOneWidget);
      expect(find.text('Andheri East • PIN 400069'), findsOneWidget);
    });

    testWidgets('NearbyMaterialsScreen groups listings by locality & PIN code', (tester) async {
      final mockClient = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/api/circular-exchange/nearby')) {
          return http.Response(
            jsonEncode({
              'materials': [
                {
                  'id': 'mat-nearby-1',
                  'material_category': 'Cotton Fabric',
                  'original_quantity': 12,
                  'available_quantity': 12,
                  'unit': 'kg',
                  'condition': 'Clean',
                  'general_location': 'Andheri East – PIN 400069',
                  'locality': 'Andheri East',
                  'pincode': '400069',
                  'distance_km': 1.2,
                  'status': 'available',
                  'contributor_name': 'Meera',
                  'created_at': '2026-12-18T10:00:00Z',
                  'updated_at': '2026-12-18T10:00:00Z',
                }
              ],
              'groups': [
                {
                  'group_key': 'andheri east|400069',
                  'locality': 'Andheri East',
                  'pincode': '400069',
                  'distance_km': 1.2,
                  'totals_by_unit': {'kg': 12},
                  'contributor_count': 1,
                  'listing_count': 1,
                  'category_breakdown': {'Cotton Fabric': 1},
                  'materials': [
                    {
                      'id': 'mat-nearby-1',
                      'material_category': 'Cotton Fabric',
                      'original_quantity': 12,
                      'available_quantity': 12,
                      'unit': 'kg',
                      'condition': 'Clean',
                      'general_location': 'Andheri East – PIN 400069',
                      'locality': 'Andheri East',
                      'pincode': '400069',
                      'distance_km': 1.2,
                      'status': 'available',
                      'contributor_name': 'Meera',
                      'created_at': '2026-12-18T10:00:00Z',
                      'updated_at': '2026-12-18T10:00:00Z',
                    }
                  ],
                }
              ],
              'total': 1,
              'has_more': false,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final service = CircularExchangeService(
        client: mockClient,
        tokenProvider: () => 'valid-jwt',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: NearbyMaterialsScreen(
            service: service,
            useGpsOnStart: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Within 5 km'), findsOneWidget);
      expect(find.text('Andheri East – PIN 400069'), findsOneWidget);
      expect(find.text('Total Available: 12 kg'), findsOneWidget);
    });

    testWidgets('MaterialPoolsScreen, MyExchangesScreen & CircularImpactScreen render', (tester) async {
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/api/circular-exchange/pools')) {
          return http.Response(
            jsonEncode({'pools': [], 'total': 0}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path.endsWith('/api/circular-exchange/exchanges/my')) {
          return http.Response(
            jsonEncode({'exchanges': [], 'total': 0}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path.endsWith('/api/circular-exchange/impact/my')) {
          return http.Response(
            jsonEncode({
              'completed_exchanges': 0,
              'materials_reused': [],
              'materials_shared': [],
              'materials_received': [],
              'categories': [],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path.endsWith('/api/circular-exchange/impact/monthly')) {
          return http.Response(
            jsonEncode({'monthly': [], 'total_completed_exchanges': 0}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final service = CircularExchangeService(
        client: mockClient,
        tokenProvider: () => 'valid-jwt',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MaterialPoolsScreen(service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Material Pools'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: CircularImpactScreen(service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No completed exchanges yet'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MyExchangesScreen(service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('My Exchanges'), findsOneWidget);
    });

    test('CircularExchangeService.translateDescriptionToEnglish converts speech to English', () async {
      final mockClient = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path.endsWith('/api/circular-exchange/translate-description')) {
          return http.Response(
            jsonEncode({
              'translated_text': 'Clean white cotton scraps from kurta stitching',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final service = CircularExchangeService(
        client: mockClient,
        tokenProvider: () => 'valid-jwt',
      );
      final result = await service.translateDescriptionToEnglish(
        'Kurta silai ke safed cotton ke tukde hain',
      );
      expect(result, 'Clean white cotton scraps from kurta stitching');
    });

    testWidgets('BulkBuyerMarketplaceScreen and BulkCartScreen render area groups & cart', (tester) async {
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/api/circular-exchange/buyer/groups')) {
          return http.Response(
            jsonEncode({
              'dashboard': {
                'available_groups_count': 1,
                'nearby_areas_count': 1,
                'total_available_by_unit': {'kg': 120},
                'active_negotiations_count': 2,
                'pending_requests_count': 1,
                'confirmed_exchanges_count': 3,
                'cart_items_count': 2,
              },
              'groups': [
                {
                  'group_id': 'Z3JwMQ',
                  'group_key': 'andheri east|400069',
                  'locality': 'Andheri East',
                  'pincode': '400069',
                  'contributor_count': 4,
                  'listing_count': 5,
                  'totals_by_unit': {'kg': 120},
                  'category_unit_breakdown': [
                    {
                      'material_category': 'Cotton Fabric',
                      'unit': 'kg',
                      'total_quantity': 120,
                      'listing_count': 5,
                      'seller_count': 4,
                    },
                  ],
                  'is_saved': false,
                },
              ],
              'total': 1,
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/api/circular-exchange/buyer/cart')) {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 'ci-1',
                  'material_id': 'm-1',
                  'seller_id': 's-1',
                  'seller_name': 'Artisan A',
                  'material_category': 'Cotton Fabric',
                  'requested_quantity': 50,
                  'available_quantity': 100,
                  'unit': 'kg',
                  'condition': 'Clean',
                  'colour_type': 'Pure White',
                  'colours': ['Pure White'],
                  'locality': 'Andheri East',
                  'pincode': '400069',
                  'area_key': 'andheri east|400069',
                },
              ],
              'groups': [
                {
                  'area_key': 'andheri east|400069',
                  'locality': 'Andheri East',
                  'pincode': '400069',
                  'material_category': 'Cotton Fabric',
                  'unit': 'kg',
                  'combined_selected_quantity': 50,
                  'seller_count': 1,
                  'items': [
                    {
                      'id': 'ci-1',
                      'material_id': 'm-1',
                      'seller_id': 's-1',
                      'seller_name': 'Artisan A',
                      'material_category': 'Cotton Fabric',
                      'requested_quantity': 50,
                      'available_quantity': 100,
                      'unit': 'kg',
                      'condition': 'Clean',
                      'colour_type': 'Pure White',
                      'colours': ['Pure White'],
                      'locality': 'Andheri East',
                      'pincode': '400069',
                      'area_key': 'andheri east|400069',
                    },
                  ],
                },
              ],
              'totals_by_unit': {'kg': 50},
              'total_items': 1,
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final service = CircularExchangeService(
        client: mockClient,
        tokenProvider: () => 'valid-jwt',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: BulkBuyerMarketplaceScreen(
            service: service,
            useGpsOnStart: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bulk Buyer – Textile Sourcing'), findsOneWidget);
      expect(find.text('Andheri East – 400069'), findsOneWidget);
      expect(find.text('120 kg'), findsWidgets);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: BulkCartScreen(service: service),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bulk Cart'), findsOneWidget);
      expect(find.text('Send Bulk Sourcing Requests'), findsOneWidget);
      expect(find.text('Artisan A'), findsOneWidget);
    });
  });
}
