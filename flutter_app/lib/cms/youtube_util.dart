/// Validación de enlaces YouTube (misma lógica que el backend).
class YoutubeUtil {
  static final _id = RegExp(r'^[a-zA-Z0-9_-]{11}$');

  static String? validate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final id = extractId(raw.trim());
    if (id == null) return 'URL de YouTube no válida';
    return null;
  }

  static String? extractId(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    final host = uri.host.toLowerCase();
    if (host == 'youtu.be') {
      final id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
      return _id.hasMatch(id) ? id : null;
    }
    if (host.contains('youtube.com')) {
      if (uri.path == '/watch') {
        final id = uri.queryParameters['v'] ?? '';
        return _id.hasMatch(id) ? id : null;
      }
      for (final prefix in ['/embed/', '/shorts/', '/v/']) {
        if (uri.path.startsWith(prefix)) {
          final id = uri.path.substring(prefix.length).split('/').first;
          return _id.hasMatch(id) ? id : null;
        }
      }
    }
    return null;
  }
}