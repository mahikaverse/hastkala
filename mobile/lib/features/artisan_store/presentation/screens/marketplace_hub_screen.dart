import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart' hide Border;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/guidance/guidance.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/localization/language_provider.dart';
import '../../../../core/models/models.dart';
import '../../../../core/models/marketplace_template.dart';
import '../../../../core/models/export_record.dart';
import '../../../../core/services/data_service.dart';
import '../../../../core/services/export_history_service.dart';
import '../../../../core/widgets/adaptive_product_image.dart';
import '../../../../core/widgets/marketplace_logos.dart';

class MarketplaceHubScreen extends StatefulWidget {
  const MarketplaceHubScreen({super.key});

  @override
  State<MarketplaceHubScreen> createState() => _MarketplaceHubScreenState();
}

class _MarketplaceHubScreenState extends State<MarketplaceHubScreen> {
  final DataService _data = DataService();
  final ExportHistoryService _exportHistory = ExportHistoryService();
  List<ExportRecord> _exports = [];

  ArtisanStore? get _store => _data.stores.isNotEmpty ? _data.stores.first : null;

  List get _publishedProducts {
    if (_store == null) return [];
    return _data.getPublishedProductsByStore(_store!.id);
  }

  @override
  void initState() {
    super.initState();
    _loadExports();
  }

  Future<void> _loadExports() async {
    await _exportHistory.init();
    if (mounted) {
      setState(() => _exports = _exportHistory.records);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final publishedCount = _publishedProducts.length;

    return ScreenGuidanceScope(
      contextData: ScreenContextData(
        route: AppRoutes.marketplaceHub,
        screenId: 'marketplace_hub',
        title: lang.t('marketplaceHub'),
        purpose: 'Export catalog to CSV/Excel, prepare AI marketplace listings, and view export history.',
        formState: {'publishedCount': publishedCount, 'exportCount': _exports.length},
      ),
      child: DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.brown,
          foregroundColor: AppColors.cream,
          title: Text(
            lang.t('marketplaceHub'),
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.cream),
          ),
          centerTitle: true,
          bottom: const TabBar(
            indicatorColor: AppColors.terracotta,
            indicatorWeight: 3,
            labelColor: AppColors.cream,
            unselectedLabelColor: Colors.white60,
            labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            tabs: [
              Tab(
                icon: Icon(Icons.import_export_rounded, size: 18),
                text: 'Import & Export',
              ),
              Tab(
                icon: Icon(Icons.storefront_rounded, size: 18),
                text: 'Marketplace Prep',
              ),
              Tab(
                icon: Icon(Icons.history_rounded, size: 18),
                text: 'Recent Exports',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Tab 1: Catalog Import & Export
            ListView(
              padding: const EdgeInsets.all(AppDimensions.lg),
              children: [
                _buildSmartCatalogueCard(lang, publishedCount),
                const SizedBox(height: AppDimensions.lg),
                _buildCatalogExportImportCard(lang, _publishedProducts),
              ],
            ),

            // Tab 2: Prepare Listing for Marketplaces (Amazon, Flipkart, Blinkit, etc.)
            publishedCount == 0
                ? _buildEmptyState(lang)
                : ListView(
                    padding: const EdgeInsets.all(AppDimensions.lg),
                    children: [
                      _buildHeaderCard(lang, publishedCount),
                      const SizedBox(height: AppDimensions.lg),
                      _buildMarketplaceList(lang),
                      const SizedBox(height: AppDimensions.lg),
                      _buildNoteCard(lang),
                    ],
                  ),

            // Tab 3: Recent Exports
            _exports.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppDimensions.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.history_rounded,
                            size: 64,
                            color: AppColors.textSecondary.withValues(alpha: 0.4),
                          ),
                          const SizedBox(height: AppDimensions.md),
                          Text(
                            'No recent exports yet',
                            style: AppTextStyles.bodyLarge.copyWith(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Export your catalog from the Import & Export or Marketplace Prep tabs.',
                            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(AppDimensions.lg),
                    children: [
                      _buildRecentExportsSection(lang),
                    ],
                  ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildEmptyState(dynamic lang) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.storefront_rounded, size: 64, color: AppColors.textSecondary.withValues(alpha: 0.4)),
            const SizedBox(height: AppDimensions.lg),
            Text(
              lang.t('noProductsToExport'),
              style: AppTextStyles.bodyLarge.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppDimensions.sm),
            Text(
              lang.t('publishFirst'),
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard(dynamic lang, int count) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.terracotta, AppColors.brown],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
        boxShadow: [
          BoxShadow(color: AppColors.terracotta.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.public_rounded, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lang.t('listCraftEverywhere'),
                      style: AppTextStyles.titleLarge.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      lang.t('listCraftEverywhereDesc'),
                      style: AppTextStyles.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSmartCatalogueCard(dynamic lang, int count) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.oliveGreen.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: AppColors.oliveGreen, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(lang.t('smartCatalogue'), style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal)),
                const SizedBox(height: 4),
                Text(
                  '$count ${lang.t('productsReadyExport')}',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.oliveGreen,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text('$count', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogExportImportCard(dynamic lang, List<dynamic> products) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.import_export_rounded, color: AppColors.terracotta, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Catalog Export & Import',
                  style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Export your entire catalog in Excel, CSV, or JSON, or import products into your catalog.',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showExportSelectionSheet('XLSX', products, lang),
                  icon: const Icon(Icons.table_chart_outlined, size: 16),
                  label: const Text('Excel', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.oliveGreen,
                    side: const BorderSide(color: AppColors.oliveGreen),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showExportSelectionSheet('CSV', products, lang),
                  icon: const Icon(Icons.description_outlined, size: 16),
                  label: const Text('CSV', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.brown,
                    side: const BorderSide(color: AppColors.brown),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showExportSelectionSheet('JSON', products, lang),
                  icon: const Icon(Icons.code_rounded, size: 16),
                  label: const Text('JSON', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.terracotta,
                    side: const BorderSide(color: AppColors.terracotta),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _showImportSheet(),
              icon: const Icon(Icons.file_upload_outlined, size: 18),
              label: const Text('Import Catalog (CSV / JSON / XLSX)', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brown,
                foregroundColor: AppColors.cream,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showExportSelectionSheet(String format, List<dynamic> products, dynamic lang) {
    final selectedIds = products.map((p) => p.id.toString()).toSet();
    final searchCtrl = TextEditingController();
    String selectedCategory = 'All';

    final categories = <String>{
      'All',
      ...products
          .map((p) => (p.category ?? '').toString().trim())
          .where((c) => c.isNotEmpty),
    }.toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final query = searchCtrl.text.trim().toLowerCase();
            final filtered = products.where((p) {
              final cat = (p.category ?? '').toString().trim();
              if (selectedCategory != 'All' && cat != selectedCategory) {
                return false;
              }
              if (query.isEmpty) return true;
              final name = (p.name ?? '').toString().toLowerCase();
              final mat = (p.material ?? '').toString().toLowerCase();
              final craft = (p.craftType ?? '').toString().toLowerCase();
              return name.contains(query) ||
                  cat.toLowerCase().contains(query) ||
                  mat.contains(query) ||
                  craft.contains(query);
            }).toList();

            final allFilteredSelected = filtered.isNotEmpty &&
                filtered.every((p) => selectedIds.contains(p.id.toString()));

            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.85,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Export Catalog ($format)',
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.charcoal,
                                ),
                              ),
                              Text(
                                '${selectedIds.length} / ${products.length} ${lang.t('selectedCount')}',
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              if (allFilteredSelected) {
                                for (final p in filtered) {
                                  selectedIds.remove(p.id.toString());
                                }
                              } else {
                                for (final p in filtered) {
                                  selectedIds.add(p.id.toString());
                                }
                              }
                            });
                          },
                          child: Text(
                            allFilteredSelected
                                ? lang.t('deselectAll')
                                : lang.t('selectAll'),
                            style: const TextStyle(
                              color: AppColors.terracotta,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Search Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: InputDecoration(
                        hintText: lang.t('searchProductByName'),
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                onPressed: () {
                                  searchCtrl.clear();
                                  setSheetState(() {});
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: AppColors.cream.withValues(alpha: 0.5),
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.borderLight),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Category Filter Chips
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: categories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final cat = categories[idx];
                        final isSelected = selectedCategory == cat;
                        return ChoiceChip(
                          label: Text(cat),
                          selected: isSelected,
                          onSelected: (_) => setSheetState(() => selectedCategory = cat),
                          selectedColor: AppColors.terracotta,
                          backgroundColor: AppColors.warmBeige.withValues(alpha: 0.4),
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : AppColors.charcoal,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          side: BorderSide.none,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  // Product List
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              'No matching products',
                              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final p = filtered[idx];
                              final id = p.id.toString();
                              final isChecked = selectedIds.contains(id);
                              final hasImg = p.imageUrls.isNotEmpty;
                              return InkWell(
                                onTap: () {
                                  setSheetState(() {
                                    if (isChecked) {
                                      selectedIds.remove(id);
                                    } else {
                                      selectedIds.add(id);
                                    }
                                  });
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isChecked
                                        ? AppColors.terracotta.withValues(alpha: 0.06)
                                        : AppColors.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isChecked
                                          ? AppColors.terracotta
                                          : AppColors.borderLight,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Checkbox(
                                        value: isChecked,
                                        activeColor: AppColors.terracotta,
                                        onChanged: (val) {
                                          setSheetState(() {
                                            if (val == true) {
                                              selectedIds.add(id);
                                            } else {
                                              selectedIds.remove(id);
                                            }
                                          });
                                        },
                                      ),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: SizedBox(
                                          width: 48,
                                          height: 48,
                                          child: hasImg
                                              ? AdaptiveProductImage(
                                                  imageUrl: p.imageUrls.first,
                                                  fit: BoxFit.cover,
                                                )
                                              : Container(
                                                  color: AppColors.warmBeige.withValues(alpha: 0.4),
                                                  child: const Icon(Icons.inventory_2_outlined, size: 20),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              p.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.bodyMedium.copyWith(
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.charcoal,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${p.category} • ₹${p.price.toStringAsFixed(0)} • Stock: ${p.stockQuantity}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.caption.copyWith(
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  // Export Button
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(top: BorderSide(color: AppColors.borderLight)),
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: selectedIds.isEmpty
                            ? null
                            : () {
                                final toExport = products
                                    .where((p) => selectedIds.contains(p.id.toString()))
                                    .toList();
                                Navigator.pop(ctx);
                                _exportCatalog(format, toExport);
                              },
                        icon: const Icon(Icons.download_rounded),
                        label: Text(
                          'Export ${selectedIds.length} Products ($format)',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.terracotta,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _exportCatalog(String format, List<dynamic> products) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      late final File outFile;

      if (format == 'XLSX') {
        final excel = Excel.createExcel();
        final sheet = excel['Catalog'];
        excel.delete('Sheet1');
        sheet.appendRow([
          TextCellValue('ID'),
          TextCellValue('Name'),
          TextCellValue('Category'),
          TextCellValue('Price'),
          TextCellValue('Stock'),
          TextCellValue('Material'),
          TextCellValue('Craft'),
          TextCellValue('Description'),
        ]);
        for (final p in products) {
          sheet.appendRow([
            TextCellValue(p.id),
            TextCellValue(p.name),
            TextCellValue(p.category),
            DoubleCellValue(p.price),
            IntCellValue(p.stockQuantity),
            TextCellValue(p.material ?? ''),
            TextCellValue(p.craftType ?? ''),
            TextCellValue(p.description),
          ]);
        }
        final bytes = excel.encode();
        if (bytes == null) throw Exception('Excel encode failed');
        outFile = File('${dir.path}/hastkala_catalog_$ts.xlsx');
        await outFile.writeAsBytes(bytes);
      } else if (format == 'CSV') {
        String esc(String v) => '"${v.replaceAll('"', '""')}"';
        final buf = StringBuffer('ID,Name,Category,Price,Stock,Material,Craft,Description\n');
        for (final p in products) {
          buf.writeln([
            esc(p.id),
            esc(p.name),
            esc(p.category),
            p.price.toStringAsFixed(0),
            p.stockQuantity.toString(),
            esc(p.material ?? ''),
            esc(p.craftType ?? ''),
            esc(p.description),
          ].join(','));
        }
        outFile = File('${dir.path}/hastkala_catalog_$ts.csv');
        await outFile.writeAsString(buf.toString());
      } else {
        final jsonList = products
            .map((p) => {
                  'id': p.id,
                  'name': p.name,
                  'category': p.category,
                  'price': p.price,
                  'stock': p.stockQuantity,
                  'material': p.material ?? '',
                  'craft': p.craftType ?? '',
                  'description': p.description,
                })
            .toList();
        outFile = File('${dir.path}/hastkala_catalog_$ts.json');
        await outFile.writeAsString(const JsonEncoder.withIndent('  ').convert(jsonList));
      }

      final record = ExportRecord(
        id: 'exp_$ts',
        marketplaceId: 'catalog_$format',
        marketplaceName: 'Catalog ($format)',
        fileName: outFile.path.split(Platform.pathSeparator).last,
        filePath: outFile.path,
        exportedAt: DateTime.now(),
        productCount: products.length,
        fileType: format,
        fileSize: await outFile.length(),
      );
      await _exportHistory.saveExport(record);
      await _loadExports();

      if (!mounted) return;
      await Share.shareXFiles([XFile(outFile.path)], text: 'Hastkala Catalog ($format)');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  void _showImportSheet() {
    final textCtrl = TextEditingController();
    final importableFiles = _exports.where((r) => File(r.filePath).existsSync()).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Import Catalog',
                  style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal),
                ),
                const SizedBox(height: 6),
                Text(
                  'Paste CSV or JSON rows below, or import directly from a recent exported file (XLSX / CSV / JSON).',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
                if (importableFiles.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Recent Files:', style: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  ...importableFiles.take(3).map(
                    (rec) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.insert_drive_file_outlined, color: AppColors.terracotta),
                      title: Text(rec.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${rec.fileType} • ${rec.productCount} items'),
                      trailing: TextButton(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _importFromFile(File(rec.filePath), rec.fileType);
                        },
                        child: const Text('Import', style: TextStyle(color: AppColors.terracotta)),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: textCtrl,
                  maxLines: 5,
                  decoration: InputDecoration(
                    hintText: 'Name,Category,Price,Stock,Material,Craft,Description\nBrass Diya,Home Decor,450,20,Brass,Casting,Traditional diya',
                    hintStyle: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    filled: true,
                    fillColor: AppColors.cream.withValues(alpha: 0.4),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      final raw = textCtrl.text.trim();
                      Navigator.pop(ctx);
                      if (raw.isNotEmpty) {
                        _importFromText(raw);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.terracotta,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Import Products', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _importFromFile(File file, String type) async {
    try {
      int added = 0;
      if (type.toUpperCase() == 'XLSX') {
        final bytes = await file.readAsBytes();
        final excel = Excel.decodeBytes(bytes);
        for (final table in excel.tables.values) {
          for (int i = 1; i < table.rows.length; i++) {
            final row = table.rows[i];
            if (row.isEmpty) continue;
            final name = (row.length > 1 ? row[1]?.value?.toString() : row[0]?.value?.toString())?.trim() ?? '';
            if (name.isEmpty) continue;
            final cat = (row.length > 2 ? row[2]?.value?.toString() : null)?.trim() ?? 'Handcrafted';
            final price = double.tryParse((row.length > 3 ? row[3]?.value?.toString() : null) ?? '') ?? 500.0;
            final stock = int.tryParse((row.length > 4 ? row[4]?.value?.toString() : null) ?? '') ?? 10;
            final mat = (row.length > 5 ? row[5]?.value?.toString() : null)?.trim();
            final craft = (row.length > 6 ? row[6]?.value?.toString() : null)?.trim();
            final desc = (row.length > 7 ? row[7]?.value?.toString() : null)?.trim() ?? '';
            await _addImportedProduct(name: name, category: cat, price: price, stock: stock, material: mat, craft: craft, description: desc);
            added++;
          }
        }
      } else {
        final text = await file.readAsString();
        added = await _importFromText(text, showMessage: false);
      }
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported $added products into your catalog!'), backgroundColor: AppColors.oliveGreen),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import failed: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  Future<int> _importFromText(String raw, {bool showMessage = true}) async {
    int added = 0;
    try {
      if (raw.startsWith('[') || raw.startsWith('{')) {
        final decoded = jsonDecode(raw);
        final list = decoded is List ? decoded : [decoded];
        for (final item in list) {
          if (item is Map) {
            final name = item['name']?.toString().trim() ?? '';
            if (name.isEmpty) continue;
            await _addImportedProduct(
              name: name,
              category: item['category']?.toString().trim() ?? 'Handcrafted',
              price: double.tryParse(item['price']?.toString() ?? '') ?? 500.0,
              stock: int.tryParse(item['stock']?.toString() ?? '') ?? 10,
              material: item['material']?.toString().trim(),
              craft: item['craft']?.toString().trim(),
              description: item['description']?.toString().trim() ?? '',
            );
            added++;
          }
        }
      } else {
        final lines = raw.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
        for (int i = 0; i < lines.length; i++) {
          final cols = lines[i].split(',').map((c) => c.trim().replaceAll(RegExp(r'^"|"$'), '')).toList();
          if (cols.isEmpty) continue;
          if (i == 0 && (cols[0].toLowerCase() == 'id' || cols[0].toLowerCase() == 'name')) continue;
          final hasIdCol = cols.length >= 8;
          final name = (hasIdCol ? cols[1] : cols[0]).trim();
          if (name.isEmpty) continue;
          final offset = hasIdCol ? 1 : 0;
          await _addImportedProduct(
            name: name,
            category: cols.length > 1 + offset ? cols[1 + offset] : 'Handcrafted',
            price: cols.length > 2 + offset ? (double.tryParse(cols[2 + offset]) ?? 500.0) : 500.0,
            stock: cols.length > 3 + offset ? (int.tryParse(cols[3 + offset]) ?? 10) : 10,
            material: cols.length > 4 + offset ? cols[4 + offset] : null,
            craft: cols.length > 5 + offset ? cols[5 + offset] : null,
            description: cols.length > 6 + offset ? cols[6 + offset] : '',
          );
          added++;
        }
      }
      if (mounted) setState(() {});
      if (showMessage && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported $added products into your catalog!'), backgroundColor: AppColors.oliveGreen),
        );
      }
    } catch (e) {
      if (showMessage && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e'), backgroundColor: AppColors.error),
        );
      }
    }
    return added;
  }

  Future<void> _addImportedProduct({
    required String name,
    required String category,
    required double price,
    required int stock,
    String? material,
    String? craft,
    required String description,
  }) async {
    final data = DataService();
    final storeId = data.stores.isNotEmpty ? data.stores.first.id : 'st_1';
    final artisanId = data.artisanProfiles.isNotEmpty ? data.artisanProfiles.first.id : 'ap_1';
    final mp = MarketplaceProduct(
      id: 'imp_${DateTime.now().millisecondsSinceEpoch}_${name.hashCode.abs()}',
      storeId: storeId,
      artisanId: artisanId,
      name: name,
      description: description,
      price: price,
      category: category.isEmpty ? 'Handcrafted' : category,
      craftType: craft,
      material: material,
      stockQuantity: stock,
      isPublished: true,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    data.addProduct(mp);
  }

  Widget _buildMarketplaceList(dynamic lang) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lang.t('prepareListing'),
          style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal),
        ),
        const SizedBox(height: AppDimensions.md),
        ...MarketplaceTemplate.templates.map((t) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildMarketplaceRow(t, lang),
        )),
      ],
    );
  }

  Widget _buildMarketplaceRow(MarketplaceTemplate template, dynamic lang) {
    String descKey;
    switch (template.id) {
      case 'amazon':
        descKey = 'amazonDesc';
        break;
      case 'flipkart':
        descKey = 'flipkartDesc';
        break;
      case 'blinkit':
        descKey = 'blinkitDesc';
        break;
      default:
        descKey = 'otherDesc';
    }

    return GestureDetector(
      onTap: () => Navigator.pushNamed(
        context,
        '/marketplace-product-selection',
        arguments: {'marketplaceId': template.id},
      ).then((_) => _loadExports()),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            MarketplaceLogos.forId(template.id, size: 52),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    template.name,
                    style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    lang.t(descKey),
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary, fontSize: 12),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: template.color,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    lang.t('prepareListing'),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward_rounded, size: 14, color: Colors.white),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoteCard(dynamic lang) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.info, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              lang.t('downloadAndUploadNote'),
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.info, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // ─── RECENT EXPORTS ─────────────────────────────────────────────────────

  Widget _buildRecentExportsSection(dynamic lang) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lang.t('recentExports'),
          style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal),
        ),
        const SizedBox(height: 4),
        Text(
          lang.t('recentExportsDesc'),
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: AppDimensions.md),
        ..._exports.take(10).map((record) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildExportCard(record, lang),
        )),
      ],
    );
  }

  Widget _buildExportCard(ExportRecord record, dynamic lang) {
    final file = File(record.filePath);
    final fileExists = file.existsSync();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: fileExists ? AppColors.borderLight : AppColors.error.withValues(alpha: 0.3)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MarketplaceLogos.forId(record.marketplaceId, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.marketplaceName,
                      style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      record.fileName,
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary, fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              _buildExportMenu(record, lang),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildExportBadge('${record.productCount} ${lang.t('products')}', Icons.inventory_2_outlined),
              const SizedBox(width: 8),
              _buildExportBadge(record.fileType, Icons.description_outlined),
              const SizedBox(width: 8),
              _buildExportBadge(_formatDate(record.exportedAt, lang), Icons.access_time_outlined),
              if (!fileExists) ...[
                const SizedBox(width: 8),
                _buildExportBadge(lang.t('fileMissing'), Icons.error_outline, isError: true),
              ],
            ],
          ),
          if (fileExists) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    label: lang.t('open'),
                    icon: Icons.open_in_new_rounded,
                    onTap: () => _openExport(record),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildActionButton(
                    label: lang.t('share'),
                    icon: Icons.share_rounded,
                    onTap: () => _shareExport(record),
                    isPrimary: true,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExportBadge(String label, IconData icon, {bool isError = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isError ? AppColors.error.withValues(alpha: 0.08) : AppColors.surfaceVariant.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: isError ? AppColors.error : AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: isError ? AppColors.error : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isPrimary ? AppColors.terracotta : AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: isPrimary ? null : Border.all(color: AppColors.borderLight),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: isPrimary ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isPrimary ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExportMenu(ExportRecord record, dynamic lang) {
    return PopupMenuButton<String>(
      onSelected: (value) {
        if (value == 'delete') _confirmDelete(record, lang);
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
              const SizedBox(width: 8),
              Text(lang.t('delete'), style: TextStyle(color: AppColors.error)),
            ],
          ),
        ),
      ],
      child: Icon(Icons.more_vert_rounded, size: 20, color: AppColors.textSecondary),
    );
  }

  String _formatDate(DateTime date, dynamic lang) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return lang.t('justNow');
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';

    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _openExport(ExportRecord record) async {
    final file = File(record.filePath);
    if (!file.existsSync()) return;

    final uri = Uri.file(record.filePath);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LanguageProvider.of(context).t('noAppToOpen')),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    }
  }

  Future<void> _shareExport(ExportRecord record) async {
    final file = File(record.filePath);
    if (!file.existsSync()) return;

    try {
      await Share.shareXFiles(
        [XFile(record.filePath)],
        text: 'HastKala ${record.marketplaceName} Listing',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LanguageProvider.of(context).t('exportFailed')),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    }
  }

  void _confirmDelete(ExportRecord record, dynamic lang) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusLG)),
        title: Text(lang.t('deleteExportConfirm')),
        content: Text(lang.t('deleteExportDesc')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(lang.t('cancel'), style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _exportHistory.deleteExport(record.id);
              if (mounted) setState(() => _exports = _exportHistory.records);
            },
            child: Text(lang.t('delete'), style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
