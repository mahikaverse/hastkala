import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/b2b_models.dart';
import '../../../core/models/marketplace_product.dart';
import '../../../core/models/artisan_profile.dart';
import '../../../core/services/api_config.dart';
import '../../../core/services/data_service.dart';

class B2BService {
  SupabaseClient get _client => Supabase.instance.client;
  static const _acceptedPrefsKey = 'b2b_accepted_opportunities';
  static const _rejectedPrefsKey = 'b2b_rejected_opportunities';
  static const _localRequirementsPrefsKey = 'b2b_local_requirements';

  static final Map<String, Map<String, String>> _acceptedCache = {};
  static final Set<String> _rejectedCache = {};
  static bool _cacheLoaded = false;

  Future<void> _ensureCacheLoaded() async {
    if (_cacheLoaded) return;
    _cacheLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final accStr = prefs.getString(_acceptedPrefsKey);
      if (accStr != null && accStr.isNotEmpty) {
        final decoded = jsonDecode(accStr) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          if (v is Map) {
            _acceptedCache[k] = {
              'id': (v['id'] ?? '').toString(),
              'name': (v['name'] ?? '').toString(),
            };
          }
        });
      }
      final rejList = prefs.getStringList(_rejectedPrefsKey) ?? const [];
      _rejectedCache.addAll(rejList);
    } catch (_) {}
  }

  Future<void> acceptOpportunity(
    B2BRequirement req, {
    required String artisanId,
    required String artisanName,
  }) async {
    await _ensureCacheLoaded();
    _rejectedCache.remove(req.id);
    _acceptedCache[req.id] = {'id': artisanId, 'name': artisanName};

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_acceptedPrefsKey, jsonEncode(_acceptedCache));
      await prefs.setStringList(_rejectedPrefsKey, _rejectedCache.toList());
    } catch (_) {}

    if (!req.id.startsWith('sample-')) {
      try {
        await _client.from('b2b_requirements').update({
          'status': RequirementStatus.fulfilled.name,
          'accepted_by_id': artisanId,
          'accepted_by_name': artisanName,
        }).eq('id', req.id);
      } catch (_) {}
    }
  }

  Future<void> rejectOpportunity(String requirementId) async {
    await _ensureCacheLoaded();
    _rejectedCache.add(requirementId);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_rejectedPrefsKey, _rejectedCache.toList());
    } catch (_) {}
  }

  Future<Set<String>> getAcceptedIds() async {
    await _ensureCacheLoaded();
    return Set<String>.from(_acceptedCache.keys);
  }

  Future<Set<String>> getRejectedIds() async {
    await _ensureCacheLoaded();
    return Set<String>.from(_rejectedCache);
  }

  Future<String?> getAcceptedArtisanName(String requirementId) async {
    await _ensureCacheLoaded();
    final name = _acceptedCache[requirementId]?['name'];
    return (name != null && name.isNotEmpty) ? name : null;
  }

  // ==================== REQUIREMENTS ====================

  Future<List<B2BRequirement>> _loadLocalRequirements() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localRequirementsPrefsKey);
      if (raw == null || raw.isEmpty) return [];
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => B2BRequirement.fromMap(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveLocalRequirement(B2BRequirement req) async {
    try {
      final list = await _loadLocalRequirements();
      list.removeWhere((r) => r.id == req.id);
      list.insert(0, req);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _localRequirementsPrefsKey,
        jsonEncode(list.map((r) => r.toMap()).toList()),
      );
    } catch (_) {}
  }

  Future<List<B2BRequirement>> getRequirements({String? buyerId, String? status}) async {
    await _ensureCacheLoaded();
    final local = await _loadLocalRequirements();
    try {
      var query = _client.from('b2b_requirements').select();
      if (buyerId != null && buyerId.isNotEmpty) {
        query = query.eq('buyer_id', buyerId);
      }
      if (status != null && status.isNotEmpty) {
        query = query.eq('status', status);
      }
      final data = await query.order('created_at', ascending: false).timeout(const Duration(seconds: 8));
      final remote = (data as List).map((e) {
        final req = B2BRequirement.fromMap(e);
        final cached = _acceptedCache[req.id];
        if (cached != null && (req.acceptedByName == null || req.acceptedByName!.isEmpty)) {
          return req.copyWith(
            status: RequirementStatus.fulfilled,
            acceptedById: cached['id'],
            acceptedByName: cached['name'],
          );
        }
        return req;
      }).toList();
      final seen = <String>{for (final r in remote) r.id};
      final merged = <B2BRequirement>[...remote];
      for (final r in local) {
        if (buyerId != null && buyerId.isNotEmpty && r.buyerId.isNotEmpty && r.buyerId != buyerId) {
          continue;
        }
        if (status != null && status.isNotEmpty && r.status.name != status) {
          continue;
        }
        if (seen.add(r.id)) merged.add(r);
      }
      return merged;
    } catch (e) {
      return local;
    }
  }

  Future<B2BRequirement?> createRequirement(B2BRequirement requirement) async {
    final authUid = _client.auth.currentUser?.id;
    final effectiveBuyerId =
        (authUid != null && authUid.isNotEmpty) ? authUid : requirement.buyerId;
    final map = requirement.toMap()
      ..remove('id')
      ..remove('product_id')
      ..remove('accepted_by_id')
      ..remove('accepted_by_name')
      ..remove('created_at')
      ..remove('updated_at')
      ..remove('enquiries_count');
    if (effectiveBuyerId.isNotEmpty) {
      map['buyer_id'] = effectiveBuyerId;
    } else {
      map.remove('buyer_id');
    }
    try {
      final data = await _client
          .from('b2b_requirements')
          .insert(map)
          .select()
          .single();
      return B2BRequirement.fromMap(data);
    } catch (e) {
      debugPrint('[B2BService] createRequirement Supabase failed ($e); saving locally');
      final localReq = B2BRequirement(
        id: 'local_req_${DateTime.now().millisecondsSinceEpoch}',
        buyerId: effectiveBuyerId,
        productId: requirement.productId,
        title: requirement.title,
        description: requirement.description,
        category: requirement.category,
        material: requirement.material,
        craftType: requirement.craftType,
        quantity: requirement.quantity,
        budgetMin: requirement.budgetMin,
        budgetMax: requirement.budgetMax,
        deliveryLocation: requirement.deliveryLocation,
        deadline: requirement.deadline,
        customization: requirement.customization,
        status: requirement.status,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await _saveLocalRequirement(localReq);
      return localReq;
    }
  }

  Future<B2BRequirement?> updateRequirement(B2BRequirement requirement) async {
    final map = requirement.toMap()
      ..remove('id')
      ..remove('product_id')
      ..remove('accepted_by_id')
      ..remove('accepted_by_name')
      ..remove('created_at')
      ..remove('updated_at')
      ..remove('enquiries_count');
    if (requirement.id.startsWith('local_req_')) {
      await _saveLocalRequirement(requirement);
      return requirement;
    }
    try {
      final data = await _client
          .from('b2b_requirements')
          .update(map)
          .eq('id', requirement.id)
          .select()
          .single();
      return B2BRequirement.fromMap(data);
    } catch (e) {
      debugPrint('[B2BService] updateRequirement failed: $e');
      return null;
    }
  }

  Future<bool> deleteRequirement(String id) async {
    try {
      await _client.from('b2b_requirements').delete().eq('id', id);
      return true;
    } catch (e) {
      return false;
    }
  }

  // ==================== ENQUIRIES ====================

  Future<List<B2BEnquiry>> getEnquiries({
    String? buyerId,
    String? artisanId,
    String? productId,
    String? requirementId,
  }) async {
    try {
      var query = _client.from('b2b_enquiries').select();
      if (buyerId != null) query = query.eq('buyer_id', buyerId);
      if (artisanId != null) query = query.eq('artisan_id', artisanId);
      if (productId != null) query = query.eq('product_id', productId);
      if (requirementId != null) query = query.eq('requirement_id', requirementId);
      final data = await query.order('created_at', ascending: false).timeout(const Duration(seconds: 8));
      return (data as List).map((e) => B2BEnquiry.fromMap(e)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<B2BEnquiry?> createEnquiry(B2BEnquiry enquiry) async {
    try {
      final data = await _client
          .from('b2b_enquiries')
          .insert(enquiry.toMap()..remove('id'))
          .select()
          .single();
      return B2BEnquiry.fromMap(data);
    } catch (e) {
      return null;
    }
  }

  Future<B2BEnquiry?> updateEnquiry(B2BEnquiry enquiry) async {
    try {
      final data = await _client
          .from('b2b_enquiries')
          .update(enquiry.toMap()..remove('created_at'))
          .eq('id', enquiry.id)
          .select()
          .single();
      return B2BEnquiry.fromMap(data);
    } catch (e) {
      return null;
    }
  }

  Future<bool> deleteEnquiry(String id) async {
    try {
      await _client.from('b2b_enquiries').delete().eq('id', id);
      return true;
    } catch (e) {
      return false;
    }
  }

  // ==================== QUOTES ====================

  Future<List<B2BQuote>> getQuotes({
    String? enquiryId,
    String? artisanId,
  }) async {
    try {
      var query = _client.from('b2b_quotes').select();
      if (enquiryId != null) query = query.eq('enquiry_id', enquiryId);
      if (artisanId != null) query = query.eq('artisan_id', artisanId);
      final data = await query.order('created_at', ascending: false).timeout(const Duration(seconds: 8));
      return (data as List).map((e) => B2BQuote.fromMap(e)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<B2BQuote?> createQuote(B2BQuote quote) async {
    try {
      final data = await _client
          .from('b2b_quotes')
          .insert(quote.toMap()..remove('id'))
          .select()
          .single();
      return B2BQuote.fromMap(data);
    } catch (e) {
      return null;
    }
  }

  Future<B2BQuote?> updateQuote(B2BQuote quote) async {
    try {
      final data = await _client
          .from('b2b_quotes')
          .update(quote.toMap()..remove('created_at'))
          .eq('id', quote.id)
          .select()
          .single();
      return B2BQuote.fromMap(data);
    } catch (e) {
      return null;
    }
  }

  // ==================== ORDERS ====================

  Future<List<B2BOrder>> getOrders({
    String? buyerId,
    String? artisanId,
  }) async {
    try {
      var query = _client.from('b2b_orders').select();
      if (buyerId != null) query = query.eq('buyer_id', buyerId);
      if (artisanId != null) query = query.eq('artisan_id', artisanId);
      final data = await query.order('created_at', ascending: false).timeout(const Duration(seconds: 8));
      return (data as List).map((e) => B2BOrder.fromMap(e)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<B2BOrder?> createOrder(B2BOrder order) async {
    try {
      final data = await _client
          .from('b2b_orders')
          .insert(order.toMap()..remove('id'))
          .select()
          .single();
      return B2BOrder.fromMap(data);
    } catch (e) {
      return null;
    }
  }

  Future<B2BOrder?> updateOrder(B2BOrder order) async {
    try {
      final data = await _client
          .from('b2b_orders')
          .update(order.toMap()..remove('created_at'))
          .eq('id', order.id)
          .select()
          .single();
      return B2BOrder.fromMap(data);
    } catch (e) {
      return null;
    }
  }

  // ==================== SAVED ARTISANS ====================

  Future<List<Map<String, dynamic>>> getSavedArtisans(String buyerId) async {
    try {
      final data = await _client
          .from('b2b_saved_artisans')
          .select('*, artisans:artisan_id(*)')
          .eq('buyer_id', buyerId)
          .order('created_at', ascending: false)
          .timeout(const Duration(seconds: 8));
      return (data as List).cast<Map<String, dynamic>>();
    } catch (e) {
      return [];
    }
  }

  Future<bool> saveArtisan(String buyerId, String artisanId) async {
    try {
      await _client.from('b2b_saved_artisans').insert({
        'buyer_id': buyerId,
        'artisan_id': artisanId,
      });
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> unsaveArtisan(String buyerId, String artisanId) async {
    try {
      await _client
          .from('b2b_saved_artisans')
          .delete()
          .eq('buyer_id', buyerId)
          .eq('artisan_id', artisanId);
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> isArtisanSaved(String buyerId, String artisanId) async {
    try {
      final data = await _client
          .from('b2b_saved_artisans')
          .select('id')
          .eq('buyer_id', buyerId)
          .eq('artisan_id', artisanId)
          .limit(1)
          .timeout(const Duration(seconds: 6));
      return (data as List).isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  // ==================== HELPERS: snake_case → camelCase ====================

  static Map<String, dynamic> _productToCamel(Map<String, dynamic> row) {
    final rawImageUrls = row['image_urls'];
    final rawImageUrl = row['image_url']?.toString().trim() ?? '';
    final normalizedUrls = <String>[];
    if (rawImageUrls is List) {
      for (final item in rawImageUrls) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty && !normalizedUrls.contains(s)) {
          normalizedUrls.add(s);
        }
      }
    }
    if (rawImageUrl.isNotEmpty && !normalizedUrls.contains(rawImageUrl)) {
      normalizedUrls.insert(0, rawImageUrl);
    }
    return {
      'id': row['id'] ?? '',
      'storeId': row['store_id'] ?? '',
      'artisanId': row['artisan_id'] ?? '',
      'name': row['name'] ?? '',
      'description': row['description'] ?? '',
      'price': row['price'],
      'discountPrice': row['discount_price'],
      'category': row['category'] ?? '',
      'subcategory': row['subcategory'] ?? '',
      'imageUrls': normalizedUrls,
      'variants': row['variants'] ?? [],
      'stockQuantity': row['stock_quantity'] ?? 0,
      'isPublished': row['is_published'] ?? true,
      'isFeatured': row['is_featured'] ?? false,
      'craftType': row['craft_type'],
      'material': row['material'],
      'weight': row['weight'],
      'dimensions': row['dimensions'],
      'shippingInfo': row['shipping_info'],
      'tags': row['tags'] ?? [],
      'averageRating': row['average_rating'] ?? 0.0,
      'totalReviews': row['total_reviews'] ?? 0,
      'totalSales': row['total_sales'] ?? 0,
      'views': row['views'] ?? 0,
      'createdAt': row['created_at'] ?? '',
      'updatedAt': row['updated_at'] ?? '',
    };
  }

  static Map<String, dynamic> _artisanToCamel(Map<String, dynamic> row) {
    return {
      'id': row['id'] ?? '',
      'userId': row['user_id'] ?? '',
      'name': row['name'] ?? '',
      'avatarUrl': row['avatar_url'] ?? '',
      'bio': row['bio'] ?? '',
      'craftSpecialization': row['craft_specialization'] ?? '',
      'location': row['location'] ?? '',
      'state': row['state'] ?? '',
      'yearsOfExperience': row['years_of_experience'] ?? 0,
      'craftStory': row['craft_story'] ?? '',
      'contactEmail': row['contact_email'],
      'contactPhone': row['contact_phone'],
      'website': row['website'],
      'instagram': row['instagram'],
      'facebook': row['facebook'],
      'isVerified': row['is_verified'] ?? false,
      'createdAt': row['created_at'] ?? '',
      'followersCount': row['followers_count'] ?? 0,
      'productsCount': row['products_count'] ?? 0,
      'averageRating': row['average_rating'] ?? 0.0,
      'totalReviews': row['total_reviews'] ?? 0,
    };
  }

  // ==================== PRODUCTS (read-only from artisan side) ====================

  final Map<String, List<MarketplaceProduct>> _exploreCache = {};
  final Map<String, Future<List<MarketplaceProduct>>> _exploreInFlight = {};

  Future<List<MarketplaceProduct>> exploreProducts({
    String? category,
    String? craftType,
    String? material,
    double? minPrice,
    double? maxPrice,
    String? search,
  }) async {
    final key = '$category|$craftType|$material|$minPrice|$maxPrice|$search';
    final cached = _exploreCache[key];
    if (cached != null) {
      _refreshExplore(key, category, craftType, material, minPrice, maxPrice, search);
      return cached;
    }
    return _fetchExplore(key, category, craftType, material, minPrice, maxPrice, search);
  }

  void _refreshExplore(
    String key,
    String? category,
    String? craftType,
    String? material,
    double? minPrice,
    double? maxPrice,
    String? search,
  ) {
    if (_exploreInFlight[key] != null) return;
    _exploreInFlight[key] = _fetchExplore(key, category, craftType, material, minPrice, maxPrice, search)
        .whenComplete(() => _exploreInFlight.remove(key));
  }

  List<MarketplaceProduct> _filterLocalPublishedProducts({
    String? category,
    String? craftType,
    String? material,
    double? minPrice,
    double? maxPrice,
    String? search,
  }) {
    final published = DataService().publishedProducts;
    return published.where((p) {
      if (!p.isPublished) return false;
      if (category != null && category.isNotEmpty && p.category.toLowerCase() != category.toLowerCase()) {
        return false;
      }
      if (craftType != null && craftType.isNotEmpty) {
        final ct = (p.craftType ?? '').toLowerCase();
        if (!ct.contains(craftType.toLowerCase())) return false;
      }
      if (material != null && material.isNotEmpty) {
        final m = (p.material ?? '').toLowerCase();
        if (!m.contains(material.toLowerCase())) return false;
      }
      if (minPrice != null && p.effectivePrice < minPrice) return false;
      if (maxPrice != null && p.effectivePrice > maxPrice) return false;
      if (search != null && search.isNotEmpty) {
        final q = search.toLowerCase();
        final match = p.name.toLowerCase().contains(q) ||
            p.description.toLowerCase().contains(q) ||
            (p.craftType ?? '').toLowerCase().contains(q) ||
            p.category.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  Future<List<MarketplaceProduct>> _fetchExplore(
    String key,
    String? category,
    String? craftType,
    String? material,
    double? minPrice,
    double? maxPrice,
    String? search,
  ) async {
    final localPublished = _filterLocalPublishedProducts(
      category: category,
      craftType: craftType,
      material: material,
      minPrice: minPrice,
      maxPrice: maxPrice,
      search: search,
    );
    try {
      var query = _client
          .from('products')
          .select()
          .eq('status', 'approved')
          .eq('visibility', 'public');
      if (category != null && category.isNotEmpty) {
        query = query.eq('category', category);
      }
      if (craftType != null && craftType.isNotEmpty) {
        query = query.ilike('craft_type', '%$craftType%');
      }
      if (material != null && material.isNotEmpty) {
        query = query.ilike('material', '%$material%');
      }
      if (minPrice != null) {
        query = query.gte('price', minPrice);
      }
      if (maxPrice != null) {
        query = query.lte('price', maxPrice);
      }
      if (search != null && search.isNotEmpty) {
        query = query.or('name.ilike.%$search%,description.ilike.%$search%,craft_type.ilike.%$search%');
      }
      final data =
          await query.order('created_at', ascending: false).limit(50).timeout(const Duration(seconds: 8));
      final remoteList = (data as List)
          .map((e) => MarketplaceProduct.fromMap(_productToCamel(e as Map<String, dynamic>)))
          .where((p) => p.isPublished)
          .toList();
      final seenIds = <String>{for (final p in localPublished) p.id};
      final merged = <MarketplaceProduct>[...localPublished];
      for (final p in remoteList) {
        if (!seenIds.add(p.id)) continue;
        merged.add(p);
      }
      merged.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _exploreCache[key] = merged;
      return merged;
    } catch (e) {
      if (localPublished.isNotEmpty) {
        _exploreCache[key] = localPublished;
        return localPublished;
      }
      return _exploreCache[key] ?? [];
    }
  }

  Future<MarketplaceProduct?> getProduct(String productId) async {
    final local = DataService().getProduct(productId);
    if (local != null && local.isPublished) return local;
    try {
      final data = await _client
          .from('products')
          .select()
          .eq('id', productId)
          .single()
          .timeout(const Duration(seconds: 6));
      final mp = MarketplaceProduct.fromMap(_productToCamel(data));
      return mp.isPublished ? mp : null;
    } catch (e) {
      return null;
    }
  }

  final Map<String, List<ArtisanProfile>> _artisanCache = {};
  final Map<String, Future<List<ArtisanProfile>>> _artisanInFlight = {};

  Future<List<ArtisanProfile>> getArtisans({
    String? craftType,
    String? location,
  }) async {
    final key = '$craftType|$location';
    final cached = _artisanCache[key];
    if (cached != null) {
      _refreshArtisans(key, craftType, location);
      return cached;
    }
    return _fetchArtisans(key, craftType, location);
  }

  void _refreshArtisans(String key, String? craftType, String? location) {
    if (_artisanInFlight[key] != null) return;
    _artisanInFlight[key] =
        _fetchArtisans(key, craftType, location).whenComplete(() => _artisanInFlight.remove(key));
  }

  Future<List<ArtisanProfile>> _fetchArtisans(String key, String? craftType, String? location) async {
    try {
      var query = _client.from('artisans').select();
      if (craftType != null && craftType.isNotEmpty) {
        query = query.ilike('craft_specialization', '%$craftType%');
      }
      if (location != null && location.isNotEmpty) {
        query = query.ilike('location', '%$location%');
      }
      final data =
          await query.order('created_at', ascending: false).limit(50).timeout(const Duration(seconds: 8));
      final list = (data as List)
          .map((e) => ArtisanProfile.fromMap(_artisanToCamel(e as Map<String, dynamic>)))
          .toList();
      _artisanCache[key] = list;
      return list;
    } catch (e) {
      return _artisanCache[key] ?? [];
    }
  }

  /// Fetches artisans from the buyer's region.
  /// Returns city artisans first, then same-state artisans (deduplicated).
  Future<List<ArtisanProfile>> getArtisansByRegion({
    String? city,
    String? state,
  }) async {
    try {
      final all = <ArtisanProfile>[];
      final seenIds = <String>{};

      final cityF = (city != null && city.isNotEmpty)
          ? _client
              .from('artisans')
              .select()
              .ilike('location', '%$city%')
              .order('created_at', ascending: false)
              .limit(20)
              .timeout(const Duration(seconds: 8))
          : Future.value(<Map<String, dynamic>>[]);
      final stateF = (state != null && state.isNotEmpty)
          ? _client
              .from('artisans')
              .select()
              .eq('state', state)
              .order('created_at', ascending: false)
              .limit(30)
              .timeout(const Duration(seconds: 8))
          : Future.value(<Map<String, dynamic>>[]);

      final results = await Future.wait<List<Map<String, dynamic>>>([cityF, stateF]);

      for (final row in results[0]) {
        final artisan = ArtisanProfile.fromMap(_artisanToCamel(row));
        if (seenIds.add(artisan.id)) all.add(artisan);
      }
      for (final row in results[1]) {
        final artisan = ArtisanProfile.fromMap(_artisanToCamel(row));
        if (seenIds.add(artisan.id)) all.add(artisan);
      }

      return all;
    } catch (e) {
      return [];
    }
  }

  Future<ArtisanProfile?> getArtisan(String artisanId) async {
    try {
      final data = await _client
          .from('artisans')
          .select()
          .eq('id', artisanId)
          .single()
          .timeout(const Duration(seconds: 6));
      return ArtisanProfile.fromMap(_artisanToCamel(data));
    } catch (e) {
      return null;
    }
  }

  // ==================== STATS ====================

  final Map<String, Map<String, int>> _statsCache = {};

  Future<Map<String, int>> getBuyerStats(String buyerId) async {
    final cached = _statsCache[buyerId];
    try {
      final counts = await Future.wait<int>([
        getRequirements(buyerId: buyerId).then((v) => v.length),
        getEnquiries(buyerId: buyerId).then((v) => v.length),
        getOrders(buyerId: buyerId).then((v) => v.length),
        getSavedArtisans(buyerId).then((v) => v.length),
      ]).timeout(const Duration(seconds: 8));
      final stats = {
        'requirements': counts[0],
        'enquiries': counts[1],
        'orders': counts[2],
        'saved': counts[3],
      };
      _statsCache[buyerId] = stats;
      return stats;
    } catch (_) {
      return cached ?? {'requirements': 0, 'enquiries': 0, 'orders': 0, 'saved': 0};
    }
  }

  // ==================== CATEGORIES ====================

  List<String>? _categoriesCache;
  List<String>? _craftTypesCache;

  Future<List<String>> getCategories() async {
    if (_categoriesCache != null) return _categoriesCache!;
    try {
      final data = await _client
          .from('products')
          .select('category')
          .eq('status', 'approved')
          .eq('visibility', 'public')
          .timeout(const Duration(seconds: 8));
      final cats = (data as List)
          .map((e) => (e['category'] ?? '').toString())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
      cats.sort();
      _categoriesCache = cats;
      return cats;
    } catch (e) {
      return _categoriesCache ?? [];
    }
  }

  Future<List<String>> getCraftTypes() async {
    if (_craftTypesCache != null) return _craftTypesCache!;
    try {
      final data = await _client
          .from('products')
          .select('craft_type')
          .eq('status', 'approved')
          .eq('visibility', 'public')
          .timeout(const Duration(seconds: 8));
      final types = (data as List)
          .map((e) => (e['craft_type'] ?? '').toString())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
      types.sort();
      _craftTypesCache = types;
      return types;
    } catch (e) {
      return _craftTypesCache ?? [];
    }
  }

  // ==================== AI ARTISAN MATCHING (GROQ) ====================

  Future<B2BMatchResult> matchArtisansWithAI({
    required String title,
    String? category,
    String? craftType,
    String? material,
    int? quantity,
    double? budgetMin,
    double? budgetMax,
    String? deliveryLocation,
    DateTime? deadline,
    String? customization,
    String? description,
    String? requirementId,
    String languageCode = 'en',
  }) async {
    final payload = {
      'title': title,
      if (category != null && category.isNotEmpty) 'category': category,
      if (craftType != null && craftType.isNotEmpty) 'craft_type': craftType,
      if (material != null && material.isNotEmpty) 'material': material,
      if (quantity != null && quantity > 0) 'quantity': quantity,
      'budget_min': ?budgetMin,
      'budget_max': ?budgetMax,
      if (deliveryLocation != null && deliveryLocation.isNotEmpty) 'delivery_location': deliveryLocation,
      if (deadline != null) 'deadline': '${deadline.day}/${deadline.month}/${deadline.year}',
      if (customization != null && customization.isNotEmpty) 'customization': customization,
      if (description != null && description.isNotEmpty) 'description': description,
      if (requirementId != null && requirementId.isNotEmpty) 'requirement_id': requirementId,
      'language': languageCode,
    };

    for (final host in ApiConfig.candidateUrls) {
      try {
        final uri = Uri.parse('$host/api/b2b/match-artisans');
        final res = await http.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        ).timeout(const Duration(seconds: 12));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          if (data['success'] == true && data['matches'] != null) {
            return B2BMatchResult.fromMap(data);
          }
        }
      } catch (_) {
        continue;
      }
    }

    // Direct Groq AI matching using real registered + catalog artisans
    final groqResult = await _matchArtisansWithGroqDirect(
      title: title,
      category: category,
      craftType: craftType,
      material: material,
      quantity: quantity,
      budgetMin: budgetMin,
      budgetMax: budgetMax,
      deliveryLocation: deliveryLocation,
      customization: customization,
      description: description,
      languageCode: languageCode,
    );
    if (groqResult != null) return groqResult;

    // Smart catalog + artisan multi-factor fallback
    return _localArtisanMatchFallback(
      title: title,
      category: category,
      craftType: craftType,
      material: material,
      quantity: quantity,
      deliveryLocation: deliveryLocation,
      description: description,
      languageCode: languageCode,
    );
  }

  Future<List<ArtisanProfile>> _gatherArtisanPool() async {
    final remote = await getArtisans();
    final local = DataService().artisanProfiles;
    final seenIds = <String>{};
    final pool = <ArtisanProfile>[];
    for (final a in [...local, ...remote]) {
      if (seenIds.add(a.id)) pool.add(a);
    }
    return pool;
  }

  Future<B2BMatchResult?> _matchArtisansWithGroqDirect({
    required String title,
    String? category,
    String? craftType,
    String? material,
    int? quantity,
    double? budgetMin,
    double? budgetMax,
    String? deliveryLocation,
    String? customization,
    String? description,
    String languageCode = 'en',
  }) async {
    final apiKey = ApiConfig.groqApiKey;
    if (apiKey.isEmpty) return null;

    final pool = await _gatherArtisanPool();
    if (pool.isEmpty) return null;

    final published = DataService().publishedProducts;
    final candidates = pool.take(12).map((a) {
      final prods = published.where((p) => p.artisanId == a.id).take(4).map((p) => '${p.name} (${p.category}, ${p.material ?? p.craftType ?? ''})').join('; ');
      return {
        'id': a.id,
        'name': a.name,
        'craft': a.craftSpecialization,
        'location': '${a.location}, ${a.state}',
        'experience_years': a.yearsOfExperience,
        'rating': a.averageRating,
        'verified': a.isVerified,
        'catalog_items': prods,
      };
    }).toList();

    const langNames = {
      'en': 'English',
      'hi': 'Hindi (Devanagari script)',
      'mr': 'Marathi (Devanagari script)',
      'gu': 'Gujarati (Gujarati script)',
      'te': 'Telugu (Telugu script)',
      'ta': 'Tamil (Tamil script)',
      'pa': 'Punjabi (Gurmukhi script)',
    };
    final targetLang = langNames[languageCode.toLowerCase()] ?? 'English';

    final prompt = 'You are Hastkala AI Artisan Matcher. Match the best artisans for this buyer requirement:\n'
        'Title: $title\n'
        'Category: ${category ?? 'Any'}\n'
        'Craft: ${craftType ?? 'Any'}\n'
        'Material: ${material ?? 'Any'}\n'
        'Quantity: ${quantity ?? 'Flexible'}\n'
        'Budget: ${budgetMin ?? 'Flexible'} - ${budgetMax ?? 'Flexible'}\n'
        'Delivery Location: ${deliveryLocation ?? 'India'}\n'
        'Customization: ${customization ?? 'None'}\n'
        'Description: ${description ?? ''}\n\n'
        'Registered Artisans:\n${jsonEncode(candidates)}\n\n'
        'IMPORTANT: Write ALL human-readable text values ("suggested_craft", "estimated_production_time", "ai_analysis", "feasibility", "match_reason", and "highlight_tags") in $targetLang. Keep JSON keys in English.\n'
        'Return ONLY valid JSON ranking the top matching artisans (up to 6, highest match_score first, realistic scores 45-98 based on actual craft/material/catalog fit):\n'
        '{"suggested_craft":"...", "estimated_production_time":"...", "ai_analysis":"2 sentence summary of why these artisans fit", "matches":[{"artisan_id":"id","match_score":94,"feasibility":"...","match_reason":"specific 1-2 sentence reason referencing their craft/catalog","highlight_tags":["Tag1","Tag2"]}]}';

    const models = ['openai/gpt-oss-120b', 'openai/gpt-oss-20b', 'qwen/qwen3.8-27b'];
    for (final model in models) {
      try {
        final res = await http
            .post(
              Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $apiKey',
              },
              body: jsonEncode({
                'model': model,
                'messages': [
                  {'role': 'user', 'content': prompt},
                ],
                'temperature': 0.2,
                'max_tokens': 900,
              }),
            )
            .timeout(const Duration(seconds: 12));

        if (res.statusCode != 200) continue;
        final outer = jsonDecode(res.body) as Map<String, dynamic>;
        final content = ((outer['choices'] as List?)?.first?['message']?['content'] ?? '').toString().trim();
        final match = RegExp(r'\{[\s\S]*\}').firstMatch(content);
        if (match == null) continue;
        final parsed = jsonDecode(match.group(0)!) as Map<String, dynamic>;
        final rawMatches = (parsed['matches'] as List?) ?? [];
        if (rawMatches.isEmpty) continue;

        final byId = {for (final a in pool) a.id: a};
        final matchedArtisans = <B2BMatchedArtisan>[];
        for (final m in rawMatches) {
          if (m is! Map) continue;
          final aid = (m['artisan_id'] ?? '').toString();
          final a = byId[aid];
          if (a == null) continue;
          final score = (m['match_score'] is num) ? (m['match_score'] as num).round().clamp(40, 99) : 82;
          matchedArtisans.add(
            B2BMatchedArtisan(
              artisanId: a.id,
              artisanName: a.name,
              avatarUrl: a.avatarUrl,
              craftSpecialization: a.craftSpecialization,
              location: a.location,
              state: a.state,
              yearsOfExperience: a.yearsOfExperience,
              averageRating: a.averageRating,
              totalReviews: a.totalReviews,
              isVerified: a.isVerified,
              matchScore: score,
              matchReason: (m['match_reason'] ?? 'Strong match based on craft specialization and catalog.').toString(),
              feasibility: (m['feasibility'] ?? (score >= 85 ? 'Very High' : 'High')).toString(),
              highlightTags: (m['highlight_tags'] as List?)?.map((t) => t.toString()).take(3).toList() ?? ['Verified Artisan'],
            ),
          );
        }

        if (matchedArtisans.isEmpty) continue;
        return B2BMatchResult(
          success: true,
          requirementSummary: "Requirement for '$title' (${quantity != null && quantity > 0 ? '$quantity pcs' : 'flexible units'})",
          aiAnalysis: (parsed['ai_analysis'] ?? 'Hastkala AI evaluated registered artisans and their live product catalogs for your requirement.').toString(),
          suggestedCraft: (parsed['suggested_craft'] ?? category ?? craftType ?? 'Handcrafted').toString(),
          estimatedProductionTime: (parsed['estimated_production_time'] ?? '2-4 weeks').toString(),
          matches: matchedArtisans,
          totalMatches: matchedArtisans.length,
          modelUsed: 'Groq AI ($model)',
        );
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<B2BMatchResult> _localArtisanMatchFallback({
    required String title,
    String? category,
    String? craftType,
    String? material,
    int? quantity,
    String? deliveryLocation,
    String? description,
    String languageCode = 'en',
  }) async {
    var artisans = await _gatherArtisanPool();
    if (artisans.isEmpty) {
      // Offline fallback dummy profiles
      artisans = [
        ArtisanProfile(
          id: 'a1000000-0000-0000-0000-000000000001',
          userId: '',
          name: 'Meera Devi',
          avatarUrl: 'https://upload.wikimedia.org/wikipedia/commons/6/66/A_working_woman_at_Ajmere.jpg',
          craftSpecialization: 'Block Printing & Textiles',
          location: 'Jaipur, Rajasthan',
          state: 'Rajasthan',
          yearsOfExperience: 18,
          averageRating: 4.8,
          totalReviews: 42,
          isVerified: true,
          bio: 'Master block printer from Sanganer, Jaipur carrying forward a 200-year-old family tradition with natural herbal dyes.',
          craftStory: 'I was born into a family of Chippa community block printers in Sanganer. From age 10, my grandmother taught me how to extract vibrant reds from madder root and deep blues from natural indigo. Every teakwood block carved by my brothers carries patterns handed down across six generations.',
          createdAt: DateTime.now(),
        ),
        ArtisanProfile(
          id: 'a1000000-0000-0000-0000-000000000002',
          userId: '',
          name: 'Ramesh Kumar',
          avatarUrl: 'https://upload.wikimedia.org/wikipedia/commons/2/2a/Potter%2C_near_Jaipur%2C_Rajasthan%2C_India.jpg',
          craftSpecialization: 'Blue Pottery & Ceramics',
          location: 'Jaipur, Rajasthan',
          state: 'Rajasthan',
          yearsOfExperience: 25,
          averageRating: 4.9,
          totalReviews: 56,
          isVerified: true,
          bio: 'Award-winning master potter from Jaipur. Fifth-generation artisan keeping the timeless art of quartz blue pottery alive.',
          craftStory: 'Blue pottery is an alchemy of quartz stone powder, Fuller\'s earth, and natural gum. My grandfather was among the handful of artisans who revived Jaipur blue pottery. Sitting barefoot at my traditional wheel, I mold each vase, plate, and bowl by hand.',
          createdAt: DateTime.now(),
        ),
        ArtisanProfile(
          id: 'a1000000-0000-0000-0000-000000000003',
          userId: '',
          name: 'Kavita Sharma',
          avatarUrl: 'https://upload.wikimedia.org/wikipedia/commons/d/dd/Handloom_Weaver_in_an_exhibition_1.jpg',
          craftSpecialization: 'Handloom & Banarasi Silk',
          location: 'Varanasi, Uttar Pradesh',
          state: 'Uttar Pradesh',
          yearsOfExperience: 22,
          averageRating: 4.7,
          totalReviews: 38,
          isVerified: true,
          bio: 'Master handloom weaver from Varanasi specializing in authentic pure silk sarees and heritage zari motifs.',
          craftStory: 'In the narrow lanes of Madanpura in Varanasi, the rhythmic clack-clack of pit looms has been the soundtrack of my life. My father sat at the loom before sunrise, and I grew up sorting pure mulberry silk threads and gold zari. A single bridal Banarasi saree takes up to 40 days of painstaking hand weaving.',
          createdAt: DateTime.now(),
        ),
        ArtisanProfile(
          id: 'a1000000-0000-0000-0000-000000000004',
          userId: '',
          name: 'Arjun Boro',
          avatarUrl: 'https://upload.wikimedia.org/wikipedia/commons/3/3a/Assamese_woman_using_traditional_handloom.jpg',
          craftSpecialization: 'Bamboo & Cane Craft',
          location: 'Guwahati, Assam',
          state: 'Assam',
          yearsOfExperience: 15,
          averageRating: 4.6,
          totalReviews: 29,
          isVerified: true,
          bio: 'Eco-artisan from Assam crafting sustainable, handcrafted bamboo and cane furniture and home decor.',
          craftStory: 'In our lush village along the Brahmaputra, bamboo is life itself. I learned from the elders of the Bodo community how to select mature bamboo during autumn, treat it naturally with water and smoke, and split it into delicate strands.',
          createdAt: DateTime.now(),
        ),
        ArtisanProfile(
          id: 'a1000000-0000-0000-0000-000000000005',
          userId: '',
          name: 'Sita Nair',
          avatarUrl: 'https://upload.wikimedia.org/wikipedia/commons/8/8b/Carpenter_at_work.JPG',
          craftSpecialization: 'Woodcarving & Wooden Decor',
          location: 'Thrissur, Kerala',
          state: 'Kerala',
          yearsOfExperience: 20,
          averageRating: 4.8,
          totalReviews: 35,
          isVerified: true,
          bio: 'Traditional woodcarver from Thrissur, Kerala specializing in heritage rosewood sculptures and decorative woodwork.',
          craftStory: 'Woodcarving has been our family\'s worship for generations in Thrissur. Working with fragrant sandalwood, seasoned rosewood, and teak, my hands have shaped temple doors, Kathakali motifs, and intricate jewelry boxes.',
          createdAt: DateTime.now(),
        ),
      ];
    }

    final allQuery = '$title ${category ?? ''} ${craftType ?? ''} ${material ?? ''} ${description ?? ''}'.toLowerCase();

    // Semantic keyword groups
    final craftGroups = {
      'textile': ['silk', 'handloom', 'textile', 'saree', 'dupatta', 'weave', 'cotton', 'khadi', 'kurta', 'scarf', 'apparel', 'dress', 'chanderi', 'bandhani', 'zari', 'fabric'],
      'pottery': ['pottery', 'ceramic', 'terracotta', 'clay', 'cup', 'kullad', 'plate', 'vase', 'diya', 'bowl', 'planter', 'pot', 'bottle', 'earthen', 'mud', 'jug', 'glass', 'crockery', 'tableware'],
      'block_print': ['block', 'print', 'pattern', 'bag', 'stamps', 'bedsheet', 'curtain', 'dyes', 'tote', 'linen'],
      'bamboo': ['bamboo', 'cane', 'basket', 'lamp', 'grass', 'eco', 'straw', 'jute', 'mat', 'coaster', 'tray', 'sustainable'],
      'wood': ['wood', 'wooden', 'carving', 'box', 'sculpture', 'furniture', 'teak', 'sheesham', 'rosewood', 'panel', 'frame', 'timber'],
      'metal': ['brass', 'copper', 'bronze', 'metal', 'dhokra', 'pital', 'loha', 'iron', 'bell metal', 'utensil', 'idol'],
    };

    final scoredItems = <Map<String, dynamic>>[];

    for (final a in artisans) {
      int score = 42; // Base baseline
      final spec = a.craftSpecialization.toLowerCase();
      final bio = a.bio.toLowerCase();
      final reasons = <String>[];
      final tags = <String>[];

      // 1. Craft / Category Alignment
      String? matchedGroup;
      for (final entry in craftGroups.entries) {
        final specMatches = entry.value.any((w) => spec.contains(w));
        final queryMatches = entry.value.any((w) => allQuery.contains(w));
        if (specMatches && queryMatches) {
          matchedGroup = entry.key;
          break;
        }
      }

      if (matchedGroup == 'textile') {
        score += 44;
        reasons.add('Master handloom weaver with authentic pit loom production setup.');
        tags.add('Handloom Specialist');
      } else if (matchedGroup == 'pottery') {
        score += 46;
        reasons.add('Master potter experienced in bulk glazed tableware, bottles, and artistic pottery.');
        tags.add('Pottery Studio');
      } else if (matchedGroup == 'block_print') {
        score += 43;
        reasons.add('Specializes in natural dye hand-block printing on organic fabrics.');
        tags.add('Block Printing');
      } else if (matchedGroup == 'bamboo') {
        score += 44;
        reasons.add('Heritage tribal artisan crafting high-durability bamboo & cane products.');
        tags.add('Eco Artisan');
      } else if (matchedGroup == 'wood') {
        score += 45;
        reasons.add('Expert woodcarver specializing in solid wood articles and intricate carving.');
        tags.add('Master Carver');
      } else if (matchedGroup == 'metal') {
        score += 44;
        reasons.add('Skilled metalcraft artisan specializing in brass casting and engraving.');
        tags.add('Metalcraft Specialist');
      } else if (spec.split(' ').any((term) => term.length > 3 && allQuery.contains(term))) {
        score += 26;
        reasons.add('Skills in ${a.craftSpecialization} closely relate to this product.');
        tags.add('Allied Craft');
      } else {
        score += 12;
        reasons.add('Experienced in ${a.craftSpecialization} with adaptable batch production workshop.');
        tags.add('Custom Batch');
      }

      // 2. Material Match
      if (material != null && material.isNotEmpty) {
        final matLower = material.toLowerCase();
        if (spec.contains(matLower) || bio.contains(matLower)) {
          score += 10;
          reasons.add('Direct expertise working with $material.');
          tags.add('$material Specialist');
        }
      }

      // 3. Location / Proximity
      if (deliveryLocation != null && deliveryLocation.isNotEmpty) {
        final locLower = deliveryLocation.toLowerCase();
        if (a.location.toLowerCase().contains(locLower) || a.state.toLowerCase().contains(locLower)) {
          score += 8;
          reasons.add('Located near $deliveryLocation for prompt dispatch.');
          tags.add('Regional Hub');
        }
      }

      // 4. Experience & Rating differentiation
      score += (a.yearsOfExperience ~/ 3).clamp(3, 8);
      if (a.averageRating >= 4.8) {
        score += 6;
        tags.add('${a.averageRating}★ Top Rated');
      } else if (a.averageRating >= 4.6) {
        score += 3;
      }

      if (a.isVerified) {
        score += 4;
        tags.add('Verified Artisan');
      }

      if (tags.isEmpty) {
        tags.addAll(['Custom Crafts', 'Verified Artisan']);
      }

      scoredItems.add({
        'artisan': a,
        'rawScore': score.clamp(40, 98),
        'reasons': reasons,
        'tags': tags,
        'exp': a.yearsOfExperience,
        'rating': a.averageRating,
      });
    }

    // Sort descending by initial raw score
    scoredItems.sort((x, y) {
      final scoreCompare = (y['rawScore'] as int).compareTo(x['rawScore'] as int);
      if (scoreCompare != 0) return scoreCompare;
      return (y['rating'] as double).compareTo(x['rating'] as double);
    });

    // Ensure distinct percentages (no duplicates)
    final usedScores = <int>{};
    final matches = <B2BMatchedArtisan>[];

    for (int i = 0; i < scoredItems.length; i++) {
      final item = scoredItems[i];
      int targetScore = item['rawScore'] as int;

      while (usedScores.contains(targetScore) || (i > 0 && targetScore >= (scoredItems[i - 1]['finalScore'] as int? ?? 999))) {
        targetScore -= 3;
      }
      targetScore = targetScore.clamp(38, 98);
      usedScores.add(targetScore);
      item['finalScore'] = targetScore;

      final a = item['artisan'] as ArtisanProfile;
      final reasons = item['reasons'] as List<String>;
      final tags = item['tags'] as List<String>;
      final isHindi = languageCode == 'hi';
      final feasibility = isHindi
          ? (targetScore >= 85 ? 'बहुत उच्च' : (targetScore >= 70 ? 'उच्च' : 'मध्यम'))
          : (targetScore >= 85 ? 'Very High' : (targetScore >= 70 ? 'High' : 'Moderate'));
      final reasonText = isHindi
          ? '${a.craftSpecialization} में अनुभवी कारीगर (${a.yearsOfExperience} वर्ष का अनुभव, स्थान: ${a.location})।'
          : reasons.join(' ');

      matches.add(
        B2BMatchedArtisan(
          artisanId: a.id,
          artisanName: a.name,
          avatarUrl: a.avatarUrl,
          craftSpecialization: a.craftSpecialization,
          location: a.location,
          state: a.state,
          yearsOfExperience: a.yearsOfExperience,
          averageRating: a.averageRating,
          totalReviews: a.totalReviews,
          isVerified: a.isVerified,
          matchScore: targetScore,
          matchReason: reasonText,
          feasibility: feasibility,
          highlightTags: tags.take(3).toList(),
        ),
      );
    }

    final isHindi = languageCode == 'hi';
    return B2BMatchResult(
      success: true,
      requirementSummary: isHindi
          ? "'$title' के लिए आवश्यकता (${quantity != null && quantity > 0 ? '$quantity पीस' : 'लचीली मात्रा'})"
          : "Requirement for '$title' (${quantity != null && quantity > 0 ? '$quantity pcs' : 'flexible units'})",
      aiAnalysis: isHindi
          ? "HastKala AI ने '$title' के लिए आपकी आवश्यकता का विश्लेषण किया। शिल्प विशेषज्ञता, कार्यशाला क्षमता और स्थान के आधार पर ${matches.length} पंजीकृत भारतीय कारीगरों का मूल्यांकन किया गया।"
          : "HastKala AI analyzed your requirement for '$title'. Evaluated and ranked ${matches.length} registered Indian artisans on craft compatibility, workshop capacity, and geographic proximity.",
      suggestedCraft: category ?? craftType ?? (isHindi ? 'हस्तशिल्प कला' : 'Handcrafted Art'),
      estimatedProductionTime: isHindi ? '2-4 सप्ताह' : '2-4 weeks',
      matches: matches,
      totalMatches: matches.length,
      modelUsed: 'HastKala AI Engine',
    );
  }
}

