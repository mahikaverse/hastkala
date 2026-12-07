import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/guidance/guidance.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/models/marketplace_product.dart';
import '../models/b2b_models.dart';
import '../services/b2b_service.dart';
import 'b2b_ai_matches_screen.dart';

class B2BRequirementFormScreen extends StatefulWidget {
  final B2BRequirement? requirement;
  final MarketplaceProduct? product;
  final bool fromArtisanProfile;

  const B2BRequirementFormScreen({
    super.key,
    this.requirement,
    this.product,
    this.fromArtisanProfile = false,
  });

  @override
  State<B2BRequirementFormScreen> createState() => _B2BRequirementFormScreenState();
}

class _B2BRequirementFormScreenState extends State<B2BRequirementFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _quantityController = TextEditingController();
  final _budgetMinController = TextEditingController();
  final _budgetMaxController = TextEditingController();
  final _locationController = TextEditingController();
  final _customizationController = TextEditingController();
  final B2BService _service = B2BService();
  bool _isSubmitting = false;
  bool _isDemoFilled = false;
  String? _selectedCategory;
  DateTime? _deadline;

  static const String _demoTitle = 'Handcrafted Terracotta Pots';
  static const String _demoQuantity = '100';
  static const String _demoBudgetMin = '15000';
  static const String _demoBudgetMax = '25000';
  static const String _demoLocation = 'Jaipur, Rajasthan';
  static const String _demoCustomization =
      'Natural terracotta clay finish with matte glaze and eco-friendly gift packaging';
  static const String _demoDescription =
      'Bulk requirement for 100 handcrafted terracotta pots made from natural clay, suitable for home decoration, indoor planters, and festive gifting.';
  static const List<String> _defaultCategories = [
    'Pottery & Ceramics',
    'Textiles & Handloom',
    'Woodwork',
    'Bamboo & Cane',
    'Metal Craft',
    'Leather Craft',
    'Stone Craft',
    'Jewelry & Accessories',
    'Home Decor',
    'Paintings & Art',
    'Other',
  ];
  late List<String> _categories = List.from(_defaultCategories);

  String get _currentUserId {
    try {
      return Supabase.instance.client.auth.currentUser?.id ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.requirement != null) {
      final r = widget.requirement!;
      _titleController.text = r.title;
      _descriptionController.text = r.description;
      _quantityController.text = r.quantity > 0 ? '${r.quantity}' : '';
      _budgetMinController.text = r.budgetMin != null ? '${r.budgetMin!.toInt()}' : '';
      _budgetMaxController.text = r.budgetMax != null ? '${r.budgetMax!.toInt()}' : '';
      _locationController.text = r.deliveryLocation ?? '';
      _customizationController.text = r.customization ?? '';
      if (r.category.isNotEmpty) {
        _selectedCategory = r.category;
        if (!_categories.contains(r.category)) {
          _categories.add(r.category);
        }
      } else {
        _selectedCategory = null;
      }
      _deadline = r.deadline;
    } else if (widget.product != null) {
      final p = widget.product!;
      _titleController.text = p.name;
      _descriptionController.text = p.description;
      _quantityController.text = '${p.minBulkQuantity}';
      if (p.category.isNotEmpty) {
        _selectedCategory = p.category;
        if (!_categories.contains(p.category)) {
          _categories.add(p.category);
        }
      }
    }
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final cats = await _service.getCategories();
      if (cats.isNotEmpty && mounted) {
        setState(() {
          final set = {..._categories, ...cats}.toList()..sort();
          _categories = set;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _quantityController.dispose();
    _budgetMinController.dispose();
    _budgetMaxController.dispose();
    _locationController.dispose();
    _customizationController.dispose();
    super.dispose();
  }

  String _resolveDemoCategory(List<String> available) {
    for (final preferred in const ['Pottery & Ceramics', 'Pottery', 'Home Decor']) {
      if (available.contains(preferred)) return preferred;
    }
    return available.isNotEmpty ? available.first : 'Other';
  }

  bool get _hasUserEnteredData {
    return _titleController.text.trim().isNotEmpty ||
        _descriptionController.text.trim().isNotEmpty ||
        _quantityController.text.trim().isNotEmpty ||
        _budgetMinController.text.trim().isNotEmpty ||
        _budgetMaxController.text.trim().isNotEmpty ||
        _locationController.text.trim().isNotEmpty ||
        _customizationController.text.trim().isNotEmpty ||
        _selectedCategory != null ||
        _deadline != null;
  }

  bool get _matchesCurrentDemoData {
    return _isDemoFilled &&
        _titleController.text == _demoTitle &&
        _quantityController.text == _demoQuantity &&
        _budgetMinController.text == _demoBudgetMin &&
        _budgetMaxController.text == _demoBudgetMax &&
        _locationController.text == _demoLocation &&
        _customizationController.text == _demoCustomization &&
        _descriptionController.text == _demoDescription;
  }

  Future<void> _onDemoFillPressed() async {
    if (_hasUserEnteredData && !_matchesCurrentDemoData) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          title: const Text(
            'Replace existing data?',
            style: TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: const Text(
            'Demo Fill will replace the fields you have already entered with sample requirement data.',
            style: TextStyle(color: Colors.black54, fontSize: 13.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel', style: TextStyle(color: Colors.black54)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black87,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: const Text('Fill Demo Data'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    _applyDemoData();
  }

  void _applyDemoData() {
    final validCats = _categories.toSet().toList();
    setState(() {
      _titleController.text = _demoTitle;
      _selectedCategory = _resolveDemoCategory(validCats);
      _quantityController.text = _demoQuantity;
      _budgetMinController.text = _demoBudgetMin;
      _budgetMaxController.text = _demoBudgetMax;
      _locationController.text = _demoLocation;
      _deadline = DateTime.now().add(const Duration(days: 21));
      _customizationController.text = _demoCustomization;
      _descriptionController.text = _demoDescription;
      _isDemoFilled = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Demo data filled successfully'),
        backgroundColor: Colors.black87,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final isEdit = widget.requirement != null;
    final uniqueCategories = _categories.toSet().toList();
    final validCategory = (_selectedCategory != null &&
                           _selectedCategory!.isNotEmpty &&
                           uniqueCategories.contains(_selectedCategory))
        ? _selectedCategory
        : null;

    return ScreenGuidanceScope(
      contextData: ScreenContextData(
        route: '/b2b-requirement-form',
        screenId: 'b2b_requirement_form',
        title: isEdit ? lang.t('b2bEditRequirement') : lang.t('b2bPostRequirement'),
        purpose: 'Fill in product title, category, quantity, budget, location, and deadline to find AI-matched artisans.',
        formState: {'category': _selectedCategory ?? '', 'hasDeadline': _deadline != null},
      ),
      child: PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: const Color(0xFFFDF8F0),
        appBar: AppBar(
          backgroundColor: const Color(0xFFFDF8F0),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: AppColors.brown),
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                Navigator.of(context).maybePop();
              }
            },
          ),
          title: Text(
            isEdit ? lang.t('b2bEditRequirement') : lang.t('b2bPostRequirement'),
            style: const TextStyle(
              color: AppColors.brown,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Compact Demo Fill bar near top of form
                Row(
                  children: [
                    Text(
                      'Sample data for quick testing',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const Spacer(),
                    OutlinedButton.icon(
                      key: const ValueKey('demo_fill_button'),
                      onPressed: _isSubmitting ? null : _onDemoFillPressed,
                      icon: const Icon(Icons.bolt_rounded, size: 15, color: Colors.black87),
                      label: const Text(
                        'Demo Fill',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black87,
                        side: BorderSide(color: Colors.grey.shade300),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Title
                Text(
                  lang.t('b2bTitleLabel'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.brown.withValues(alpha: 0.7)),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _titleController,
                  validator: (v) => (v == null || v.trim().isEmpty) ? lang.t('b2bRequired') : null,
                  decoration: _inputDecoration(lang.t('b2bTitleHint')),
                ),
                const SizedBox(height: 16),

                // Category
                Text(
                  lang.t('b2bCategory'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.brown.withValues(alpha: 0.7)),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.brown.withValues(alpha: 0.15)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: validCategory,
                      isExpanded: true,
                      hint: Text(
                        lang.t('b2bSelectCategory'),
                        style: TextStyle(color: AppColors.brown.withValues(alpha: 0.4), fontSize: 14),
                      ),
                      items: uniqueCategories.map((c) => DropdownMenuItem(
                        value: c,
                        child: Text(c, style: const TextStyle(color: AppColors.brown)),
                      )).toList(),
                      onChanged: (v) => setState(() => _selectedCategory = v),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

              // Quantity
              Text(
                lang.t('b2bQuantityLabel'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.brown.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _quantityController,
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v == null || v.isEmpty) return lang.t('b2bRequired');
                  if (int.tryParse(v) == null || int.parse(v) <= 0) return lang.t('b2bValidQuantity');
                  return null;
                },
                decoration: _inputDecoration(lang.t('b2bQuantityHint')),
              ),
              const SizedBox(height: 16),

              // Budget range
              Text(
                lang.t('b2bBudgetRange'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.brown.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _budgetMinController,
                      keyboardType: TextInputType.number,
                      decoration: _inputDecoration(lang.t('b2bMinPrice')),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('-', style: TextStyle(fontSize: 18, color: Colors.grey)),
                  ),
                  Expanded(
                    child: TextFormField(
                      controller: _budgetMaxController,
                      keyboardType: TextInputType.number,
                      decoration: _inputDecoration(lang.t('b2bMaxPrice')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Delivery location
              Text(
                lang.t('b2bDeliveryLocation'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.brown.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _locationController,
                decoration: _inputDecoration(lang.t('b2bCityState')),
              ),
              const SizedBox(height: 16),

              // Deadline
              Text(
                lang.t('b2bDeadlineLabel'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.brown.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _deadline ?? DateTime.now().add(const Duration(days: 30)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (date != null) setState(() => _deadline = date);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.brown.withValues(alpha: 0.15)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today, size: 18, color: AppColors.brown.withValues(alpha: 0.4)),
                      const SizedBox(width: 10),
                      Text(
                        _deadline != null
                            ? '${_deadline!.day}/${_deadline!.month}/${_deadline!.year}'
                            : lang.t('b2bSelectDeadline'),
                        style: TextStyle(
                          color: _deadline != null ? AppColors.brown : AppColors.brown.withValues(alpha: 0.4),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Customization
              Text(
                lang.t('b2bCustomization'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.brown.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _customizationController,
                maxLines: 2,
                decoration: _inputDecoration(lang.t('b2bCustomizationHint')),
              ),
              const SizedBox(height: 16),

              // Description
              Text(
                lang.t('b2bDescriptionLabel'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.brown.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                validator: (v) => (v == null || v.trim().isEmpty) ? lang.t('b2bRequired') : null,
                decoration: _inputDecoration(lang.t('b2bDescriptionHint')),
              ),
              const SizedBox(height: 20),

              // AI Matcher Quick Card (hidden when posting directly from an artisan profile)
              if (!widget.fromArtisanProfile)
                Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.terracotta.withValues(alpha: 0.08),
                      AppColors.mustardGold.withValues(alpha: 0.12),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.terracotta.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.terracotta.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.auto_awesome, color: AppColors.terracotta, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lang.t('b2bAiArtisanMatcher'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.brown,
                            ),
                          ),
                          Text(
                            lang.t('b2bAiMatcherDesc'),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.brown.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _previewAIMatches,
                      icon: const Icon(Icons.bolt, size: 14),
                      label: Text(lang.t('b2bMatchAi'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor: AppColors.terracotta,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                    ),
                  ],
                ),
              ),

<<<<<<< HEAD
              const SizedBox(height: 20),

              // Submit
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.terracotta,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.terracotta.withValues(alpha: 0.5),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          isEdit ? lang.t('b2bUpdateRequirement') : lang.t('b2bPostAndFindArtisans'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton.icon(
                  onPressed: _isSubmitting ? null : _quickFillSample,
                  icon: const Icon(Icons.auto_fix_high, size: 16, color: AppColors.terracotta),
                  label: const Text(
                    'Quick Fill Sample Request',
                    style: TextStyle(
                      color: AppColors.terracotta,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
=======
              const SizedBox(height: 12),
>>>>>>> 51a8345 (feat: upgrade product gallery, live image/dimension/free-gift editors, B2B matching & language sync)
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFDF8F0),
          border: Border(
            top: BorderSide(color: AppColors.brown.withValues(alpha: 0.1)),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSubmitting
                    ? null
                    : ((isEdit || widget.fromArtisanProfile)
                        ? _submit
                        : _previewAIMatches),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.terracotta,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.terracotta.withValues(alpha: 0.5),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : Text(
                        isEdit
                            ? lang.t('b2bUpdateRequirement')
                            : (widget.fromArtisanProfile
                                ? lang.t('b2bPostRequirement')
                                : lang.t('b2bMatchAi')),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
              ),
            ),
          ),
        ),
      ),
    ),
    ),
  );
}

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: AppColors.brown.withValues(alpha: 0.35), fontSize: 14),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.brown.withValues(alpha: 0.15)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.brown.withValues(alpha: 0.15)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.terracotta, width: 1.5),
      ),
    );
  }

  void _quickFillSample() {
    setState(() {
      _titleController.text = 'Handcrafted Terracotta Diya & Decor Set';
      _descriptionController.text =
          'Looking for eco-friendly handmade terracotta diyas and decorative wall plates with traditional hand-painted motifs for festive corporate gifting.';
      if (!_categories.contains('Pottery & Ceramics')) {
        _categories.insert(0, 'Pottery & Ceramics');
      }
      _selectedCategory = 'Pottery & Ceramics';
      _quantityController.text = '100';
      _budgetMinController.text = '15000';
      _budgetMaxController.text = '25000';
      _locationController.text = 'Mumbai, Maharashtra';
      _deadline = DateTime.now().add(const Duration(days: 21));
      _customizationController.text = 'Custom gift box packaging with brand logo tag';
    });
  }

  void _previewAIMatches() {
    final lang = LanguageProvider.of(context);
    if (!_formKey.currentState!.validate()) {
      if (_titleController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(lang.t('b2bEnterTitleFirst')),
            backgroundColor: AppColors.terracotta,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
      return;
    }

    final userId = _currentUserId;
    final requirement = B2BRequirement(
      id: widget.requirement?.id ?? '',
      buyerId: userId,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _selectedCategory ?? '',
      quantity: int.tryParse(_quantityController.text) ?? 0,
      budgetMin: double.tryParse(_budgetMinController.text),
      budgetMax: double.tryParse(_budgetMaxController.text),
      deliveryLocation: _locationController.text.trim().isEmpty ? null : _locationController.text.trim(),
      deadline: _deadline,
      customization: _customizationController.text.trim().isEmpty ? null : _customizationController.text.trim(),
      createdAt: widget.requirement?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => B2BAIMatchesScreen(requirement: requirement),
      ),
    );
  }

  Future<void> _submit() async {
    final lang = LanguageProvider.of(context);
    if (!_formKey.currentState!.validate()) return;

    final qty = int.tryParse(_quantityController.text) ?? 0;

    setState(() => _isSubmitting = true);

    final userId = _currentUserId;
    final requirement = B2BRequirement(
      id: widget.requirement?.id ?? '',
      buyerId: userId,
      productId: widget.product?.id ?? widget.requirement?.productId,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _selectedCategory ?? '',
      material: widget.product?.material ?? widget.requirement?.material,
      craftType: widget.product?.craftType ?? widget.requirement?.craftType,
      quantity: qty,
      budgetMin: double.tryParse(_budgetMinController.text),
      budgetMax: double.tryParse(_budgetMaxController.text),
      deliveryLocation: _locationController.text.trim().isEmpty ? null : _locationController.text.trim(),
      deadline: _deadline,
      customization: _customizationController.text.trim().isEmpty ? null : _customizationController.text.trim(),
      createdAt: widget.requirement?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final result = widget.requirement != null
        ? await _service.updateRequirement(requirement)
        : await _service.createRequirement(requirement);
    setState(() => _isSubmitting = false);

    if (mounted) {
      if (result != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.requirement != null ? lang.t('b2bRequirementUpdated') : lang.t('b2bRequirementPosted')),
            backgroundColor: AppColors.oliveGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        if (widget.fromArtisanProfile) {
          Navigator.pop(context, result);
        } else {
          // Automatically navigate to AI matched artisans
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => B2BAIMatchesScreen(requirement: result),
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(lang.t('b2bFailedTryAgain')),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    }
  }
}

