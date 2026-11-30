import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/helpers/responsive.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/widgets/skeleton.dart';
import '../services/b2b_service.dart';
import 'b2b_saved_artisans_screen.dart';
import 'b2b_orders_screen.dart';
import 'b2b_requirements_screen.dart';
import 'b2b_enquiries_screen.dart';

class B2BProfileScreen extends StatefulWidget {
  const B2BProfileScreen({super.key});

  @override
  State<B2BProfileScreen> createState() => _B2BProfileScreenState();
}

class _B2BProfileScreenState extends State<B2BProfileScreen> {
  final B2BService _service = B2BService();
  final AuthService _auth = AuthService();
  Map<String, int> _stats = {};
  bool _isLoggingOut = false;
  bool _isLoading = true;

  AppUser? get _user => AuthService().currentUser;

  String get _displayName {
    final metaName = _user?.userMetadata['name'] as String?;
    if (metaName != null && metaName.isNotEmpty) return metaName;
    return _user?.email.split('@').first ?? 'B2B Buyer';
  }

  String get _businessName {
    final bizName = _user?.userMetadata['business_name'] as String?;
    if (bizName != null && bizName.isNotEmpty) return bizName;
    return _displayName;
  }

  String? get _location {
    final loc = _user?.userMetadata['location'] as String?;
    if (loc != null && loc.isNotEmpty) return loc;
    final state = _user?.userMetadata['state'] as String?;
    if (state != null && state.isNotEmpty) return state;
    return null;
  }

  String? get _phone {
    final phone = _user?.phone;
    if (phone != null && phone.isNotEmpty) return phone;
    final metaPhone = _user?.userMetadata['phone'] as String?;
    if (metaPhone != null && metaPhone.isNotEmpty) return metaPhone;
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadStats();
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _isLoading = false);
    });
  }

  Future<void> _loadStats() async {
    final userId = _user?.id ?? '';
    if (userId.isEmpty) return;
    final stats = await _service.getBuyerStats(userId);
    if (mounted) {
      setState(() {
        _stats = stats;
        _isLoading = false;
      });
    }
  }

  Future<void> _logout(dynamic lang) async {
    if (_isLoggingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(lang.t('b2bLogoutConfirm')),
        content: Text(lang.t('b2bLogoutRedirect')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(lang.t('b2bCancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(lang.t('logout'), style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isLoggingOut = true);

    await _auth.signOut();

    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
    }
  }

  Widget _buildSkeleton() {
    return Padding(
      padding: EdgeInsets.all(context.hPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(child: SkeletonBox(width: 140, height: 24, radius: 6)),
          const SizedBox(height: 24),
          const SkeletonCard(
            padding: EdgeInsets.all(16),
            child: SkeletonListTile(avatarSize: 64),
          ),
          const SizedBox(height: 16),
          const SkeletonCard(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                SkeletonBox(width: double.infinity, height: 20, radius: 4),
                SizedBox(height: 12),
                SkeletonBox(width: double.infinity, height: 20, radius: 4),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: List.generate(
              4,
              (i) => Expanded(
                child: Container(
                  margin: EdgeInsets.only(right: i < 3 ? 12 : 0),
                  child: const SkeletonBox(width: double.infinity, height: 60, radius: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return Scaffold(
      backgroundColor: AppColors.frenchPorcelain,
      body: SafeArea(
        child: _isLoading
            ? _buildSkeleton()
            : SingleChildScrollView(
                padding: EdgeInsets.all(context.hPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──
              Center(
                child: Text(
                  lang.t('b2bProfile'),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.brown,
                  ),
                ),
              ),
              SizedBox(height: 24),

              // ── Avatar + Name ──
              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: AppColors.terracotta.withValues(alpha: 0.1),
                      child: Text(
                        _displayName.isNotEmpty
                            ? _displayName[0].toUpperCase()
                            : 'B',
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: AppColors.terracotta,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _businessName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.brown,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.mustardGold.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        lang.t('b2bBuyer'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.mustardGold,
                        ),
                      ),
                    ),
                    if (_location != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_on_outlined, size: 14, color: AppColors.brown.withValues(alpha: 0.5)),
                          const SizedBox(width: 4),
                          Text(
                            _location!,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.brown.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Contact Info ──
              _buildInfoCard([
                _buildInfoRow(Icons.email_outlined, lang.t('b2bEmail'), _user?.email ?? lang.t('b2bNotProvided')),
                if (_phone != null)
                  _buildInfoRow(Icons.phone_outlined, lang.t('b2bPhone'), _phone!),
              ]),
              const SizedBox(height: 16),

              // ── Stats ──
              LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = (constraints.maxWidth - 36) / 4;
                  final effectiveWidth = cardWidth < 60 ? 60.0 : cardWidth;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: effectiveWidth,
                        child: _buildStatCard(lang.t('b2bReq'), _stats['requirements'] ?? 0, AppColors.umbra, AppColors.penna),
                      ),
                      SizedBox(
                        width: effectiveWidth,
                        child: _buildStatCard(lang.t('b2bEnq'), _stats['enquiries'] ?? 0, AppColors.umbra, AppColors.hudson),
                      ),
                      SizedBox(
                        width: effectiveWidth,
                        child: _buildStatCard(lang.t('b2bOrders'), _stats['orders'] ?? 0, AppColors.umbra, AppColors.countryRubble),
                      ),
                      SizedBox(
                        width: effectiveWidth,
                        child: _buildStatCard(lang.t('b2bSaved'), _stats['saved'] ?? 0, AppColors.umbra, AppColors.farmersMarket),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),

              // ── Menu Items ──
              _buildMenuItem(
                Icons.bookmark_outline,
                lang.t('b2bSavedArtisans'),
                () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const B2BSavedArtisansScreen()));
                },
              ),
              _buildMenuItem(
                Icons.shopping_bag_outlined,
                lang.t('b2bMyOrders'),
                () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const B2BOrdersScreen()));
                },
              ),
              _buildMenuItem(
                Icons.list_alt_outlined,
                lang.t('b2bMyRequirements'),
                () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const B2BRequirementsScreen()));
                },
              ),
              _buildMenuItem(
                Icons.forum_outlined,
                lang.t('b2bMyEnquiries'),
                () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const B2BEnquiriesScreen()));
                },
              ),
              SizedBox(height: 24),

              // ── Logout ──
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isLoggingOut ? null : () => _logout(lang),
                  icon: _isLoggingOut
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.red),
                        )
                      : Icon(Icons.logout, color: Colors.red.shade700),
                  label: Text(
                    _isLoggingOut ? lang.t('b2bLoggingOut') : lang.t('logout'),
                    style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.red.withValues(alpha: 0.3)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.hudson,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.brown.withValues(alpha: 0.08)),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.brown.withValues(alpha: 0.5)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.brown.withValues(alpha: 0.5),
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.brown,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, int value, Color textColor, Color cardBg) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            '',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: textColor.withValues(alpha: 0.8),
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem(IconData icon, String label, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: AppColors.brown.withValues(alpha: 0.7)),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: AppColors.brown,
          ),
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: AppColors.brown.withValues(alpha: 0.3),
        ),
        onTap: onTap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        tileColor: Colors.white,
      ),
    );
  }
}
