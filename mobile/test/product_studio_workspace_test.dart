import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hastkala/features/product_studio/models/product_studio_models.dart';
import 'package:hastkala/features/product_studio/presentation/product_studio_workspace_screen.dart';

void main() {
  testWidgets('ProductStudioWorkspaceScreen renders upload workspace and marketplace selector', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ProductStudioWorkspaceScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Product Photography Studio'), findsOneWidget);
    expect(find.text('Amazon India'), findsOneWidget);
    expect(find.text('Pick Photos (1–10)'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
  });

  test('StudioProject.fromJson parses project, cards, and compliance checks', () {
    final proj = StudioProject.fromJson({
      'id': 'proj_123',
      'user_id': 'u_1',
      'marketplace': 'amazon_india',
      'category': 'handbags',
      'status': 'analysed',
      'verified_facts': {
        'product_name': 'Handwoven Tote',
        'length_cm': 30,
        'width_cm': 10,
        'height_cm': 25,
        'package_contents': ['Tote Bag', 'Dust Cover'],
      },
      'images': [
        {
          'id': 'img_1',
          'project_id': 'proj_123',
          'position': 0,
          'role': 'main_image',
          'original_url': '/uploads/product_studio/proj_123/img_1_original.jpg',
          'generated_url': '/uploads/product_studio/proj_123/img_1_gen.jpg',
          'status': 'ready',
          'custom_instructions': '',
          'edit_params': {},
          'history': [],
          'history_index': 0,
          'validation_result': {
            'marketplace': 'amazon_india',
            'role': 'main_image',
            'status': 'ready_for_review',
            'has_hard_failures': false,
            'checks': [
              {
                'name': 'Product Coverage',
                'outcome': 'passed',
                'is_hard_failure': false,
                'message': 'Product covers 85% of longest frame dimension.',
              }
            ],
          },
        }
      ],
    });

    expect(proj.id, 'proj_123');
    expect(proj.images.length, 1);
    expect(proj.images.first.roleDisplayName, 'Main Image');
    expect(proj.images.first.validationResult?.hasHardFailures, isFalse);
  });
}
