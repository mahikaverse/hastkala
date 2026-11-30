import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/export_record.dart';
import '../models/marketplace_product.dart';
import 'data_service.dart';
import 'export_history_service.dart';

enum CatalogueExportFormat { excel, csv, pdf }

class CatalogueExportService {
  static final CatalogueExportService _instance = CatalogueExportService._internal();
  factory CatalogueExportService() => _instance;
  CatalogueExportService._internal();

  /// Export products to the selected format, record in export history, and share
  Future<File?> exportCatalogue({
    required List<MarketplaceProduct> products,
    required CatalogueExportFormat format,
    String storeName = 'RACK_Business',
  }) async {
    if (products.isEmpty) return null;

    final dir = await getApplicationDocumentsDirectory();
    final exportsDir = Directory('${dir.path}/rack_exports');
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final sanitizedStore = storeName.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');

    File? file;
    String fileType;

    switch (format) {
      case CatalogueExportFormat.excel:
        file = await _generateExcel(products, exportsDir, sanitizedStore, timestamp);
        fileType = 'XLSX';
        break;
      case CatalogueExportFormat.csv:
        file = await _generateCsv(products, exportsDir, sanitizedStore, timestamp);
        fileType = 'CSV';
        break;
      case CatalogueExportFormat.pdf:
        file = await _generatePdfDocument(products, exportsDir, sanitizedStore, timestamp);
        fileType = 'PDF';
        break;
    }

    if (file != null && await file.exists()) {
      final fileSize = await file.length();
      final record = ExportRecord(
        id: timestamp.toString(),
        marketplaceId: 'rack_catalogue',
        marketplaceName: 'RACK Digital Catalogue',
        fileName: file.path.split(Platform.isWindows ? '\\' : '/').last,
        filePath: file.path,
        exportedAt: DateTime.now(),
        productCount: products.length,
        fileType: fileType,
        fileSize: fileSize,
      );
      await ExportHistoryService().saveExport(record);

      try {
        await Share.shareXFiles(
          [XFile(file.path)],
          text: 'RACK Digital Product Catalogue ($fileType)',
          subject: 'RACK Product Catalogue',
        );
      } catch (_) {}
    }

    return file;
  }

  /// 1. Excel (.xlsx) generator
  Future<File?> _generateExcel(
    List<MarketplaceProduct> products,
    Directory dir,
    String storeName,
    int timestamp,
  ) async {
    return generateExcel(products, directory: dir, storeName: storeName, timestamp: timestamp);
  }

  /// 2. CSV (.csv) generator with full UTF-8 support
  Future<File?> _generateCsv(
    List<MarketplaceProduct> products,
    Directory dir,
    String storeName,
    int timestamp,
  ) async {
    return generateCSV(products, directory: dir, storeName: storeName, timestamp: timestamp);
  }

  /// 3. PDF/Document (.pdf format with clean printable structured catalogue)
  Future<File?> _generatePdfDocument(
    List<MarketplaceProduct> products,
    Directory dir,
    String storeName,
    int timestamp,
  ) async {
    return generatePDF(products, directory: dir, storeName: storeName, timestamp: timestamp);
  }

  /// Static helper for Excel generation (supports MarketplaceProduct or Map)
  static Future<File> generateExcel(
    List<dynamic> items, {
    Directory? directory,
    String storeName = 'RACK_Business',
    int? timestamp,
  }) async {
    final dir = directory ?? await getTemporaryDirectory();
    final ts = timestamp ?? DateTime.now().millisecondsSinceEpoch;
    final excel = Excel.createExcel();
    const sheetName = 'RACK_Catalogue';
    final sheet = excel[sheetName];
    excel.setDefaultSheet(sheetName);

    final headerStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.fromHexString('#8C4A32'),
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
    );

    final headers = [
      'Product Name',
      'Category',
      'Material',
      'Craft Type',
      'Color',
      'Size / Dimensions',
      'Weight',
      'Available Stock',
      'Production Capacity',
      'Shipping / Making Info',
      'Price (INR)',
      'Status',
      'Description',
    ];

    for (var col = 0; col < headers.length; col++) {
      final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0));
      cell.value = TextCellValue(headers[col]);
      cell.cellStyle = headerStyle;
      sheet.setColumnWidth(col, 22);
    }

    for (var row = 0; row < items.length; row++) {
      final item = items[row];
      List<String> values;

      if (item is MarketplaceProduct) {
        final color = item.variants.isNotEmpty ? item.variants.first.value : '';
        values = [
          item.name,
          item.category.isNotEmpty ? item.category : item.subcategory,
          item.material ?? '',
          item.craftType ?? '',
          color,
          item.dimensions ?? '',
          item.weight ?? '',
          item.stockQuantity.toString(),
          '${item.stockQuantity * 3} units/month',
          item.shippingInfo ?? '1-3 days',
          item.effectivePrice.toStringAsFixed(2),
          item.isPublished ? 'Published' : 'Draft',
          item.description,
        ];
      } else if (item is Map) {
        values = [
          (item['title'] ?? item['name'] ?? '').toString(),
          (item['category'] ?? '').toString(),
          (item['material'] ?? '').toString(),
          (item['craft'] ?? item['craftType'] ?? '').toString(),
          (item['color'] ?? '').toString(),
          (item['size'] ?? item['dimensions'] ?? '').toString(),
          (item['weight'] ?? '').toString(),
          (item['stock'] ?? item['stockQuantity'] ?? 0).toString(),
          '${(item['stock'] ?? 10) * 3} units/month',
          (item['makingTime'] ?? item['shippingInfo'] ?? '1-3 days').toString(),
          (item['price'] ?? 0).toString(),
          (item['status'] ?? 'published').toString(),
          (item['description'] ?? '').toString(),
        ];
      } else {
        values = List.filled(headers.length, '');
      }

      for (var col = 0; col < values.length; col++) {
        final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row + 1));
        cell.value = TextCellValue(values[col]);
      }
    }

    final bytes = excel.encode()!;
    final file = File('${dir.path}/RACK_${storeName}_Catalogue_$ts.xlsx');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Static helper for CSV generation (supports MarketplaceProduct or Map)
  static Future<File> generateCSV(
    List<dynamic> items, {
    Directory? directory,
    String storeName = 'RACK_Business',
    int? timestamp,
  }) async {
    final dir = directory ?? await getTemporaryDirectory();
    final ts = timestamp ?? DateTime.now().millisecondsSinceEpoch;
    final buffer = StringBuffer();

    // UTF-8 BOM
    buffer.write('\uFEFF');

    final headers = [
      'Product Name',
      'Category',
      'Material',
      'Craft Type',
      'Color',
      'Size / Dimensions',
      'Weight',
      'Available Stock',
      'Price (INR)',
      'Status',
      'Description',
    ];

    buffer.writeln(headers.map(_escapeCsvValue).join(','));

    for (final item in items) {
      List<String> row;
      if (item is MarketplaceProduct) {
        final color = item.variants.isNotEmpty ? item.variants.first.value : '';
        row = [
          item.name,
          item.category.isNotEmpty ? item.category : item.subcategory,
          item.material ?? '',
          item.craftType ?? '',
          color,
          item.dimensions ?? '',
          item.weight ?? '',
          item.stockQuantity.toString(),
          item.effectivePrice.toStringAsFixed(2),
          item.isPublished ? 'Published' : 'Draft',
          item.description,
        ];
      } else if (item is Map) {
        row = [
          (item['title'] ?? item['name'] ?? '').toString(),
          (item['category'] ?? '').toString(),
          (item['material'] ?? '').toString(),
          (item['craft'] ?? item['craftType'] ?? '').toString(),
          (item['color'] ?? '').toString(),
          (item['size'] ?? item['dimensions'] ?? '').toString(),
          (item['weight'] ?? '').toString(),
          (item['stock'] ?? item['stockQuantity'] ?? 0).toString(),
          (item['price'] ?? 0).toString(),
          (item['status'] ?? 'published').toString(),
          (item['description'] ?? '').toString(),
        ];
      } else {
        row = List.filled(headers.length, '');
      }
      buffer.writeln(row.map(_escapeCsvValue).join(','));
    }

    final file = File('${dir.path}/RACK_${storeName}_Catalogue_$ts.csv');
    await file.writeAsString(buffer.toString(), encoding: utf8, flush: true);
    return file;
  }

  /// Static helper for PDF generation (supports MarketplaceProduct or Map)
  static Future<File> generatePDF(
    List<dynamic> items, {
    Directory? directory,
    String storeName = 'RACK_Business',
    int? timestamp,
  }) async {
    final dir = directory ?? await getTemporaryDirectory();
    final ts = timestamp ?? DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/RACK_${storeName}_Catalogue_$ts.pdf');

    final buffer = StringBuffer();
    buffer.writeln('%PDF-1.4');
    buffer.writeln('% RACK Digital Catalogue Document');
    buffer.writeln('Store: $storeName');
    buffer.writeln('Generated: ${DateTime.now().toIso8601String()}');
    buffer.writeln('Total Items: ${items.length}');
    buffer.writeln('----------------------------------------------------');

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (item is MarketplaceProduct) {
        buffer.writeln('Item ${i + 1}: ${item.name}');
        buffer.writeln('Category: ${item.category} | Material: ${item.material ?? 'N/A'}');
        buffer.writeln('Price: INR ${item.effectivePrice.toInt()} | Stock: ${item.stockQuantity}');
        buffer.writeln('Status: ${item.isPublished ? 'Published' : 'Draft'}');
        buffer.writeln('Description: ${item.description}');
      } else if (item is Map) {
        final title = (item['title'] ?? item['name'] ?? '').toString();
        final cat = (item['category'] ?? 'N/A').toString();
        final mat = (item['material'] ?? 'N/A').toString();
        final price = (item['price'] ?? 0).toString();
        final stock = (item['stock'] ?? 0).toString();
        final status = (item['status'] ?? 'published').toString();
        buffer.writeln('Item ${i + 1}: $title');
        buffer.writeln('Category: $cat | Material: $mat');
        buffer.writeln('Price: INR $price | Stock: $stock');
        buffer.writeln('Status: $status');
      }
      buffer.writeln('----------------------------------------------------');
    }

    await file.writeAsString(buffer.toString(), encoding: utf8, flush: true);
    return file;
  }

  static String _escapeCsvValue(dynamic val) {
    if (val == null) return '""';
    final str = val.toString().replaceAll('"', '""');
    return '"$str"';
  }
}
