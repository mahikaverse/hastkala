import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/models/product_model.dart';
import '../../../core/services/data_service.dart';
import '../../../core/widgets/product_card.dart';
import 'product_details_screen.dart';

class ProductListingScreen extends StatefulWidget {
  final bool embeddedInShell;
  const ProductListingScreen({super.key, this.embeddedInShell = false});

  @override
  State<ProductListingScreen> createState() => _ProductListingScreenState();
}

class _ProductListingScreenState extends State<ProductListingScreen> {
  int _selectedCategory = 0;
  String _selectedSort = 'Recommended';
  String _searchQuery = '';
  double _maxPriceFilter = 10000;
  bool _inStockOnly = false;
  String _selectedSeller = 'All';
  final Set<int> _wishlist = {};

  final List<String> _categories = ['All', 'Pottery', 'Textiles', 'Woodwork', 'Jewellery', 'Home Decor'];

  List<Product> get _filteredProducts {
    final data = DataService();
    final published = data.publishedProducts;
    var list = published.isNotEmpty
        ? published.map((mp) {
            final artisan = data.getArtisanProfile(mp.artisanId);
            return Product.fromMarketplaceProduct(
              mp,
              artisanName: artisan?.name,
              artisanLocation: artisan?.location,
            );
          }).toList()
        : List<Product>.from(MockProducts.all);

    final selectedCat = _categories[_selectedCategory].toLowerCase();
    if (selectedCat != 'all') {
      list = list.where((p) {
        final cat = p.category.toLowerCase();
        if (selectedCat == 'jewellery') {
          return cat.contains('jewel');
        }
        if (selectedCat == 'textiles') {
          return cat.contains('textile') || cat.contains('saree') || cat.contains('handloom') || cat.contains('apparel');
        }
        if (selectedCat == 'woodwork') {
          return cat.contains('wood');
        }
        return cat.contains(selectedCat);
      }).toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((p) =>
          p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          p.artisan.toLowerCase().contains(q) ||
          p.description.toLowerCase().contains(q)).toList();
    }

    list = list.where((p) {
      if (p.price > _maxPriceFilter) return false;
      if (_inStockOnly && p.stock <= 0) return false;
      if (_selectedSeller != 'All' && p.artisan != _selectedSeller) return false;
      return true;
    }).toList();

    switch (_selectedSort) {
      case 'Price: Low to High':
        list = List.from(list)..sort((a, b) => a.price.compareTo(b.price));
      case 'Price: High to Low':
        list = List.from(list)..sort((a, b) => b.price.compareTo(a.price));
      case 'Newest':
        // publishedProducts is already sorted newest-first by createdAt descending.
        break;
      default:
        break;
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(lang.t('buyerAllProducts'), style: AppTextStyles.headlineSmall.copyWith(color: AppColors.cream)),
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        automaticallyImplyLeading: !widget.embeddedInShell,
        centerTitle: widget.embeddedInShell,
        leading: widget.embeddedInShell
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                onPressed: () => Navigator.pop(context),
              ),
        actions: [
          IconButton(onPressed: _showFilterSheet, icon: const Icon(Icons.tune, size: 20)),
        ],
      ),
      body: Column(
        children: [
          _buildSearchField(lang),
          _buildCategoryChips(lang),
          _buildSortBar(lang),
          Expanded(child: _buildProductGrid(lang)),
        ],
      ),
    );
  }

  void _showFilterSheet() {
    final sellers = ['All', ...DataService().artisanProfiles.map((a) => a.name)];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filter Products', style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text('Max Price: ₹${_maxPriceFilter.round()}', style: AppTextStyles.bodySmall),
              Slider(
                value: _maxPriceFilter,
                min: 500,
                max: 10000,
                divisions: 19,
                activeColor: AppColors.terracotta,
                onChanged: (v) => setModalState(() => _maxPriceFilter = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('In-Stock Only'),
                value: _inStockOnly,
                activeTrackColor: AppColors.terracotta,
                onChanged: (v) => setModalState(() => _inStockOnly = v),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: sellers.contains(_selectedSeller) ? _selectedSeller : 'All',
                decoration: const InputDecoration(labelText: 'Seller / Artisan', border: OutlineInputBorder()),
                items: sellers.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (v) => setModalState(() => _selectedSeller = v ?? 'All'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {});
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.terracotta, foregroundColor: Colors.white),
                  child: const Text('Apply Filters'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField(LanguageProvider lang) {
    return Padding(
      padding: const EdgeInsets.all(AppDimensions.lg),
      child: TextField(
        onChanged: (v) => setState(() => _searchQuery = v),
        decoration: InputDecoration(
          hintText: lang.t('buyerSearchProducts'),
          hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
          prefixIcon: Icon(Icons.search, color: AppColors.textSecondary),
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            borderSide: const BorderSide(color: AppColors.borderLight),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            borderSide: const BorderSide(color: AppColors.borderLight),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            borderSide: const BorderSide(color: AppColors.terracotta),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChips(LanguageProvider lang) {
    final categoryLabels = [lang.t('buyerAll'), lang.t('buyerPottery'), lang.t('buyerTextiles'), lang.t('buyerWoodwork'), lang.t('buyerJewellery'), lang.t('buyerHomeDecor')];
    return SizedBox(
      height: 42,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppDimensions.sm),
        itemBuilder: (context, index) {
          final isSelected = _selectedCategory == index;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategory = index),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: AppDimensions.sm),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.terracotta : AppColors.surface,
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                border: Border.all(color: isSelected ? AppColors.terracotta : AppColors.border),
              ),
              child: Text(
                categoryLabels[index],
                style: AppTextStyles.labelMedium.copyWith(
                  color: isSelected ? AppColors.cream : AppColors.charcoal,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSortBar(LanguageProvider lang) {
    String sortDisplayName(String key) {
      switch (key) {
        case 'Recommended': return lang.t('buyerRecommended');
        case 'Price: Low to High': return lang.t('buyerPriceLowHigh');
        case 'Price: High to Low': return lang.t('buyerPriceHighLow');
        case 'Newest': return lang.t('buyerNewest');
        case 'Popular': return lang.t('buyerPopular');
        default: return key;
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.lg, AppDimensions.md, AppDimensions.lg, 0),
      child: Row(
        children: [
          Text(lang.t('buyerSort'), style: AppTextStyles.labelMedium.copyWith(color: AppColors.textSecondary)),
          const SizedBox(width: AppDimensions.sm),
          GestureDetector(
            onTap: () => _showSortSheet(lang),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: AppDimensions.xs),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(sortDisplayName(_selectedSort), style: AppTextStyles.labelMedium),
                  const SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down, size: 16, color: AppColors.charcoal),
                ],
              ),
            ),
          ),
          const Spacer(),
          Text('${_filteredProducts.length}${lang.t('buyerItems')}', style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }

  void _showSortSheet(LanguageProvider lang) {
    final sortKeys = ['Recommended', 'Price: Low to High', 'Price: High to Low', 'Newest', 'Popular'];
    final sortLabels = [lang.t('buyerRecommended'), lang.t('buyerPriceLowHigh'), lang.t('buyerPriceHighLow'), lang.t('buyerNewest'), lang.t('buyerPopular')];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusLG)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppDimensions.md),
              Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: AppDimensions.lg),
              Text(lang.t('buyerSortBy'), style: AppTextStyles.titleMedium),
              ...List.generate(sortKeys.length, (index) => RadioListTile<String>(
                    title: Text(sortLabels[index], style: AppTextStyles.bodyMedium),
                    value: sortKeys[index],
                    groupValue: _selectedSort,
                    activeColor: AppColors.terracotta,
                    onChanged: (v) {
                      setState(() => _selectedSort = v!);
                      Navigator.pop(context);
                    },
                  )),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProductGrid(LanguageProvider lang) {
    final products = _filteredProducts;
    if (products.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_off, size: 64, color: AppColors.warmBeige),
              const SizedBox(height: AppDimensions.lg),
              Text(lang.t('buyerNoProducts'), style: AppTextStyles.titleMedium.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: AppDimensions.sm),
              Text(lang.t('buyerTryDifferent'), style: AppTextStyles.bodySmall),
            ],
          ),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(AppDimensions.lg),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppDimensions.md,
        crossAxisSpacing: AppDimensions.md,
        childAspectRatio: 0.68,
      ),
      itemCount: products.length,
      itemBuilder: (context, index) {
        final product = products[index];
        return ProductCard(
          product: product,
          isWished: _wishlist.contains(product.id),
          onWishlistTap: () => setState(() {
            _wishlist.contains(product.id)
                ? _wishlist.remove(product.id)
                : _wishlist.add(product.id);
          }),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProductDetailsScreen(
                  product: product,
                  products: products,
                  initialIndex: index,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
