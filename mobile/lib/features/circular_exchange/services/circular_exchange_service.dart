import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/services/api_config.dart';
import '../../../core/services/auth_service.dart';
import '../models/bulk_buyer_models.dart';
import '../models/circular_material.dart';
import '../models/exchange_models.dart';
import '../models/material_pool.dart';

class CircularExchangeException implements Exception {
  final String message;
  final int? statusCode;

  const CircularExchangeException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class MyMaterialsPage {
  final List<CircularMaterial> materials;
  final int total;
  final bool hasMore;

  const MyMaterialsPage({
    required this.materials,
    required this.total,
    required this.hasMore,
  });
}

class CircularExchangeService {
  static final CircularExchangeService _sharedInstance =
      CircularExchangeService._internal(http.Client(), null);

  factory CircularExchangeService({
    http.Client? client,
    String? Function()? tokenProvider,
  }) {
    if (client == null && tokenProvider == null) {
      return _sharedInstance;
    }
    return CircularExchangeService._internal(
      client ?? http.Client(),
      tokenProvider,
    );
  }

  CircularExchangeService._internal(this._client, this.tokenProvider);

  final http.Client _client;
  final String? Function()? tokenProvider;

  List<CircularMaterial>? _cachedMyMaterials;
  DateTime? _myMaterialsCachedAt;
  String? _lastWorkingHost;

  List<CircularMaterial>? get cachedMyMaterials => _cachedMyMaterials;

  void invalidateCache() {
    _cachedMyMaterials = null;
    _myMaterialsCachedAt = null;
  }

  /// Fire-and-forget pre-warm of backend host + inventory cache.
  void warmUpInventory() {
    getMyMaterialsPage(limit: 20, offset: 0, forceRefresh: false).catchError(
      (_) => const MyMaterialsPage(materials: [], total: 0, hasMore: false),
    );
  }

  List<String> _orderedHosts() {
    final hosts = <String>[
      ?_lastWorkingHost,
      ...ApiConfig.candidateUrls,
    ];
    final seen = <String>{};
    return [for (final h in hosts) if (h.isNotEmpty && seen.add(h)) h];
  }

  /// Fast parallel race to pick the first reachable backend host that supports
  /// Circular Exchange instead of waiting for slow/unreachable hosts to time out.
  Future<String?> _resolveHealthyHost() async {
    if (_lastWorkingHost != null) return _lastWorkingHost!;
    final candidates = ApiConfig.candidateUrls;
    if (candidates.isEmpty) return null;
    if (candidates.length == 1) {
      _lastWorkingHost = candidates.first;
      return _lastWorkingHost;
    }

    final completer = Completer<String?>();
    var remaining = candidates.length;

    for (final h in candidates) {
      _client
          .get(Uri.parse('$h/api/circular-exchange/materials/my'))
          .timeout(const Duration(seconds: 3))
          .then((resp) {
        if ((resp.statusCode == 200 || resp.statusCode == 401) &&
            !completer.isCompleted) {
          _lastWorkingHost = h;
          completer.complete(h);
        }
      }).catchError((_) {
        // Ignore individual probe failures
      }).whenComplete(() {
        remaining -= 1;
        if (remaining == 0 && !completer.isCompleted) {
          completer.complete(null);
        }
      });
    }

    return completer.future;
  }

  String? _getAccessToken() {
    if (tokenProvider != null) {
      return tokenProvider!();
    }
    final auth = AuthService();
    final jwt = auth.currentSession?.accessToken;
    if (jwt != null && jwt.isNotEmpty) return jwt;
    if (auth.isLocalDefaultBuyer) return 'demo-buyer-local';
    return null;
  }

  Map<String, String> _buildHeaders() {
    final token = _getAccessToken();
    if (token == null || token.isEmpty) {
      throw const CircularExchangeException(
        'Please sign in to report or view your materials.',
        statusCode: 401,
      );
    }
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<CircularMaterial> reportMaterial({
    required String materialCategory,
    required double quantity,
    required String unit,
    required String condition,
    required String location,
    String? description,
    File? imageFile,
    List<File>? imageFiles,
    double? latitude,
    double? longitude,
    String? pincode,
    String? locality,
    String? subLocality,
    String? city,
    String? state,
    String? colourType,
    List<String>? colours,
    String? dominantColour,
    String? backgroundColour,
  }) async {
    final headers = _buildHeaders();

    final filesToEncode = <File>[
      ...?imageFiles,
      ?imageFile,
    ];
    final encodedImages = <String>[];
    for (final f in filesToEncode.take(5)) {
      if (await f.exists()) {
        final bytes = await f.readAsBytes();
        encodedImages.add(base64Encode(bytes));
      }
    }

    final payload = <String, dynamic>{
      'material_category': materialCategory,
      'quantity': quantity,
      'unit': unit,
      'condition': condition,
      'location': location.trim(),
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      if (encodedImages.isNotEmpty) 'image_base64': encodedImages.first,
      if (encodedImages.length > 1) 'images_base64': encodedImages,
      'latitude': ?latitude,
      'longitude': ?longitude,
      if (pincode != null && pincode.trim().isNotEmpty) 'pincode': pincode.trim(),
      if (locality != null && locality.trim().isNotEmpty) 'locality': locality.trim(),
      if (subLocality != null && subLocality.trim().isNotEmpty) 'sub_locality': subLocality.trim(),
      if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
      if (state != null && state.trim().isNotEmpty) 'state': state.trim(),
      if (colourType != null && colourType.trim().isNotEmpty)
        'colour_type': colourType.trim(),
      if (colours != null && colours.isNotEmpty) 'colours': colours,
      if (dominantColour != null && dominantColour.trim().isNotEmpty)
        'dominant_colour': dominantColour.trim(),
      if (backgroundColour != null && backgroundColour.trim().isNotEmpty)
        'background_colour': backgroundColour.trim(),
    };

    final resolved = await _resolveHealthyHost();
    final hostsToTry = <String>[
      ?resolved,
      if (resolved == null) ..._orderedHosts(),
    ];

    CircularExchangeException? lastError;
    for (final host in hostsToTry) {
      try {
        final uri = Uri.parse('$host/api/circular-exchange/materials');
        final resp = await _client
            .post(uri, headers: headers, body: jsonEncode(payload))
            .timeout(const Duration(seconds: 35));

        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        if (resp.statusCode == 201 || resp.statusCode == 200) {
          _lastWorkingHost = host;
          final matJson = decoded['material'] as Map<String, dynamic>;
          final created = CircularMaterial.fromJson(matJson);
          if (_cachedMyMaterials != null) {
            _cachedMyMaterials = [created, ..._cachedMyMaterials!];
            _myMaterialsCachedAt = DateTime.now();
          } else {
            _cachedMyMaterials = [created];
            _myMaterialsCachedAt = DateTime.now();
          }
          return created;
        }

        final detail = decoded['detail']?.toString() ?? 'Failed to report material.';
        if (resp.statusCode == 404) {
          _lastWorkingHost = null;
          lastError = CircularExchangeException(
            'Circular Exchange endpoint not found on $host.',
            statusCode: 404,
          );
          continue;
        }
        throw CircularExchangeException(detail, statusCode: resp.statusCode);
      } on CircularExchangeException {
        rethrow;
      } catch (_) {
        _lastWorkingHost = null;
        lastError = const CircularExchangeException(
          'Connection timed out or server unreachable. Please check your connection and retry.',
        );
      }
    }

    throw lastError ??
        const CircularExchangeException(
          'Could not reach local backend. Ensure backend is running and phone is on the same Wi-Fi or USB.',
        );
  }

  Future<MyMaterialsPage> getMyMaterialsPage({
    int limit = 20,
    int offset = 0,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        offset == 0 &&
        _cachedMyMaterials != null &&
        _myMaterialsCachedAt != null &&
        DateTime.now().difference(_myMaterialsCachedAt!).inSeconds < 30) {
      return MyMaterialsPage(
        materials: _cachedMyMaterials!,
        total: _cachedMyMaterials!.length,
        hasMore: false,
      );
    }

    final data = await _requestJson(
      'GET',
      '/api/circular-exchange/materials/my',
      queryParameters: {
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final list = (data['materials'] as List<dynamic>? ?? [])
        .map((item) => CircularMaterial.fromJson(item as Map<String, dynamic>))
        .toList();
    final total = (data['total'] as num?)?.toInt() ?? list.length;
    final hasMore = data['has_more'] == true;

    if (offset == 0 && !hasMore) {
      _cachedMyMaterials = list;
      _myMaterialsCachedAt = DateTime.now();
    }
    return MyMaterialsPage(materials: list, total: total, hasMore: hasMore);
  }

  Future<List<CircularMaterial>> getMyMaterials({bool forceRefresh = false}) async {
    final page = await getMyMaterialsPage(limit: 50, offset: 0, forceRefresh: forceRefresh);
    return page.materials;
  }

  Future<CircularMaterial> getMaterialDetail(String materialId) async {
    final headers = _buildHeaders();

    final resolved = await _resolveHealthyHost();
    final hostsToTry = <String>[
      ?resolved,
      if (resolved == null) ..._orderedHosts(),
    ];
    CircularExchangeException? lastError;
    for (final host in hostsToTry) {
      try {
        final uri = Uri.parse('$host/api/circular-exchange/materials/$materialId');
        final resp = await _client
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 12));

        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        if (resp.statusCode == 200) {
          return CircularMaterial.fromJson(decoded);
        }

        final detail =
            decoded['detail']?.toString() ?? 'Failed to load material details.';
        if (resp.statusCode >= 400 && resp.statusCode < 500 && resp.statusCode != 404) {
          throw CircularExchangeException(detail, statusCode: resp.statusCode);
        }
        lastError = CircularExchangeException(detail, statusCode: resp.statusCode);
      } on CircularExchangeException {
        rethrow;
      } catch (_) {
        lastError = const CircularExchangeException(
          'Unable to reach server. Please check your connection.',
        );
      }
    }

    throw lastError ??
        const CircularExchangeException('Failed to load material details.');
  }

  Future<CircularMaterial> updateMaterial(
    String materialId, {
    String? description,
    double? availableQuantity,
    String? status,
    String? colourType,
    List<String>? colours,
    String? dominantColour,
    String? backgroundColour,
  }) async {
    final headers = _buildHeaders();
    final payload = <String, dynamic>{
      'description': ?description,
      'available_quantity': ?availableQuantity,
      'status': ?status,
      'colour_type': ?colourType,
      'colours': ?colours,
      'dominant_colour': ?dominantColour,
      'background_colour': ?backgroundColour,
    };

    final resolved = await _resolveHealthyHost();
    final hostsToTry = <String>[
      ?resolved,
      if (resolved == null) ..._orderedHosts(),
    ];
    CircularExchangeException? lastError;
    for (final host in hostsToTry) {
      try {
        final uri = Uri.parse('$host/api/circular-exchange/materials/$materialId');
        final resp = await _client
            .patch(uri, headers: headers, body: jsonEncode(payload))
            .timeout(const Duration(seconds: 12));

        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        if (resp.statusCode == 200) {
          invalidateCache();
          final matJson = decoded['material'] as Map<String, dynamic>;
          return CircularMaterial.fromJson(matJson);
        }

        final detail =
            decoded['detail']?.toString() ?? 'Failed to update material.';
        if (resp.statusCode >= 400 && resp.statusCode < 500 && resp.statusCode != 404) {
          throw CircularExchangeException(detail, statusCode: resp.statusCode);
        }
        lastError = CircularExchangeException(detail, statusCode: resp.statusCode);
      } on CircularExchangeException {
        rethrow;
      } catch (_) {
        lastError = const CircularExchangeException(
          'Unable to reach server. Please check your connection.',
        );
      }
    }

    throw lastError ??
        const CircularExchangeException('Failed to update material.');
  }

  Future<void> deleteMaterial(String materialId) async {
    final headers = _buildHeaders();

    final resolved = await _resolveHealthyHost();
    final hostsToTry = <String>[
      ?resolved,
      if (resolved == null) ..._orderedHosts(),
    ];
    CircularExchangeException? lastError;
    for (final host in hostsToTry) {
      try {
        final uri = Uri.parse('$host/api/circular-exchange/materials/$materialId');
        final resp = await _client
            .delete(uri, headers: headers)
            .timeout(const Duration(seconds: 12));

        if (resp.statusCode == 200 || resp.statusCode == 204) {
          invalidateCache();
          return;
        }

        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        final detail =
            decoded['detail']?.toString() ?? 'Failed to delete material.';
        if (resp.statusCode >= 400 && resp.statusCode < 500 && resp.statusCode != 404) {
          throw CircularExchangeException(detail, statusCode: resp.statusCode);
        }
        lastError = CircularExchangeException(detail, statusCode: resp.statusCode);
      } on CircularExchangeException {
        rethrow;
      } catch (_) {
        lastError = const CircularExchangeException(
          'Unable to reach server. Please check your connection.',
        );
      }
    }

    throw lastError ??
        const CircularExchangeException('Failed to delete material.');
  }

  Future<List<MaterialPool>> getMaterialPools({
    String? materialCategory,
    String? location,
    String? unit,
    String? colourType,
    String? colour,
  }) async {
    final headers = _buildHeaders();
    final queryParams = <String, String>{
      if (materialCategory != null && materialCategory.trim().isNotEmpty)
        'material_category': materialCategory.trim(),
      if (location != null && location.trim().isNotEmpty)
        'location': location.trim(),
      if (unit != null && unit.trim().isNotEmpty) 'unit': unit.trim(),
      if (colourType != null && colourType.trim().isNotEmpty)
        'colour_type': colourType.trim(),
      if (colour != null && colour.trim().isNotEmpty) 'colour': colour.trim(),
    };

    final resolved = await _resolveHealthyHost();
    final hostsToTry = <String>[
      ?resolved,
      if (resolved == null) ..._orderedHosts(),
    ];
    CircularExchangeException? lastError;
    for (final host in hostsToTry) {
      try {
        final uri = Uri.parse('$host/api/circular-exchange/pools').replace(
          queryParameters: queryParams.isEmpty ? null : queryParams,
        );
        final resp = await _client
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 12));

        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        if (resp.statusCode == 200) {
          final list = (decoded['pools'] as List<dynamic>? ?? []);
          return list
              .map((item) => MaterialPool.fromJson(item as Map<String, dynamic>))
              .toList();
        }

        final detail =
            decoded['detail']?.toString() ?? 'Failed to load material pools.';
        if (resp.statusCode >= 400 && resp.statusCode < 500 && resp.statusCode != 404) {
          throw CircularExchangeException(detail, statusCode: resp.statusCode);
        }
        lastError = CircularExchangeException(detail, statusCode: resp.statusCode);
      } on CircularExchangeException {
        rethrow;
      } catch (_) {
        lastError = const CircularExchangeException(
          'Unable to reach server. Please check your connection.',
        );
      }
    }

    throw lastError ??
        const CircularExchangeException('Failed to load material pools.');
  }

  Future<MaterialPoolDetail> getMaterialPoolDetail(String poolId) async {
    final headers = _buildHeaders();

    final resolved = await _resolveHealthyHost();
    final hostsToTry = <String>[
      ?resolved,
      if (resolved == null) ..._orderedHosts(),
    ];
    CircularExchangeException? lastError;
    for (final host in hostsToTry) {
      try {
        final uri = Uri.parse('$host/api/circular-exchange/pools/$poolId');
        final resp = await _client
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 12));

        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        if (resp.statusCode == 200) {
          return MaterialPoolDetail.fromJson(decoded);
        }

        final detail =
            decoded['detail']?.toString() ?? 'Failed to load pool details.';
        if (resp.statusCode >= 400 && resp.statusCode < 500 && resp.statusCode != 404) {
          throw CircularExchangeException(detail, statusCode: resp.statusCode);
        }
        lastError = CircularExchangeException(detail, statusCode: resp.statusCode);
      } on CircularExchangeException {
        rethrow;
      } catch (_) {
        lastError = const CircularExchangeException(
          'Unable to reach server. Please check your connection.',
        );
      }
    }

    throw lastError ??
        const CircularExchangeException('Failed to load pool details.');
  }

  // ─── Shared HTTP Helper for Features 04–06 ────────────────────────────────

  Future<Map<String, dynamic>> _requestJson(
    String method,
    String path, {
    Map<String, String>? queryParameters,
    Map<String, dynamic>? body,
  }) async {
    final headers = _buildHeaders();
    final resolved = await _resolveHealthyHost();
    final hostsToTry = <String>[
      ?resolved,
      if (resolved == null) ..._orderedHosts(),
    ];
    CircularExchangeException? lastError;

    for (final host in hostsToTry) {
      try {
        final uri = Uri.parse('$host$path').replace(
          queryParameters:
              (queryParameters == null || queryParameters.isEmpty)
                  ? null
                  : queryParameters,
        );
        late http.Response resp;
        final encoded = body != null ? jsonEncode(body) : null;
        if (method == 'GET') {
          resp = await _client
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 10));
        } else if (method == 'POST') {
          resp = await _client
              .post(uri, headers: headers, body: encoded)
              .timeout(const Duration(seconds: 12));
        } else if (method == 'PATCH') {
          resp = await _client
              .patch(uri, headers: headers, body: encoded)
              .timeout(const Duration(seconds: 12));
        } else {
          resp = await _client
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 12));
        }

        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          _lastWorkingHost = host;
          return decoded;
        }
        final detail = decoded['detail']?.toString() ?? 'Request failed.';
        if (resp.statusCode >= 400 && resp.statusCode < 500 && resp.statusCode != 404) {
          throw CircularExchangeException(detail, statusCode: resp.statusCode);
        }
        lastError = CircularExchangeException(detail, statusCode: resp.statusCode);
      } on CircularExchangeException {
        rethrow;
      } catch (_) {
        lastError = const CircularExchangeException(
          'Unable to reach server. Please check your connection.',
        );
      }
    }

    throw lastError ??
        const CircularExchangeException('Unable to complete request.');
  }

  // ─── Feature 04: Nearby Materials & Requests ──────────────────────────────

  Future<NearbyMaterialsResult> getNearbyMaterialsWithGroups({
    double? lat,
    double? lng,
    double radiusKm = 10.0,
    String? materialCategory,
    String? location,
    String? condition,
    String? unit,
    String? colourType,
    String? colour,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    final qp = <String, String>{
      if (lat != null) 'lat': lat.toString(),
      if (lng != null) 'lng': lng.toString(),
      'radius_km': radiusKm.toString(),
      if (materialCategory != null && materialCategory.trim().isNotEmpty)
        'material_category': materialCategory.trim(),
      if (location != null && location.trim().isNotEmpty)
        'location': location.trim(),
      if (condition != null && condition.trim().isNotEmpty)
        'condition': condition.trim(),
      if (unit != null && unit.trim().isNotEmpty) 'unit': unit.trim(),
      if (colourType != null && colourType.trim().isNotEmpty)
        'colour_type': colourType.trim(),
      if (colour != null && colour.trim().isNotEmpty) 'colour': colour.trim(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      'limit': '$limit',
      'offset': '$offset',
    };
    final data = await _requestJson(
      'GET',
      '/api/circular-exchange/nearby',
      queryParameters: qp,
    );
    final materials = (data['materials'] as List<dynamic>? ?? [])
        .map((e) => NearbyMaterial.fromJson(e as Map<String, dynamic>))
        .toList();
    final groups = (data['groups'] as List<dynamic>? ?? [])
        .map((e) => NearbyLocalityGroup.fromJson(e as Map<String, dynamic>))
        .toList();
    final total = (data['total'] as num?)?.toInt() ?? materials.length;
    final hasMore = data['has_more'] == true;
    return NearbyMaterialsResult(
      materials: materials,
      groups: groups,
      total: total,
      hasMore: hasMore,
    );
  }

  Future<List<NearbyMaterial>> getNearbyMaterials({
    String? materialCategory,
    String? location,
    String? condition,
    String? unit,
    String? search,
  }) async {
    final res = await getNearbyMaterialsWithGroups(
      materialCategory: materialCategory,
      location: location,
      condition: condition,
      unit: unit,
      search: search,
    );
    return res.materials;
  }

  Future<ExchangeRequest> sendExchangeRequest({
    required String materialId,
    required double requestedQuantity,
    String? message,
  }) async {
    final data = await _requestJson(
      'POST',
      '/api/circular-exchange/requests',
      body: {
        'material_id': materialId,
        'requested_quantity': requestedQuantity,
        if (message != null && message.trim().isNotEmpty)
          'message': message.trim(),
      },
    );
    return ExchangeRequest.fromJson(data['request'] as Map<String, dynamic>);
  }

  Future<List<ExchangeRequest>> getIncomingRequests() async {
    final data = await _requestJson('GET', '/api/circular-exchange/requests/incoming');
    return (data['requests'] as List<dynamic>? ?? [])
        .map((e) => ExchangeRequest.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ExchangeRequest>> getMyRequests() async {
    final data = await _requestJson('GET', '/api/circular-exchange/requests/my');
    return (data['requests'] as List<dynamic>? ?? [])
        .map((e) => ExchangeRequest.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ExchangeRequest> acceptRequest(String requestId) async {
    final data = await _requestJson(
      'PATCH',
      '/api/circular-exchange/requests/$requestId/accept',
    );
    return ExchangeRequest.fromJson(data['request'] as Map<String, dynamic>);
  }

  Future<ExchangeRequest> rejectRequest(String requestId) async {
    final data = await _requestJson(
      'PATCH',
      '/api/circular-exchange/requests/$requestId/reject',
    );
    return ExchangeRequest.fromJson(data['request'] as Map<String, dynamic>);
  }

  Future<ExchangeRequest> cancelRequest(String requestId) async {
    final data = await _requestJson(
      'PATCH',
      '/api/circular-exchange/requests/$requestId/cancel',
    );
    return ExchangeRequest.fromJson(data['request'] as Map<String, dynamic>);
  }

  // ─── Feature 05: Exchange Tracking ────────────────────────────────────────

  Future<List<MaterialExchange>> getMyExchanges() async {
    final data = await _requestJson('GET', '/api/circular-exchange/exchanges/my');
    return (data['exchanges'] as List<dynamic>? ?? [])
        .map((e) => MaterialExchange.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MaterialExchange> getExchangeDetail(String exchangeId) async {
    final data = await _requestJson(
      'GET',
      '/api/circular-exchange/exchanges/$exchangeId',
    );
    return MaterialExchange.fromJson(data);
  }

  Future<MaterialExchange> updateExchangeHandover(
    String exchangeId, {
    required String action,
    String? note,
  }) async {
    final data = await _requestJson(
      'PATCH',
      '/api/circular-exchange/exchanges/$exchangeId/handover',
      body: {
        'action': action,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    return MaterialExchange.fromJson(data['exchange'] as Map<String, dynamic>);
  }

  Future<MaterialExchange> confirmExchangeReceipt(
    String exchangeId, {
    String? note,
  }) async {
    final data = await _requestJson(
      'PATCH',
      '/api/circular-exchange/exchanges/$exchangeId/confirm-receipt',
      body: {
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    return MaterialExchange.fromJson(data['exchange'] as Map<String, dynamic>);
  }

  Future<MaterialExchange> cancelExchange(
    String exchangeId, {
    String? reason,
  }) async {
    final data = await _requestJson(
      'PATCH',
      '/api/circular-exchange/exchanges/$exchangeId/cancel',
      body: {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    return MaterialExchange.fromJson(data['exchange'] as Map<String, dynamic>);
  }

  Future<MaterialExchange> reportExchangeIssue(
    String exchangeId, {
    required String description,
  }) async {
    final data = await _requestJson(
      'POST',
      '/api/circular-exchange/exchanges/$exchangeId/report-issue',
      body: {'description': description.trim()},
    );
    return MaterialExchange.fromJson(data['exchange'] as Map<String, dynamic>);
  }

  // ─── Feature 06: Circular Impact ──────────────────────────────────────────

  Future<ArtisanImpact> getMyImpact() async {
    final data = await _requestJson('GET', '/api/circular-exchange/impact/my');
    return ArtisanImpact.fromJson(data);
  }

  Future<List<MonthlyImpactItem>> getMonthlyImpact() async {
    final data = await _requestJson('GET', '/api/circular-exchange/impact/monthly');
    return (data['monthly'] as List<dynamic>? ?? [])
        .map((e) => MonthlyImpactItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<String> translateDescriptionToEnglish(String text) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return '';
    try {
      final data = await _requestJson(
        'POST',
        '/api/circular-exchange/translate-description',
        body: {'text': cleaned},
      );
      final translated = data['translated_text']?.toString().trim() ?? '';
      return translated.isNotEmpty ? translated : cleaned;
    } catch (_) {
      return cleaned;
    }
  }

  // ─── Feature 09 & 10: Bulk Buyer Marketplace & Multi-Seller Bulk Cart ─────

  Future<BuyerGroupsResult> getBuyerAreaGroups({
    double? lat,
    double? lng,
    double? radiusKm,
    String? materialCategory,
    String? colourType,
    String? colour,
    String? condition,
    String? unit,
    double? minQuantity,
    double? maxQuantity,
    String? pincode,
    String? locality,
    String? search,
  }) async {
    final qp = <String, String>{
      if (lat != null) 'lat': lat.toString(),
      if (lng != null) 'lng': lng.toString(),
      if (radiusKm != null) 'radius_km': radiusKm.toString(),
      if (materialCategory != null && materialCategory.trim().isNotEmpty)
        'material_category': materialCategory.trim(),
      if (colourType != null && colourType.trim().isNotEmpty)
        'colour_type': colourType.trim(),
      if (colour != null && colour.trim().isNotEmpty) 'colour': colour.trim(),
      if (condition != null && condition.trim().isNotEmpty)
        'condition': condition.trim(),
      if (unit != null && unit.trim().isNotEmpty) 'unit': unit.trim(),
      if (minQuantity != null) 'min_quantity': minQuantity.toString(),
      if (maxQuantity != null) 'max_quantity': maxQuantity.toString(),
      if (pincode != null && pincode.trim().isNotEmpty)
        'pincode': pincode.trim(),
      if (locality != null && locality.trim().isNotEmpty)
        'locality': locality.trim(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };
    final data = await _requestJson(
      'GET',
      '/api/circular-exchange/buyer/groups',
      queryParameters: qp.isEmpty ? null : qp,
    );
    final dashboard = BuyerDashboardSummary.fromJson(
      (data['dashboard'] as Map<String, dynamic>?) ?? const {},
    );
    final groups = (data['groups'] as List<dynamic>? ?? [])
        .map((e) => BuyerAreaGroupSummary.fromJson(e as Map<String, dynamic>))
        .toList();
    return BuyerGroupsResult(dashboard: dashboard, groups: groups);
  }

  Future<BuyerAreaGroupDetail> getBuyerAreaGroupDetail(
    String groupId, {
    String? materialCategory,
    String? colourType,
    String? colour,
    String? condition,
    String? unit,
  }) async {
    final qp = <String, String>{
      if (materialCategory != null && materialCategory.trim().isNotEmpty)
        'material_category': materialCategory.trim(),
      if (colourType != null && colourType.trim().isNotEmpty)
        'colour_type': colourType.trim(),
      if (colour != null && colour.trim().isNotEmpty) 'colour': colour.trim(),
      if (condition != null && condition.trim().isNotEmpty)
        'condition': condition.trim(),
      if (unit != null && unit.trim().isNotEmpty) 'unit': unit.trim(),
    };
    final data = await _requestJson(
      'GET',
      '/api/circular-exchange/buyer/groups/$groupId',
      queryParameters: qp.isEmpty ? null : qp,
    );
    return BuyerAreaGroupDetail(
      group: BuyerAreaGroupSummary.fromJson(
        data['group'] as Map<String, dynamic>,
      ),
      materials: (data['materials'] as List<dynamic>? ?? [])
          .map((e) => NearbyMaterial.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<List<SavedAreaGroup>> getSavedAreaGroups() async {
    final data = await _requestJson(
      'GET',
      '/api/circular-exchange/buyer/saved-groups',
    );
    return (data['saved_groups'] as List<dynamic>? ?? [])
        .map((e) => SavedAreaGroup.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveAreaGroup({
    required String groupKey,
    required String locality,
    String? pincode,
    String? materialCategory,
  }) async {
    await _requestJson(
      'POST',
      '/api/circular-exchange/buyer/saved-groups',
      body: {
        'group_key': groupKey,
        'locality': locality,
        'pincode': ?pincode,
        'material_category': ?materialCategory,
      },
    );
  }

  Future<void> removeSavedAreaGroup(String groupKey) async {
    await _requestJson(
      'DELETE',
      '/api/circular-exchange/buyer/saved-groups/${Uri.encodeComponent(groupKey)}',
    );
  }

  Future<BulkCartData> getBulkCart() async {
    final data = await _requestJson('GET', '/api/circular-exchange/buyer/cart');
    return BulkCartData.fromJson(data);
  }

  Future<BulkCartData> addToBulkCart({
    required String materialId,
    required double requestedQuantity,
  }) async {
    final data = await _requestJson(
      'POST',
      '/api/circular-exchange/buyer/cart/items',
      body: {
        'material_id': materialId,
        'requested_quantity': requestedQuantity,
      },
    );
    return BulkCartData.fromJson(data);
  }

  Future<BulkCartData> updateBulkCartItem({
    required String itemId,
    required double requestedQuantity,
  }) async {
    final data = await _requestJson(
      'PATCH',
      '/api/circular-exchange/buyer/cart/items/$itemId',
      body: {'requested_quantity': requestedQuantity},
    );
    return BulkCartData.fromJson(data);
  }

  Future<BulkCartData> deleteBulkCartItem(String itemId) async {
    final data = await _requestJson(
      'DELETE',
      '/api/circular-exchange/buyer/cart/items/$itemId',
    );
    return BulkCartData.fromJson(data);
  }

  Future<List<BulkSourcingRequest>> submitBulkCart({
    String? areaKey,
    String? materialCategory,
    double? requiredQuantity,
    String? note,
  }) async {
    final data = await _requestJson(
      'POST',
      '/api/circular-exchange/buyer/cart/submit',
      body: {
        'area_key': ?areaKey,
        'material_category': ?materialCategory,
        'required_quantity': ?requiredQuantity,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    return (data['requests'] as List<dynamic>? ?? [])
        .map((e) => BulkSourcingRequest.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<BulkSourcingRequest>> getMyBulkRequests() async {
    final data = await _requestJson(
      'GET',
      '/api/circular-exchange/buyer/sourcing-requests/my',
    );
    return (data['requests'] as List<dynamic>? ?? [])
        .map((e) => BulkSourcingRequest.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<BulkSourcingRequest> getBulkRequestDetail(String requestId) async {
    final data = await _requestJson(
      'GET',
      '/api/circular-exchange/buyer/bulk-requests/$requestId',
    );
    return BulkSourcingRequest.fromJson(data);
  }

  Future<List<BuyerNegotiation>> getNegotiations() async {
    final data = await _requestJson(
      'GET',
      '/api/circular-exchange/buyer/negotiations',
    );
    return (data['negotiations'] as List<dynamic>? ?? [])
        .map((e) => BuyerNegotiation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<BuyerNegotiation> createNegotiation({
    required String materialId,
    required double requestedQuantity,
    double? proposedPrice,
    String? message,
  }) async {
    final data = await _requestJson(
      'POST',
      '/api/circular-exchange/buyer/negotiations',
      body: {
        'material_id': materialId,
        'requested_quantity': requestedQuantity,
        'proposed_price': ?proposedPrice,
        if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
      },
    );
    return BuyerNegotiation.fromJson(data);
  }

  Future<BuyerNegotiation> updateNegotiation({
    required String negotiationId,
    required String action,
    double? quantity,
    double? price,
    String? message,
  }) async {
    final data = await _requestJson(
      'PATCH',
      '/api/circular-exchange/buyer/negotiations/$negotiationId',
      body: {
        'action': action,
        'quantity': ?quantity,
        'price': ?price,
        if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
      },
    );
    return BuyerNegotiation.fromJson(data);
  }
}
