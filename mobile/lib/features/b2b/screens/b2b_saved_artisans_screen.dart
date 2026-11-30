import 'package:flutter/material.dart';
import '../../../core/services/auth_service.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/helpers/responsive.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/widgets/skeleton.dart';
import '../services/b2b_service.dart';

class B2BSavedArtisansScreen extends StatefulWidget {
  const B2BSavedArtisansScreen({super.key});

  @override
  State<B2BSavedArtisansScreen> createState() => _B2BSavedArtisansScreenState();
}

class _B2BSavedArtisansScreenState extends State<B2BSavedArtisansScreen> {
  final B2BService _service = B2BService();
  List<Map<String, dynamic>> _savedArtisans = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    setState(() => _isLoading = true);
    final userId = AuthService().currentUser?.id ?? '';
    final saved = await _service.getSavedArtisans(userId);
    setState(() {
      _savedArtisans = saved;
      _isLoading = false;
    });
  }

  // ─── SKELETON LOADING ──────────────────────────────────────────────────────

  Widget _buildSkeleton() {
    return ListView.builder(
      padding: EdgeInsets.all(context.hPadding),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 6,
      itemBuilder: (context, index) => const SkeletonCard(
        child: Row(
          children: [
            SkeletonCircle(size: 48),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 130, height: 14, radius: 4),
                  SizedBox(height: 8),
                  SkeletonBox(width: 90, height: 11, radius: 4),
                ],
              ),
            ),
            SkeletonBox(width: 24, height: 24, radius: 6),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return Scaffold(
      backgroundColor: AppColors.frenchPorcelain,
      appBar: AppBar(
        backgroundColor: AppColors.frenchPorcelain,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: AppColors.brown),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          lang.t('b2bSavedArtisans'),
          style: TextStyle(
            color: AppColors.brown,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _isLoading
          ? _buildSkeleton()
          : _savedArtisans.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.bookmark_border, size: 64, color: AppColors.brown.withValues(alpha: 0.2)),
                      const SizedBox(height: 16),
                      Text(
                        lang.t('b2bNoSavedArtisans'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.brown.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.all(context.hPadding),
                  itemCount: _savedArtisans.length,
                  itemBuilder: (context, index) {
                    final saved = _savedArtisans[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.cardColors[index % AppColors.cardColors.length],
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.brown.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: AppColors.terracotta.withValues(alpha: 0.1),
                            child: const Icon(Icons.person, color: AppColors.terracotta),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  saved['name'] ?? lang.t('b2bArtisan'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.brown,
                                  ),
                                ),
                                Text(
                                  saved['craft_type'] ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.brown.withValues(alpha: 0.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.bookmark,
                              color: AppColors.terracotta,
                            ),
                            onPressed: () async {
                              final userId = AuthService().currentUser?.id ?? '';
                              await _service.unsaveArtisan(userId, saved['id'] ?? '');
                              _loadSaved();
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
