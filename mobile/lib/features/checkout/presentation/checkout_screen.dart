import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/guidance/guidance.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/models/models.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/data_service.dart';
import '../../../core/widgets/adaptive_product_image.dart';
import '../../orders/presentation/order_tracking_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final DataService _data = DataService();
  String _selectedPayment = 'UPI';
  String _addressName = AuthService().userName == 'Artisan' ? 'Raju' : AuthService().userName;
  String _addressLine = '123, Green Park, Near City Mall\nMumbai, Maharashtra - 400001';
  String _addressPhone = '+91 98765 43210';
  bool _placingOrder = false;

  List<CartItem> get _items => _data.cart;
  int get _subtotal => _data.cartSubtotal.round();
  int get _shipping => _items.isEmpty || _subtotal >= 499 ? 0 : 100;
  int get _total => _subtotal + _shipping;

  void _editAddress() {
    final nameCtrl = TextEditingController(text: _addressName);
    final lineCtrl = TextEditingController(text: _addressLine);
    final phoneCtrl = TextEditingController(text: _addressPhone);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Delivery Address', style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: lineCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Street, City, State & Pincode', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone Number', border: OutlineInputBorder())),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  setState(() {
                    if (nameCtrl.text.trim().isNotEmpty) _addressName = nameCtrl.text.trim();
                    if (lineCtrl.text.trim().isNotEmpty) _addressLine = lineCtrl.text.trim();
                    if (phoneCtrl.text.trim().isNotEmpty) _addressPhone = phoneCtrl.text.trim();
                  });
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.terracotta, foregroundColor: Colors.white),
                child: const Text('Save Address'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _placeOrder() async {
    if (_placingOrder || _items.isEmpty) return;
    setState(() => _placingOrder = true);

    final orderNum = 'HK${10000 + (DateTime.now().millisecondsSinceEpoch % 89999)}';
    final now = DateTime.now();
    final first = _items.first;
    final order = MarketplaceOrder(
      id: 'ord_${now.millisecondsSinceEpoch}',
      orderNumber: orderNum,
      buyerId: AuthService().userEmail ?? 'b_1',
      storeId: first.storeId,
      artisanId: first.artisanId,
      items: _items
          .map((c) => OrderItem(
                id: 'oi_${c.productId}_${now.millisecondsSinceEpoch}',
                productId: c.productId,
                productName: c.productName,
                price: c.effectivePrice,
                quantity: c.quantity,
              ))
          .toList(),
      subtotal: _subtotal.toDouble(),
      shippingCost: _shipping.toDouble(),
      total: _total.toDouble(),
      status: OrderStatus.confirmed,
      shippingAddress: '$_addressName, $_addressLine ($_addressPhone)',
      paymentMethod: _selectedPayment,
      isPaid: !_selectedPayment.toLowerCase().contains('cash'),
      createdAt: now,
      updatedAt: now,
    );

    _data.createOrder(order);
    _data.clearCart();

    if (!mounted) return;
    setState(() => _placingOrder = false);

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.oliveGreen, size: 28),
            const SizedBox(width: 8),
            const Text('Order Confirmed!'),
          ],
        ),
        content: Text(
          'Order #${order.orderNumber} for ₹${order.total.toInt()} has been placed via $_selectedPayment.\n\nDelivery to: $_addressName',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pushNamedAndRemoveUntil(context, AppRoutes.b2bHome, (route) => false);
            },
            child: const Text('Continue Shopping'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => OrderTrackingScreen(order: order)),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.terracotta, foregroundColor: Colors.white),
            child: const Text('Track Order'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return ScreenGuidanceScope(
      contextData: ScreenContextData(
        route: AppRoutes.checkout,
        screenId: 'checkout',
        title: lang.t('checkout'),
        purpose: 'Confirm delivery address, choose payment method, and place order.',
        formState: {
          'paymentMethod': _selectedPayment,
          'itemCount': _items.length,
          'total': _total,
        },
      ),
      child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(lang.t('checkout'), style: AppTextStyles.headlineSmall.copyWith(color: AppColors.cream)),
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _items.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Your cart is empty.'),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Go Back'),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimensions.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProgressIndicator(),
                  const SizedBox(height: AppDimensions.xxl),
                  _buildDeliveryAddress(),
                  const SizedBox(height: AppDimensions.xxl),
                  _buildPaymentMethod(),
                  const SizedBox(height: AppDimensions.xxl),
                  _buildOrderSummary(),
                  const SizedBox(height: AppDimensions.xxl),
                ],
              ),
            ),
      bottomNavigationBar: _items.isEmpty ? null : _buildBottomButton(),
      ),
    );
  }

  Widget _buildProgressIndicator() {
    final lang = LanguageProvider.of(context);
    return Row(
      children: [
        _step(0, lang.t('address')),
        _stepLine(),
        _step(1, lang.t('payment')),
        _stepLine(),
        _step(2, lang.t('review')),
      ],
    );
  }

  Widget _step(int index, String label) {
    final isActive = index <= 1;
    return Column(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: isActive ? AppColors.terracotta : AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
            border: Border.all(color: isActive ? AppColors.terracotta : AppColors.border),
          ),
          child: Center(
            child: isActive
                ? Icon(Icons.check, size: 16, color: AppColors.cream)
                : Text('${index + 1}', style: AppTextStyles.labelSmall.copyWith(color: AppColors.textSecondary)),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: AppTextStyles.labelSmall.copyWith(color: isActive ? AppColors.terracotta : AppColors.textSecondary)),
      ],
    );
  }

  Widget _stepLine() {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(bottom: 20),
        color: AppColors.divider,
      ),
    );
  }

  Widget _buildDeliveryAddress() {
    final lang = LanguageProvider.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(lang.t('deliveryAddress'), style: AppTextStyles.titleMedium),
        const SizedBox(height: AppDimensions.md),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: AppColors.terracotta.withValues(alpha: 0.3)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4, offset: const Offset(0, 1))],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.terracotta.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                ),
                child: Icon(Icons.home_outlined, color: AppColors.terracotta, size: 22),
              ),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_addressName, style: AppTextStyles.titleSmall),
                    const SizedBox(height: 2),
                    Text(_addressLine, style: AppTextStyles.bodySmall),
                    const SizedBox(height: 2),
                    Text(_addressPhone, style: AppTextStyles.bodySmall.copyWith(color: AppColors.terracotta)),
                  ],
                ),
              ),
              TextButton(
                onPressed: _editAddress,
                child: Text(lang.t('change'), style: AppTextStyles.labelMedium.copyWith(color: AppColors.terracotta)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentMethod() {
    final lang = LanguageProvider.of(context);
    final methods = [
      _PaymentOption(lang.t('upi'), lang.t('upiDesc'), Icons.account_balance_wallet_outlined),
      _PaymentOption(lang.t('creditDebit'), lang.t('creditDebitDesc'), Icons.credit_card_outlined),
      _PaymentOption(lang.t('netBanking'), lang.t('netBankingDesc'), Icons.account_balance_outlined),
      _PaymentOption(lang.t('cod'), lang.t('codDesc'), Icons.money_outlined),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(lang.t('paymentMethod'), style: AppTextStyles.titleMedium),
        const SizedBox(height: AppDimensions.md),
        ...methods.map((m) => _paymentOption(m)),
      ],
    );
  }

  Widget _paymentOption(_PaymentOption option) {
    final isSelected = _selectedPayment == option.title;
    return GestureDetector(
      onTap: () => setState(() => _selectedPayment = option.title),
      child: Container(
        margin: const EdgeInsets.only(bottom: AppDimensions.sm),
        padding: const EdgeInsets.all(AppDimensions.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          border: Border.all(color: isSelected ? AppColors.terracotta : AppColors.borderLight, width: isSelected ? 2 : 1),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: isSelected ? AppColors.terracotta : AppColors.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 10),
            Icon(option.icon, color: isSelected ? AppColors.terracotta : AppColors.textSecondary, size: 24),
            const SizedBox(width: AppDimensions.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(option.title, style: AppTextStyles.titleSmall),
                  Text(option.subtitle, style: AppTextStyles.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderSummary() {
    final lang = LanguageProvider.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(lang.t('orderSummary'), style: AppTextStyles.titleMedium),
        const SizedBox(height: AppDimensions.md),
        ..._items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.sm),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: AdaptiveProductImage(imageUrl: item.productImage, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(width: AppDimensions.sm),
                  Expanded(child: Text('${item.productName} x${item.quantity}', style: AppTextStyles.bodyMedium)),
                  Text('\u20B9${item.totalPrice.round()}', style: AppTextStyles.bodyMedium),
                ],
              ),
            )),
        const Divider(color: AppColors.divider, height: AppDimensions.xxl),
        _priceRow(lang.t('subtotal'), '\u20B9$_subtotal'),
        const SizedBox(height: AppDimensions.sm),
        _priceRow(lang.t('shipping'), _shipping == 0 ? 'FREE' : '\u20B9$_shipping'),
        const Divider(color: AppColors.divider, height: AppDimensions.xxl),
        _priceRow(lang.t('total'), '\u20B9$_total', isBold: true),
      ],
    );
  }

  Widget _priceRow(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: isBold ? AppTextStyles.titleMedium : AppTextStyles.bodyMedium),
        Text(value, style: (isBold ? AppTextStyles.titleMedium : AppTextStyles.bodyMedium).copyWith(color: isBold ? AppColors.terracotta : null)),
      ],
    );
  }

  Widget _buildBottomButton() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.lg),
        child: ElevatedButton(
          onPressed: _placingOrder ? null : _placeOrder,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.terracotta,
            foregroundColor: AppColors.cream,
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMD)),
          ),
          child: _placingOrder
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text('Place Order (\u20B9$_total)', style: AppTextStyles.buttonLarge.copyWith(color: AppColors.cream)),
        ),
      ),
    );
  }
}

class _PaymentOption {
  final String title;
  final String subtitle;
  final IconData icon;
  const _PaymentOption(this.title, this.subtitle, this.icon);
}
