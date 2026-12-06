import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hastkala/features/image_workflow/models/image_workflow_models.dart';
import 'package:hastkala/features/image_workflow/presentation/image_workflow_screen.dart';

void main() {
  testWidgets('ImageWorkflowScreen renders category, marketplace, and 3-5 image count', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ImageWorkflowScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Smart Product Image Workflow'), findsOneWidget);
    expect(find.text('Home Decor'), findsOneWidget);
    expect(find.text('3 Images'), findsOneWidget);
    expect(find.text('4 Images'), findsOneWidget);
    expect(find.text('5 Images'), findsOneWidget);
    expect(find.text('Build Image Workflow'), findsOneWidget);
  });

  test('WorkflowProject.fromJson parses slots and quality reports', () {
    final p = WorkflowProject.fromJson({
      'id': 'wf_1',
      'product_name': 'Brass Diya',
      'category': 'Home Decor',
      'subcategory': '',
      'marketplace': 'amazon_india',
      'status': 'capturing',
      'slots': [
        {
          'id': 'slot_1',
          'project_id': 'wf_1',
          'sequence': 0,
          'role': 'main_image',
          'title': 'Main Product View',
          'required': true,
          'status': 'quality_approved',
          'capture_instructions': {
            'angle': 'Straight-on front angle',
            'positioning': 'Centered',
            'distance': '2 feet',
            'lighting': 'Daylight',
            'background': 'Plain light wall',
            'must_be_visible': 'Full piece',
            'avoid': 'Blur',
            'reference_example': 'Hero shot',
          },
          'marketplace_restrictions': ['Pure white background'],
          'quality_report': {
            'passed': true,
            'blur_score': 120.5,
            'brightness': 142.0,
            'width': 1000,
            'height': 1000,
            'issues': [],
            'recommendations': [],
          },
          'history': [],
          'history_index': 0,
        }
      ],
    });
    expect(p.slots.length, 1);
    expect(p.slots.first.qualityReport?.passed, isTrue);
  });
}
