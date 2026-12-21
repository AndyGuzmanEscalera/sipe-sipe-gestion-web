import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gestion_repository/gestion_repository.dart';

class SessionCubit extends Cubit<Map<String, dynamic>?> {
  SessionCubit(this.repository) : super(null);
  final GestionRepository repository;

  Future<String?> login(String username, String password) async {
    final result = await repository.login(username, password);
    if (!result.isSuccess) return result.failure?.message;
    final payload = result.value!;
    emit(Map<String, dynamic>.from(payload['user'] as Map));
    return null;
  }

  Future<void> restore() async {
    final restored = await repository.restore();
    if (!restored) return;
    final result = await repository.me();
    if (result.isSuccess) emit(result.value);
  }

  Future<void> logout() async {
    await repository.logout();
    emit(null);
  }

  void onSessionEnded() {
    if (!isClosed) emit(null);
  }
}