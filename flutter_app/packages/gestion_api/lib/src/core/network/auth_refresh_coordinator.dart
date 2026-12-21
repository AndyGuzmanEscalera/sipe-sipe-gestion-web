import 'auth_token_store.dart';

/// Coordina la rotación del refresh token.
///
/// * Estado single-flight: si N peticiones reciben 401 a la vez, sólo sale
///   UN `POST /auth/refresh`; las demás esperan al mismo Future.
/// * Al tener éxito, escribe el nuevo access token en [AuthTokenStore].
/// * Al fallar, limpia el token y avisa a [onSessionEnded] para que la
///   aplicación vuelva al estado sin sesión.
class AuthRefreshCoordinator {
  AuthRefreshCoordinator({
    required Future<String?> Function() refreshTokens,
    required AuthTokenStore tokenStore,
    required void Function() onSessionEnded,
  })  : _refreshTokens = refreshTokens,
        _tokenStore = tokenStore,
        _onSessionEnded = onSessionEnded;

  final Future<String?> Function() _refreshTokens;
  final AuthTokenStore _tokenStore;
  final void Function() _onSessionEnded;

  Future<String?>? _inFlightRefresh;
  int? _refreshGeneration;

  /// Indica si la generación indicada sigue siendo la vigente.
  bool isCurrent(int? generation) =>
      generation == null || _tokenStore.generation == generation;

  /// Devuelve el nuevo access token (también escrito en el store) o null.
  Future<String?> refresh({int? generation}) {
    final current = generation ?? _tokenStore.generation;
    if (!isCurrent(current)) return Future.value();
    final inFlight = _inFlightRefresh;
    if (inFlight != null && _refreshGeneration == current) return inFlight;

    late final Future<String?> future;
    future = _doRefresh(current).whenComplete(() {
      if (identical(future, _inFlightRefresh)) {
        _inFlightRefresh = null;
      }
    });
    _refreshGeneration = current;
    _inFlightRefresh = future;
    return future;
  }

  Future<String?> _doRefresh(int generation) async {
    try {
      final token = await _refreshTokens();
      if (!isCurrent(generation)) return null;
      if (token == null || token.isEmpty) {
        _tokenStore.clear();
        _onSessionEnded();
        return null;
      }
      _tokenStore.setAccessToken(token);
      return token;
    } catch (_) {
      if (!isCurrent(generation)) return null;
      _tokenStore.clear();
      _onSessionEnded();
      return null;
    }
  }
}
