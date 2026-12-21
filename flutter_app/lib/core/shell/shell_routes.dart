/// Metadatos de navegación del panel (ruta ↔ módulo).
class ShellRouteSpec {
  const ShellRouteSpec({
    required this.title,
    required this.path,
    this.group = 'Página web',
  });

  final String title;
  /// Ruta sin barra final (p. ej. `/concejo`).
  final String path;
  final String group;

  static String normalizePath(String raw) {
    var p = raw;
    if (!p.startsWith('/')) p = '/$p';
    while (p.length > 1 && p.endsWith('/')) {
      p = p.substring(0, p.length - 1);
    }
    return p;
  }

  static const login = '/login';

  static const destinations = <ShellRouteSpec>[
    ShellRouteSpec(title: 'General', path: '/general'),
    ShellRouteSpec(title: 'Alcalde', path: '/alcalde'),
    ShellRouteSpec(title: 'Institucional', path: '/institucional'),
    ShellRouteSpec(title: 'Valores', path: '/valores'),
    ShellRouteSpec(title: 'Autoridades / Gabinete', path: '/autoridades'),
    ShellRouteSpec(title: 'Gaceta', path: '/gaceta'),
    ShellRouteSpec(title: 'Concejo', path: '/concejo'),
    ShellRouteSpec(title: 'Noticias', path: '/noticias'),
    ShellRouteSpec(title: 'Eventos', path: '/eventos'),
    ShellRouteSpec(title: 'Avisos', path: '/avisos'),
    ShellRouteSpec(title: 'Galería', path: '/galeria'),
    ShellRouteSpec(title: 'Trámites', path: '/tramites'),
    ShellRouteSpec(title: 'Turismo', path: '/turismo'),
    ShellRouteSpec(title: 'Transparencia', path: '/transparencia'),
    ShellRouteSpec(title: 'Indicadores', path: '/indicadores'),
    ShellRouteSpec(title: 'Enlaces / Accesos', path: '/enlaces'),
    ShellRouteSpec(
      title: 'Mensajes de contacto',
      path: '/mensajes-contacto',
      group: 'Administración',
    ),
    ShellRouteSpec(title: 'Usuarios', path: '/usuarios', group: 'Administración'),
    ShellRouteSpec(title: 'Roles', path: '/roles', group: 'Administración'),
  ];

  static ShellRouteSpec? forPath(String? location) {
    if (location == null || location.isEmpty) return null;
    final path = normalizePath(location);
    for (final spec in destinations) {
      if (spec.path == path) return spec;
    }
    return null;
  }
}