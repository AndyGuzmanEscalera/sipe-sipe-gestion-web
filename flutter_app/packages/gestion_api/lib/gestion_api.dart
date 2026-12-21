import 'dart:async';

import 'package:dio/dio.dart';

export 'api_error_message.dart';

import 'src/core/network/auth_interceptor.dart';
import 'src/core/network/auth_refresh_coordinator.dart';
import 'src/core/network/auth_refresh_interceptor.dart';
import 'src/core/network/auth_token_store.dart';
import 'src/core/network/credentials_interceptor.dart';

export 'src/core/network/auth_refresh_coordinator.dart';
export 'src/core/network/auth_token_store.dart';

/// Cliente HTTP de Sipe Sipe Gestión.
///
/// Usa dos instancias de Dio:
///
/// * [main] lleva `AuthInterceptor` + `AuthRefreshInterceptor`. Se usa en
///   cualquier petición que necesite la cabecera Authorization y pueda
///   necesitar un refresco automático.
/// * [refresh] no lleva interceptores de sesión. Sólo se usa para login,
///   refresh y logout, de modo que un 401 ahí no pueda provocar otro
///   refresco y crear un bucle.
///
/// Ambas activan `withCredentials` para que el navegador envíe la cookie
/// HttpOnly del refresh token en peticiones cross-origin.
class GestionApi {
  GestionApi({
    String? baseUrl,
    this.onSessionEnded,
  }) : baseUrl = baseUrl ??
            const String.fromEnvironment('API_BASE_URL',
                defaultValue: 'http://localhost:8001') {
    _tokenStore = AuthTokenStore();
    _coordinator = AuthRefreshCoordinator(
      refreshTokens: _performRefresh,
      tokenStore: _tokenStore,
      onSessionEnded: onSessionEnded ?? () {},
    );

    _main = _baseDio();
    _main.interceptors.add(const CredentialsInterceptor());
    _main.interceptors.add(AuthInterceptor(tokenStore: _tokenStore));
    _main.interceptors.add(AuthRefreshInterceptor(
      mainDio: _main,
      coordinator: _coordinator,
    ));

    _refresh = _baseDio();
    _refresh.interceptors.add(const CredentialsInterceptor());
  }

  final String baseUrl;

  /// Se invoca cuando la sesión termina (refresh fallido) para que la
  /// aplicación vuelva al estado sin sesión.
  void Function()? onSessionEnded;

  late final AuthTokenStore _tokenStore;
  late final AuthRefreshCoordinator _coordinator;
  late final Dio _main;
  late final Dio _refresh;
  Timer? _refreshTimer;

  Dio _baseDio() => Dio(BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 20),
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        validateStatus: (status) => status != null && status < 600,
        extra: const {'withCredentials': true},
      ));

  AuthTokenStore get tokenStore => _tokenStore;

  /// Renueva el access token usando la cookie de sesión.
  Future<String?> _performRefresh() async {
    final response = await _refresh.post('/api/admin/auth/refresh');
    final data = response.data;
    if (response.statusCode != 200 || data is! Map) return null;
    final token = data['access_token'];
    final expiresIn = data['expires_in'];
    if (expiresIn is int) {
      _scheduleProactiveRefresh(expiresIn);
    }
    return token is String && token.isNotEmpty ? token : null;
  }

  /// Inicia sesión y guarda el access token en memoria.
  Future<Map<String, dynamic>> login(String username, String password) async {
    final response = await _refresh.post('/api/admin/auth/login',
        data: {'username': username, 'password': password});
    if (response.statusCode != 200 || response.data is! Map) {
      throw DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
      );
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    final token = data['access_token'];
    if (token is String && token.isNotEmpty) {
      _tokenStore.startSession(token);
    }
    final expiresIn = data['expires_in'];
    if (expiresIn is int) {
      _scheduleProactiveRefresh(expiresIn);
    }
    return data;
  }

  void _scheduleProactiveRefresh(int expiresInSeconds) {
    _refreshTimer?.cancel();
    final delaySeconds = expiresInSeconds > 120 ? expiresInSeconds - 90 : (expiresInSeconds ~/ 2);
    _refreshTimer = Timer(Duration(seconds: delaySeconds.clamp(15, 3600)), () async {
      await _coordinator.refresh();
    });
  }

  /// Cierra sesión en el servidor y descarta el token local.
  Future<void> logout() async {
    try {
      await _refresh.post('/api/admin/auth/logout');
    } finally {
      _tokenStore.clear();
    }
  }

  /// Restaura la sesión con la cookie de refresco.
  ///
  /// Devuelve true si se obtuvo un access token válido.
  Future<bool> restore() async {
    final response = await _refresh.post('/api/admin/auth/refresh');
    final data = response.data;
    if (response.statusCode == 200 && data is Map) {
      final token = data['access_token'];
      final expiresIn = data['expires_in'];
      if (token is String && token.isNotEmpty) {
        _tokenStore.setAccessToken(token);
        if (expiresIn is int) _scheduleProactiveRefresh(expiresIn);
        return true;
      }
    }
    return false;
  }

  Future<Map<String, dynamic>> me() async =>
      _map(await _main.get('/api/admin/auth/me'));

  Future<Map<String, dynamic>?> mayor() async {
    final response = await _main.get('/api/admin/mayor');
    return response.data == null ? null : _map(response);
  }

  Future<Map<String, dynamic>> saveMayor(
      {String? id,
      required String name,
      required String title,
      required String welcomeTitle,
      required String message,
      required String photoNote,
      List<int>? photoBytes,
      String? photoFilename}) async {
    final data = FormData.fromMap({
      'name': name,
      'title': title,
      'welcome_title': welcomeTitle,
      'message': message,
      'photo_note': photoNote
    });
    if (photoBytes != null && photoFilename != null) {
      data.files.add(MapEntry('photo',
          MultipartFile.fromBytes(photoBytes, filename: photoFilename)));
    }
    return _map(id == null
        ? await _main.post('/api/admin/mayor', data: data)
        : await _main.put('/api/admin/mayor/$id', data: data));
  }

  Future<Map<String, dynamic>> settings() async =>
      _map(await _main.get('/api/admin/site-settings'));
  Future<Map<String, dynamic>> saveSettings(Map<String, dynamic> data) async =>
      _map(await _main.put('/api/admin/site-settings', data: data));
  Future<Map<String, dynamic>> institutional() async =>
      _map(await _main.get('/api/admin/institutional'));
  Future<Map<String, dynamic>> saveInstitutional(
          String mission, String vision) async =>
      _map(await _main.put('/api/admin/institutional',
          data: {'mission': mission, 'vision': vision}));
  Future<List<dynamic>> values() async =>
      _list(await _main.get('/api/admin/institutional/values'));
  Future<Map<String, dynamic>> saveValue(
      {String? id,
      required String value,
      required int sortOrder,
      required bool active}) async {
    final data = {'value': value, 'sort_order': sortOrder, 'is_active': active};
    return _map(id == null
        ? await _main.post('/api/admin/institutional/values', data: data)
        : await _main.put('/api/admin/institutional/values/$id', data: data));
  }

  Future<List<dynamic>> authorities() async =>
      _list(await _main.get('/api/admin/authorities'));

  Future<Map<String, dynamic>> saveAuthority(
      {String? id,
      required String name,
      required String professionalTitle,
      required String position,
      required String description,
      required int displayOrder,
      required bool published,
      List<int>? photoBytes,
      String? photoFilename}) async {
    final data = FormData.fromMap({
      'name': name,
      'professional_title': professionalTitle,
      'position': position,
      'description': description,
      'display_order': displayOrder,
      'is_published': published,
    });
    if (photoBytes != null && photoFilename != null) {
      data.files.add(MapEntry('photo',
          MultipartFile.fromBytes(photoBytes, filename: photoFilename)));
    }
    return _map(id == null
        ? await _main.post('/api/admin/authorities', data: data)
        : await _main.put('/api/admin/authorities/$id', data: data));
  }

  Future<void> toggleAuthority(String id, String action) async =>
      _main.post('/api/admin/authorities/$id/$action');

  Future<List<dynamic>> organizationalUnits() async =>
      _list(await _main.get('/api/admin/organizational-units'));

  Future<Map<String, dynamic>> saveOrganizationalUnit(
      {String? id,
      required String name,
      String? description,
      required int displayOrder,
      required bool active}) async {
    final data = {
      'name': name,
      'description': description,
      'display_order': displayOrder,
      'is_active': active
    };
    return _map(id == null
        ? await _main.post('/api/admin/organizational-units', data: data)
        : await _main.put('/api/admin/organizational-units/$id', data: data));
  }

  Future<void> toggleOrganizationalUnit(String id, String action) async =>
      _main.post('/api/admin/organizational-units/$id/$action');

  Future<List<dynamic>> categories() async =>
      _list(await _main.get('/api/admin/gaceta/categories'));
  Future<Map<String, dynamic>> saveCategory(
      {String? id,
      required String name,
      String? description,
      required int sortOrder,
      required bool active}) async {
    final data = {
      'name': name,
      'description': description,
      'sort_order': sortOrder,
      'is_active': active
    };
    return _map(id == null
        ? await _main.post('/api/admin/gaceta/categories', data: data)
        : await _main.put('/api/admin/gaceta/categories/$id', data: data));
  }

  Future<Map<String, dynamic>> documents({String? query}) async =>
      _map(await _main.get('/api/admin/gaceta',
          queryParameters: {'page': 1, 'page_size': 100, 'q': query}));
  Future<List<dynamic>> users() async =>
      _list(await _main.get('/api/admin/users'));
  Future<List<dynamic>> roles() async =>
      _list(await _main.get('/api/admin/roles'));
  Future<Response<dynamic>> uploadDocument(FormData data, {String? id}) =>
      id == null
          ? _main.post('/api/admin/gaceta', data: data)
          : _main.put('/api/admin/gaceta/$id', data: data);
  Future<void> toggleDocument(String id, bool publish) async =>
      _main.post('/api/admin/gaceta/$id/${publish ? 'publish' : 'unpublish'}');
  Future<void> deleteDocument(String id) async =>
      _main.delete('/api/admin/gaceta/$id');

  Future<List<dynamic>> newsList() async => _list(await _main.get('/api/admin/news'));
  Future<Map<String, dynamic>> saveNews(Map<String, dynamic> data, {String? id}) async =>
      _map(id == null ? await _main.post('/api/admin/news', data: data) : await _main.put('/api/admin/news/$id', data: data));
  Future<void> newsAction(String id, String action) async =>
      _main.post('/api/admin/news/$id/$action');

  Future<List<dynamic>> listMedia() async {
    final response = await _main.get('/api/admin/media', queryParameters: {'page': 1, 'page_size': 100});
    final data = response.data;
    if (data is Map && data['items'] is List) return List<dynamic>.from(data['items'] as List);
    if (data is List) return List<dynamic>.from(data);
    return [];
  }

  Future<Map<String, dynamic>> uploadMedia(List<int> bytes, String filename) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'kind': 'image',
    });
    return _map(await _main.post(
      '/api/admin/media',
      data: form,
      options: Options(contentType: 'multipart/form-data'),
    ));
  }

  Future<List<dynamic>> eventsList() async => _list(await _main.get('/api/admin/events'));
  Future<Map<String, dynamic>> saveEvent(Map<String, dynamic> data, {String? id}) async =>
      _map(id == null ? await _main.post('/api/admin/events', data: data) : await _main.put('/api/admin/events/$id', data: data));
  Future<void> eventAction(String id, String action) async => _main.post('/api/admin/events/$id/$action');

  Future<List<dynamic>> noticesList() async => _list(await _main.get('/api/admin/notices'));
  Future<Map<String, dynamic>> saveNotice(Map<String, dynamic> data, {String? id}) async =>
      _map(id == null ? await _main.post('/api/admin/notices', data: data) : await _main.put('/api/admin/notices/$id', data: data));
  Future<void> noticeAction(String id, String action) async => _main.post('/api/admin/notices/$id/$action');

  Future<List<dynamic>> galleryList() async => _list(await _main.get('/api/admin/gallery'));
  Future<Map<String, dynamic>> saveGalleryItem(Map<String, dynamic> data, {String? id}) async =>
      _map(id == null ? await _main.post('/api/admin/gallery', data: data) : await _main.put('/api/admin/gallery/$id', data: data));
  Future<void> galleryAction(String id, String action) async => _main.post('/api/admin/gallery/$id/$action');

  Future<List<dynamic>> proceduresList() async => _list(await _main.get('/api/admin/procedures'));
  Future<Map<String, dynamic>> saveProcedure(Map<String, dynamic> data, {String? id}) async =>
      _map(id == null ? await _main.post('/api/admin/procedures', data: data) : await _main.put('/api/admin/procedures/$id', data: data));
  Future<void> procedureAction(String id, String action) async => _main.post('/api/admin/procedures/$id/$action');

  Future<List<dynamic>> tourismList() async => _list(await _main.get('/api/admin/tourism'));
  Future<Map<String, dynamic>> saveTourism(Map<String, dynamic> data, {String? id}) async =>
      _map(id == null ? await _main.post('/api/admin/tourism', data: data) : await _main.put('/api/admin/tourism/$id', data: data));
  Future<void> tourismAction(String id, String action) async => _main.post('/api/admin/tourism/$id/$action');

  Future<List<dynamic>> transparencyList() async => _list(await _main.get('/api/admin/transparency'));
  Future<Map<String, dynamic>> saveTransparency(Map<String, dynamic> data, {String? id}) async =>
      _map(id == null ? await _main.post('/api/admin/transparency', data: data) : await _main.put('/api/admin/transparency/$id', data: data));
  Future<void> transparencyAction(String id, String action) async => _main.post('/api/admin/transparency/$id/$action');

  Future<List<dynamic>> councilMembers() async => _list(await _main.get('/api/admin/council/members'));
  Future<Map<String, dynamic>> councilSettings() async => _map(await _main.get('/api/admin/council/settings'));
  Future<Map<String, dynamic>> saveCouncilSettings(Map<String, dynamic> data) async => _map(await _main.put('/api/admin/council/settings', data: data));
  Future<Map<String, dynamic>> saveCouncilMember(Map<String, dynamic> data, {String? id}) async =>
      _map(id == null ? await _main.post('/api/admin/council/members', data: data) : await _main.put('/api/admin/council/members/$id', data: data));
  Future<void> councilMemberAction(String id, String action) async => _main.post('/api/admin/council/members/$id/$action');

  Future<List<dynamic>> siteStatsList() async => _list(await _main.get('/api/admin/site-stats'));
  Future<Map<String, dynamic>> saveSiteStat(Map<String, dynamic> data, {String? id}) async =>
      _map(id == null ? await _main.post('/api/admin/site-stats', data: data) : await _main.put('/api/admin/site-stats/$id', data: data));
  Future<void> siteStatAction(String id, String action) async => _main.post('/api/admin/site-stats/$id/$action');

  Future<List<dynamic>> editorialLinks() async => _list(await _main.get('/api/admin/editorial-links'));
  Future<Map<String, dynamic>> saveEditorialLink(Map<String, dynamic> data, {String? id}) async =>
      _map(id == null ? await _main.post('/api/admin/editorial-links', data: data) : await _main.put('/api/admin/editorial-links/$id', data: data));
  Future<void> editorialLinkAction(String id, String action) async => _main.post('/api/admin/editorial-links/$id/$action');

  Future<List<dynamic>> contactMessages() async => _list(await _main.get('/api/admin/contact-messages'));

  Future<void> markContactRead(String id) async => _main.post('/api/admin/contact-messages/$id/read');

  Future<void> reorderGallery(List<String> ids) async =>
      _main.put('/api/admin/gallery/reorder', data: {'ids': ids});
  Future<void> reorderProcedures(List<String> ids) async =>
      _main.put('/api/admin/procedures/reorder', data: {'ids': ids});
  Future<void> reorderTourism(List<String> ids) async =>
      _main.put('/api/admin/tourism/reorder', data: {'ids': ids});
  Future<void> reorderTransparency(List<String> ids) async =>
      _main.put('/api/admin/transparency/reorder', data: {'ids': ids});
  Future<void> reorderSiteStats(List<String> ids) async =>
      _main.put('/api/admin/site-stats/reorder', data: {'ids': ids});
  Future<void> reorderCouncilMembers(List<String> ids) async =>
      _main.put('/api/admin/council/members/reorder', data: {'ids': ids});
  Future<void> reorderEditorialLinks(String section, List<String> ids) async =>
      _main.put('/api/admin/editorial-links/reorder', data: {'section': section, 'ids': ids});
  Future<void> reorderInstitutionalValues(List<String> ids) async =>
      _main.put('/api/admin/institutional/values/reorder', data: {'ids': ids});
  Future<void> reorderGacetaCategories(List<String> ids) async =>
      _main.put('/api/admin/gaceta/categories/reorder', data: {'ids': ids});
  Future<void> reorderOrganizationalUnits(List<String> ids) async {
    final items = ids
        .asMap()
        .entries
        .map((e) => {'id': e.value, 'display_order': e.key})
        .toList();
    await _main.put('/api/admin/organizational-units/reorder', data: {'items': items});
  }

  Future<void> reorderAuthorities(List<String> ids) async {
    final items = ids
        .asMap()
        .entries
        .map((e) => {'id': e.value, 'display_order': e.key})
        .toList();
    await _main.put('/api/admin/authorities/reorder', data: {'items': items});
  }

  void _ensureOk(Response<dynamic> response) {
    final code = response.statusCode ?? 0;
    if (code >= 400) {
      throw DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
      );
    }
  }

  Map<String, dynamic> _map(Response<dynamic> response) {
    _ensureOk(response);
    return Map<String, dynamic>.from(response.data as Map);
  }

  List<dynamic> _list(Response<dynamic> response) {
    _ensureOk(response);
    return List<dynamic>.from(response.data as List);
  }
}
