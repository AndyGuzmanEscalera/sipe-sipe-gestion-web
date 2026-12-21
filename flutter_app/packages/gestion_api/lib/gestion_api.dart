import 'package:dio/dio.dart';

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

  Dio _baseDio() => Dio(BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 20),
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        // BrowserHttpClientAdapter lee esta opción de Dio y adjunta las
        // cookies HttpOnly en peticiones cross-origin.
        extra: const {'withCredentials': true},
      ));

  AuthTokenStore get tokenStore => _tokenStore;

  /// Renueva el access token usando la cookie de sesión.
  Future<String?> _performRefresh() async {
    final response = await _refresh.post('/api/admin/auth/refresh');
    final data = response.data;
    if (response.statusCode != 200 || data is! Map) return null;
    final token = data['access_token'];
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
    return data;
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
    final token = await _coordinator.refresh();
    return token != null && token.isNotEmpty;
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
  Map<String, dynamic> _map(Response<dynamic> response) =>
      Map<String, dynamic>.from(response.data as Map);
  List<dynamic> _list(Response<dynamic> response) =>
      List<dynamic>.from(response.data as List);
}
