import 'dart:io';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../localization/language_provider.dart';
import '../models/marketplace_product.dart';
import '../services/catalogue_export_service.dart';
import '../utils/app_notification.dart';
import 'adaptive_product_image.dart';

class CatalogueExportModal extends StatefulWidget {
  final List<MarketplaceProduct> products;
  final String storeName;

  const CatalogueExportModal({
    super.key,
    required this.products,
    required this.storeName,
  });

  static Future<void> show(
    BuildContext context, {
    required List<MarketplaceProduct> products,
    required String storeName,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CatalogueExportModal(
        products: products,
        storeName: storeName,
      ),
    );
  }

  @override
  State<CatalogueExportModal> createState() => _CatalogueExportModalState();
}

class _CatalogueExportModalState extends State<CatalogueExportModal> {
  bool _isExporting = false;
  String? _exportingFormat;

  // Selected format
  CatalogueExportFormat _selectedFormat = CatalogueExportFormat.excel;

  // Selection state (set of product IDs)
  late Set<String> _selectedIds;

  // Search & Filter state
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _filterCategory = 'All';
  String _filterStatus = 'All'; // All, Published, Draft
  String _filterType = 'All'; // All, Handmade, Ready-made, Imported

  @override
  void initState() {
    super.initState();
    // Default: All products selected
    _selectedIds = widget.products.map((p) => p.id).toSet();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // Derive unique categories from available products
  List<String> get _availableCategories {
    final cats = widget.products
        .map((p) => p.category.trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList();
    cats.sort();
    return ['All', ...cats];
  }

  // Filtered products list based on search and filters
  List<MarketplaceProduct> get _filteredProducts {
    return widget.products.where((p) {
      // 1. Search Query
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final matchName = p.name.toLowerCase().contains(query);
        final matchCategory = p.category.toLowerCase().contains(query);
        final matchCraft = (p.craftType ?? '').toLowerCase().contains(query);
        if (!matchName && !matchCategory && !matchCraft) return false;
      }

      // 2. Category Filter
      if (_filterCategory != 'All' && p.category != _filterCategory) {
        return false;
      }

      // 3. Status Filter
      if (_filterStatus == 'Published' && !p.isPublished) return false;
      if (_filterStatus == 'Draft' && p.isPublished) return false;

      // 4. Product Type Filter (Handmade, Ready-made, Imported)
      if (_filterType != 'All') {
        final tags = p.tags.map((t) => t.toLowerCase()).toList();
        final craftLower = (p.craftType ?? '').toLowerCase();
        if (_filterType == 'Handmade') {
          final isHandmade = tags.contains('handmade') ||
              craftLower.contains('hand') ||
              p.craftType != null;
          if (!isHandmade) return false;
        } else if (_filterType == 'Ready-made') {
          final isReady = tags.contains('ready-made') || tags.contains('readymade');
          if (!isReady) return false;
        } else if (_filterType == 'Imported') {
          final isImported = tags.contains('imported') || tags.contains('trading');
          if (!isImported) return false;
        }
      }

      return true;
    }).toList();
  }

  bool get _hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _filterCategory != 'All' ||
      _filterStatus != 'All' ||
      _filterType != 'All';

  void _resetFilters() {
    setState(() {
      _searchCtrl.clear();
      _searchQuery = '';
      _filterCategory = 'All';
      _filterStatus = 'All';
      _filterType = 'All';
    });
  }

  void _toggleSelectAll(bool selectAll) {
    setState(() {
      if (selectAll) {
        // Select all filtered products
        for (final p in _filteredProducts) {
          _selectedIds.add(p.id);
        }
      } else {
        // Deselect filtered products
        for (final p in _filteredProducts) {
          _selectedIds.remove(p.id);
        }
      }
    });
  }

  Future<void> _handleExport() async {
    final selectedProducts = widget.products
        .where((p) => _selectedIds.contains(p.id))
        .toList();

    if (selectedProducts.isEmpty) {
      AppNotification.showError(
        context,
        LanguageProvider.of(context).t('noProductsSelected'),
      );
      return;
    }

    final formatName = _formatName(_selectedFormat);

    setState(() {
      _isExporting = true;
      _exportingFormat = formatName;
    });

    try {
      final file = await CatalogueExportService().exportCatalogue(
        products: selectedProducts,
        format: _selectedFormat,
        storeName: widget.storeName,
      );

      if (mounted) {
        Navigator.pop(context);
        if (file != null && await file.exists()) {
          AppNotification.showSuccess(
            context,
            'Exported ${selectedProducts.length} products successfully as $formatName',
          );
        } else {
          AppNotification.showError(
            context,
            LanguageProvider.of(context).t('exportFailed'),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isExporting = false);
        AppNotification.showError(context, 'Export error: $e');
      }
    }
  }

  String _formatName(CatalogueExportFormat format) {
    switch (format) {
      case CatalogueExportFormat.excel:
        return 'Excel (.xlsx)';
      case CatalogueExportFormat.csv:
        return 'CSV (.csv)';
      case CatalogueExportFormat.pdf:
        return 'PDF (.pdf)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final filtered = _filteredProducts;
    final totalSelected = widget.products.where((p) => _selectedIds.contains(p.id)).length;
    final allFilteredSelected = filtered.isNotEmpty && filtered.every((p) => _selectedIds.contains(p.id));

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Header with Drag Handle & Close
                _buildHeader(lang, totalSelected),

                const Divider(height: 1, color: AppColors.borderLight),

                // Search Bar
                _buildSearchBar(lang),

                // Filters Chips Row
                _buildFiltersBar(lang),

                // Selection Header (Select All / Deselect All + Count)
                _buildSelectionBar(lang, allFilteredSelected, filtered.length, totalSelected),

                // Product Selection List (Scrollable)
                Expanded(
                  child: filtered.isEmpty
                      ? _buildNoFilteredProducts(lang)
                      : ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final product = filtered[index];
                            final isSelected = _selectedIds.contains(product.id);
                            return _buildProductSelectTile(product, isSelected);
                          },
                        ),
                ),

                const Divider(height: 1, color: AppColors.borderLight),

                // Format Selector & Export Button
                _buildBottomExportPanel(lang, totalSelected),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(LanguageProvider lang, int totalSelected) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
      child: Column(
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.terracotta.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.file_download_outlined,
                  color: AppColors.terracotta,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lang.t('exportCatalogue'),
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.charcoal,
                      ),
                    ),
                    Text(
                      '$totalSelected of ${widget.products.length} products selected for export',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.charcoal),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(LanguageProvider lang) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (v) => setState(() => _searchQuery = v.trim()),
        decoration: InputDecoration(
          hintText: lang.t('searchProductByName'),
          hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
          prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.terracotta),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          filled: true,
          fillColor: AppColors.warmBeige.withValues(alpha: 0.35),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.borderLight),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.borderLight),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.terracotta, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildFiltersBar(LanguageProvider lang) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          // Status Filter
          _buildFilterDropdown(
            label: 'Status: $_filterStatus',
            options: ['All', 'Published', 'Draft'],
            current: _filterStatus,
            onChanged: (v) => setState(() => _filterStatus = v),
          ),
          const SizedBox(width: 8),

          // Category Filter
          _buildFilterDropdown(
            label: 'Category: $_filterCategory',
            options: _availableCategories,
            current: _filterCategory,
            onChanged: (v) => setState(() => _filterCategory = v),
          ),
          const SizedBox(width: 8),

          // Product Type Filter
          _buildFilterDropdown(
            label: 'Type: $_filterType',
            options: ['All', 'Handmade', 'Ready-made', 'Imported'],
            current: _filterType,
            onChanged: (v) => setState(() => _filterType = v),
          ),

          if (_hasActiveFilters) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _resetFilters,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.refresh_rounded, size: 14, color: AppColors.error),
                    const SizedBox(width: 4),
                    Text(
                      lang.t('resetFilters'),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.error),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterDropdown({
    required String label,
    required List<String> options,
    required String current,
    required ValueChanged<String> onChanged,
  }) {
    final isFiltered = current != 'All';
    return PopupMenuButton<String>(
      onSelected: onChanged,
      itemBuilder: (_) => options.map((opt) {
        final selected = opt == current;
        return PopupMenuItem(
          value: opt,
          child: Row(
            children: [
              Text(
                opt,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: selected ? AppColors.terracotta : AppColors.charcoal,
                ),
              ),
              if (selected) ...[
                const Spacer(),
                const Icon(Icons.check, size: 16, color: AppColors.terracotta),
              ],
            ],
          ),
        );
      }).toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isFiltered ? AppColors.terracotta.withValues(alpha: 0.12) : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isFiltered ? AppColors.terracotta : AppColors.borderLight,
            width: isFiltered ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isFiltered ? FontWeight.bold : FontWeight.w500,
                color: isFiltered ? AppColors.terracotta : AppColors.charcoal,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_drop_down,
              size: 16,
              color: isFiltered ? AppColors.terracotta : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionBar(
    LanguageProvider lang,
    bool allFilteredSelected,
    int filteredCount,
    int totalSelected,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: AppColors.warmBeige.withValues(alpha: 0.25),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _toggleSelectAll(!allFilteredSelected),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: allFilteredSelected,
                    onChanged: (v) => _toggleSelectAll(v == true),
                    activeColor: AppColors.terracotta,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  allFilteredSelected ? lang.t('deselectAll') : lang.t('selectAll'),
                  style: AppTextStyles.labelMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.charcoal,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.terracotta,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$totalSelected Selected',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductSelectTile(MarketplaceProduct product, bool isSelected) {
    return InkWell(
      onTap: () {
        setState(() {
          if (isSelected) {
            _selectedIds.remove(product.id);
          } else {
            _selectedIds.add(product.id);
          }
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.terracotta.withValues(alpha: 0.05) : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.terracotta : AppColors.borderLight,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            // Checkbox
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: isSelected,
                onChanged: (v) {
                  setState(() {
                    if (v == true) {
                      _selectedIds.add(product.id);
                    } else {
                      _selectedIds.remove(product.id);
                    }
                  });
                },
                activeColor: AppColors.terracotta,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(width: 10),

            // Thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 52,
                height: 52,
                child: AdaptiveProductImage(
                  imageUrl: product.imageUrls.isNotEmpty ? product.imageUrls.first : '',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: AppTextStyles.titleSmall.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${product.category} • ₹${product.effectivePrice.toInt()}',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: product.isPublished
                              ? AppColors.oliveGreen.withValues(alpha: 0.12)
                              : Colors.orange.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          product.isPublished ? 'Published' : 'Draft',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: product.isPublished ? AppColors.oliveGreen : Colors.orange.shade800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Stock: ${product.stockQuantity}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: product.stockQuantity > 0 ? AppColors.charcoal : AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoFilteredProducts(LanguageProvider lang) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.filter_alt_off_rounded, size: 40, color: AppColors.textSecondary.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            Text(
              'No products match your filters',
              style: AppTextStyles.titleSmall.copyWith(color: AppColors.charcoal),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _resetFilters,
              child: Text(lang.t('resetFilters'), style: const TextStyle(color: AppColors.terracotta)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomExportPanel(LanguageProvider lang, int totalSelected) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      color: Colors.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Format Selector (Excel, CSV, PDF)
          Row(
            children: [
              _buildFormatOption(
                format: CatalogueExportFormat.excel,
                label: 'Excel',
                ext: '.xlsx',
                icon: Icons.table_chart_rounded,
                color: const Color(0xFF1D6F42),
              ),
              const SizedBox(width: 8),
              _buildFormatOption(
                format: CatalogueExportFormat.csv,
                label: 'CSV',
                ext: '.csv',
                icon: Icons.description_rounded,
                color: const Color(0xFF0078D4),
              ),
              const SizedBox(width: 8),
              _buildFormatOption(
                format: CatalogueExportFormat.pdf,
                label: 'PDF',
                ext: '.pdf',
                icon: Icons.picture_as_pdf_rounded,
                color: const Color(0xFFD32F2F),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Summary & Export Action Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: (_isExporting || totalSelected == 0) ? null : _handleExport,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.terracotta,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.border,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 2,
              ),
              child: _isExporting
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Exporting $_exportingFormat...',
                          style: AppTextStyles.buttonMedium.copyWith(color: Colors.white),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.share_rounded, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          totalSelected > 0
                              ? 'Export $totalSelected Products as ${_formatName(_selectedFormat)}'
                              : 'Select at least 1 product',
                          style: AppTextStyles.buttonMedium.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormatOption({
    required CatalogueExportFormat format,
    required String label,
    required String ext,
    required IconData icon,
    required Color color,
  }) {
    final isSelected = _selectedFormat == format;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFormat = format),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.12) : AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? color : AppColors.borderLight,
              width: isSelected ? 1.8 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: isSelected ? color : AppColors.textSecondary),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? color : AppColors.charcoal,
                ),
              ),
              Text(
                ext,
                style: TextStyle(
                  fontSize: 10,
                  color: isSelected ? color.withValues(alpha: 0.8) : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
