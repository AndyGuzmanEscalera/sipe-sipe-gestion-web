import 'dart:async';

import 'package:gestion_api/gestion_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthTokenStore', () {
    test('startSession incrementa la generación y guarda el token', () {
      final store = AuthTokenStore();
      expect(store.generation, 0);
      store.startSession('token-1');
      expect(store.accessToken, 'token-1');
      expect(store.generation, 1);
    });

    test('clear borra el token y genera una sesión nueva', () {
      final store = AuthTokenStore()..startSession('token-1');
      final generation = store.generation;
      store.clear();
      expect(store.accessToken, isNull);
      expect(store.generation, greaterThan(generation));
    });
  });

  group('AuthRefreshCoordinator', () {
    test('llamadas concurrentes ejecutan el refresco una sola vez', () async {
      var refreshCalls = 0;
      final tokenStore = AuthTokenStore();
      final coordinator = AuthRefreshCoordinator(
        refreshTokens: () async {
          refreshCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return 'rotated-token';
        },
        tokenStore: tokenStore,
        onSessionEnded: () {},
      );

      final results = await Future.wait([
        coordinator.refresh(),
        coordinator.refresh(),
        coordinator.refresh(),
      ]);

      expect(refreshCalls, 1);
      expect(results, everyElement('rotated-token'));
      expect(tokenStore.accessToken, 'rotated-token');
    });

    test('un refresco fallido limpia el token y avisa del fin de sesión', () async {
      var ended = false;
      final tokenStore = AuthTokenStore()..startSession('token-1');
      final coordinator = AuthRefreshCoordinator(
        refreshTokens: () async => null,
        tokenStore: tokenStore,
        onSessionEnded: () => ended = true,
      );

      final result = await coordinator.refresh();

      expect(result, isNull);
      expect(tokenStore.accessToken, isNull);
      expect(ended, isTrue);
    });

    test('un refresco retrasado no puede sustituir a una sesión nueva', () async {
      final tokens = AuthTokenStore()..startSession('first-user');
      final delayed = Completer<String>();
      var ended = false;
      final coordinator = AuthRefreshCoordinator(
        refreshTokens: () => delayed.future,
        tokenStore: tokens,
        onSessionEnded: () => ended = true,
      );

      final first = tokens.generation;
      final refresh = coordinator.refresh(generation: first);
      tokens.clear();
      tokens.startSession('second-user');
      delayed.complete('first-user-rotated');

      expect(await refresh, isNull);
      expect(tokens.accessToken, 'second-user');
      expect(ended, isFalse);
    });
  });
}
