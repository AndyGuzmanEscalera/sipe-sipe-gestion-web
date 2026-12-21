/// Almacén en memoria del access token.
///
/// El access token NO se persiste: vive mientras la aplicación está abierta.
/// El refresh token pertenece al navegador como cookie HttpOnly; el código
/// Flutter nunca lo lee ni lo almacena.
class AuthTokenStore {
  String? _accessToken;
  int _generation = 0;

  /// Se incrementa al abrir o cerrar sesión. Permite descartar refrescos
  /// que pertenecen a una sesión anterior.
  int get generation => _generation;

  String? get accessToken => _accessToken;

  void startSession(String token) {
    _generation++;
    _accessToken = token;
  }

  void setAccessToken(String? token) {
    _accessToken = token;
  }

  void clear() {
    _generation++;
    _accessToken = null;
  }
}
