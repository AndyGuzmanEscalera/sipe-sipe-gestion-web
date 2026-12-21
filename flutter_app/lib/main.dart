// This panel is intentionally built for Flutter Web and opens public PDFs in a browser tab.
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:gestion_api/gestion_api.dart';
import 'package:gestion_repository/gestion_repository.dart';

import 'core/util/form/controllers/controllers.dart';
import 'core/util/form/validator_field/valid.dart';
import 'core/util/form/validator_field/validator_field.dart';
import 'core/datetime/la_paz_datetime.dart';
import 'core/util/gaceta_date.dart';
import 'shared/widgets/form/app_date_picker_field.dart';
import 'shared/widgets/form/app_text_field.dart';
import 'cms/cms_save.dart';
import 'cms/editorial_cms_pages.dart';
import 'cms/structured_cms_pages.dart';

final getIt = GetIt.instance;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final api = GestionApi();
  final repository = GestionRepository(api);
  getIt.registerSingleton<GestionApi>(api);
  getIt.registerSingleton<GestionRepository>(repository);
  runApp(GestionApp(repository: repository, api: api));
}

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

  /// Restaura la sesión con la cookie HttpOnly del refresh token.
  ///
  /// La renovación es transparente: si el access token expiró, el
  /// interceptor lo refresca y reintenta la petición una sola vez.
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

  /// Callback del cliente: la sesión terminó (el refresh falló).
  void onSessionEnded() {
    if (!isClosed) emit(null);
  }
}

class GestionApp extends StatelessWidget {
  const GestionApp({
    required this.repository,
    required this.api,
    super.key,
  });

  final GestionRepository repository;
  final GestionApi api;

  @override
  Widget build(BuildContext context) => RepositoryProvider.value(
        value: repository,
        child: BlocProvider(
          create: (_) {
            final cubit = SessionCubit(repository)..restore();
            api.onSessionEnded = cubit.onSessionEnded;
            return cubit;
          },
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Sipe Sipe Gestión',
            locale: const Locale('es', 'BO'),
            supportedLocales: const [Locale('es', 'BO'), Locale('es')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                  seedColor: const Color(0xff40902f),
                  brightness: Brightness.light),
              scaffoldBackgroundColor: const Color(0xfff6f8f7),
              useMaterial3: true,
            ),
            home: const AppShell(),
          ),
        ),
      );
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

bool hasPermission(Map<String, dynamic> session, String permission) {
  final permissions = (session['permissions'] as List<dynamic>? ?? [])
      .map((value) => value.toString());
  return permissions.contains(permission);
}

/// Valida una fecha en formato AAAA-MM-DD (el que espera el backend).

class _ShellDestination {
  const _ShellDestination(this.title, this.page, {this.group = 'Página web'});
  final String title;
  final Widget page;
  final String group;
}

class _AppShellState extends State<AppShell> {
  int index = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>().state;
    if (session == null) return const LoginPage();
    final api = getIt<GestionApi>();
    final destinations = [
      const _ShellDestination('General', SettingsPage()),
      const _ShellDestination('Alcalde', MayorPage()),
      const _ShellDestination('Institucional', InstitutionalPage()),
      const _ShellDestination('Valores', ValuesPage()),
      const _ShellDestination('Autoridades / Gabinete', AuthoritiesPage()),
      const       _ShellDestination('Gaceta', GacetaPage()),
      _ShellDestination('Concejo', councilPage(api)),
      _ShellDestination('Noticias', newsPage(api)),
      _ShellDestination('Eventos', eventsPage(api)),
      _ShellDestination('Avisos', noticesPage(api)),
      _ShellDestination('Galería', galleryPage(api)),
      _ShellDestination('Trámites', proceduresPage(api)),
      _ShellDestination('Turismo', tourismPage(api)),
      _ShellDestination('Transparencia', transparencyPage(api)),
      _ShellDestination('Indicadores', statsPage(api)),
      _ShellDestination('Enlaces / Accesos', linksPage(api)),
      _ShellDestination('Mensajes de contacto', contactInboxPage(api), group: 'Administración'),
      const _ShellDestination('Usuarios', UsersPage(), group: 'Administración'),
      const _ShellDestination('Roles', RolesPage(), group: 'Administración'),
    ];
    final current = destinations[index];
    final groups = <String, List<_ShellDestination>>{};
    for (final item in destinations) {
      groups.putIfAbsent(item.group, () => []).add(item);
    }
    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              const DrawerHeader(
                child: Text('Sipe Sipe Gestión', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ),
              for (final group in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(group.key, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xff40902f))),
                ),
                for (final item in group.value)
                  ListTile(
                    title: Text(item.title),
                    selected: destinations[index] == item,
                    onTap: () {
                      setState(() => index = destinations.indexOf(item));
                      Navigator.pop(context);
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          AppHeader(
            title: current.title,
            session: session,
            onMenu: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          Expanded(child: current.page),
        ],
      ),
    );
  }
}

class AppHeader extends StatelessWidget {
  const AppHeader({required this.title, required this.session, this.onMenu, super.key});
  final String title;
  final Map<String, dynamic> session;
  final VoidCallback? onMenu;
  @override
  Widget build(BuildContext context) => Container(
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 28),
        decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: Color(0xffdce8e0)))),
        child: Row(children: [
          if (onMenu != null)
            IconButton(
              tooltip: 'Menú',
              onPressed: onMenu,
              icon: const Icon(Icons.menu),
            ),
          Expanded(
              child: Text(title,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700))),
          Text(session['username'] as String? ?? '',
              style: const TextStyle(color: Color(0xff52675e))),
          const SizedBox(width: 14),
          IconButton(
              tooltip: 'Cerrar sesión',
              onPressed: () => context.read<SessionCubit>().logout(),
              icon: const Icon(Icons.logout)),
        ]),
      );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final username = TextEditingController();
  final password = TextEditingController();
  bool loading = false;
  String? error;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.account_balance,
                          size: 48, color: Color(0xff087443)),
                      const SizedBox(height: 14),
                      Text('Sipe Sipe Gestión',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const Text('Plataforma de Gestión Municipal',
                          textAlign: TextAlign.center),
                      const SizedBox(height: 28),
                      TextField(
                          controller: username,
                          decoration: const InputDecoration(
                              labelText: 'Usuario',
                              border: OutlineInputBorder())),
                      const SizedBox(height: 14),
                      TextField(
                          controller: password,
                          obscureText: true,
                          decoration: const InputDecoration(
                              labelText: 'Contraseña',
                              border: OutlineInputBorder())),
                      if (error != null)
                        Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(error!,
                                style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.error))),
                      const SizedBox(height: 22),
                      FilledButton(
                          onPressed: loading ? null : _submit,
                          child: loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : const Text('Ingresar')),
                    ]),
              ),
            ),
          ),
        ),
      );
  Future<void> _submit() async {
    setState(() {
      loading = true;
      error = null;
    });
    final message =
        await context.read<SessionCubit>().login(username.text, password.text);
    if (mounted) {
      setState(() {
        loading = false;
        error = message;
      });
    }
  }
}

abstract class AdminPageState<T extends StatefulWidget> extends State<T> {
  bool loading = true;
  String? error;
  GestionRepository get repository => context.read<GestionRepository>();
  GestionApi get api => getIt<GestionApi>();
  Widget busyOrError() => Center(
      child: error == null ? const CircularProgressIndicator() : Text(error!));
  Future<void> run(Future<void> Function() action) async {
    setState(() => loading = true);
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  InputDecoration decoration(String label) =>
      InputDecoration(labelText: label, border: const OutlineInputBorder());
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends AdminPageState<SettingsPage> {
  final formKey = GlobalKey<FormState>();
  final fields = <String, ControllerFieldPro>{};
  final keys = const [
    'name',
    'shortName',
    'motto',
    'locationLine',
    'email',
    'supportEmail',
    'phone',
    'address',
    'hours',
    'copyright',
    'edition',
    'facebook',
    'instagram',
    'youtube'
  ];
  @override
  void initState() {
    super.initState();
    for (final key in keys) {
      fields[key] = ControllerFieldPro();
    }
    _load();
  }

  Future<void> _load() async {
    final result = await repository.settings();
    if (!mounted) return;
    if (result.isSuccess) {
      for (final key in keys) {
        fields[key]!.setValue(result.value![key] as String? ?? '');
      }
    } else {
      error = result.failure?.message;
    }
    setState(() => loading = false);
  }

  @override
  void dispose() {
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return busyOrError();
    return Form(
      key: formKey,
      child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(
                spacing: 16,
                runSpacing: 16,
                children: keys
                    .map((key) => SizedBox(
                        width: 360,
                        child: AppTextField(
                            controller: fields[key]!,
                            label: _label(key),
                            helperText: _helper(key),
                            validators: _validators(key))))
                    .toList()),
            const SizedBox(height: 24),
            Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                    onPressed: () => _save(),
                    child: const Text('Guardar configuración')))
          ])),
    );
  }

  Future<void> _save() async {
    if (!formKey.currentState!.validate()) {
      _showFormError('Revise los campos marcados.');
      return;
    }
    await run(() async {
      final result = await repository
          .saveSettings({for (final key in keys) key: fields[key]!.getValue()});
      if (!result.isSuccess) throw result.failure!.message;
    });
    if (mounted && error == null) _showFormMessage('Configuración guardada.');
  }

  void _showFormMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _showFormError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  List<AbstractValid> _validators(String key) {
    switch (key) {
      case 'name':
        return [RequiredValid(error: 'Indique el nombre oficial.')];
      case 'shortName':
        return [RequiredValid(error: 'Indique el nombre corto.')];
      case 'email':
      case 'supportEmail':
        return [EmailValid()];
      case 'facebook':
      case 'instagram':
      case 'youtube':
        return [UrlValid()];
      case 'motto':
      case 'locationLine':
      case 'phone':
      case 'address':
      case 'hours':
      case 'copyright':
      case 'edition':
        return const [];
      default:
        return const [];
    }
  }

  String _label(String key) => switch (key) {
        'name' => 'Nombre oficial',
        'shortName' => 'Nombre corto',
        'motto' => 'Lema',
        'locationLine' => 'Ubicación',
        'email' => 'Correo institucional',
        'supportEmail' => 'Correo de soporte interno',
        'phone' => 'Teléfono',
        'address' => 'Dirección',
        'hours' => 'Horario de atención',
        'copyright' => 'Copyright',
        'edition' => 'Edición',
        'facebook' => 'Facebook',
        'instagram' => 'Instagram',
        'youtube' => 'YouTube',
        _ => key,
      };

  /// Ayuda al operador: indica el uso del dato y si se publica.
  String? _helper(String key) => switch (key) {
        'name' => 'Se muestra en el encabezado y en el pie del sitio.',
        'shortName' => 'Versión abreviada del nombre institucional.',
        'motto' => 'Eslogan institucional.',
        'locationLine' => 'Ciudad o departamento del municipio.',
        'email' => 'Correo de contacto publicado en el sitio.',
        'supportEmail' => 'Uso interno. No se publica en el sitio web.',
        'phone' => 'Teléfono de la oficina central.',
        'address' => 'Dirección de la oficina central.',
        'hours' => 'Horario de atención al ciudadano.',
        'copyright' => 'Texto legal del pie de página.',
        'edition' => 'Edición vigente del portal.',
        'facebook' => 'Enlace público (https://…).',
        'instagram' => 'Enlace público (https://…).',
        'youtube' => 'Enlace público (https://…).',
        _ => null,
      };
}

class MayorPage extends StatefulWidget {
  const MayorPage({super.key});
  @override
  State<MayorPage> createState() => _MayorPageState();
}

class _MayorPageState extends AdminPageState<MayorPage> {
  final formKey = GlobalKey<FormState>();
  final name = ControllerFieldPro(),
      title = ControllerFieldPro(),
      welcome = ControllerFieldPro(),
      message = ControllerFieldPro(),
      note = ControllerFieldPro();
  String? mayorId;
  PlatformFile? photo;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    name.dispose();
    title.dispose();
    welcome.dispose();
    message.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final result = await repository.mayor();
    if (result.isSuccess) {
      final item = result.value;
      if (item != null) {
        mayorId = item['id'] as String?;
        name.setValue(item['name'] ?? '');
        title.setValue(item['title'] ?? '');
        welcome.setValue(item['welcome_title'] ?? '');
        message.setValue(item['message'] ?? '');
        note.setValue(item['photo_note'] ?? '');
      }
    } else {
      error = result.failure?.message;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => loading
      ? busyOrError()
      : Form(
          key: formKey,
          child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                        controller: name,
                        label: 'Nombre',
                        maxLength: 200,
                        validators: [
                          RequiredValid(
                              error: 'Indique el nombre del alcalde.'),
                        ]),
                    AppTextField(
                        controller: title,
                        label: 'Cargo',
                        maxLength: 200,
                        validators: [
                          RequiredValid(error: 'Indique el cargo del alcalde.'),
                        ]),
                    AppTextField(
                        controller: welcome,
                        label: 'Título de bienvenida',
                        maxLength: 300),
                    AppTextField(
                        controller: message,
                        label: 'Mensaje',
                        minLines: 4,
                        maxLines: 8,
                        maxLength: 2000),
                    AppTextField(
                        controller: note,
                        label: 'Nota de foto',
                        maxLength: 500),
                    OutlinedButton.icon(
                        onPressed: () async {
                          final result = await FilePicker.platform
                              .pickFiles(type: FileType.image, withData: true);
                          if (result != null && mounted) {
                            setState(() => photo = result.files.single);
                          }
                        },
                        icon: const Icon(Icons.image),
                        label: Text(photo?.name ?? 'Seleccionar foto')),
                    const SizedBox(height: 22),
                    Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton(
                            onPressed: () => _save(),
                            child: const Text('Guardar alcalde')))
                  ])),
        );

  Future<void> _save() async {
    if (!formKey.currentState!.validate()) {
      _showMessage('Revise los campos marcados.');
      return;
    }
    final result = await repository.saveMayor(
        id: mayorId,
        name: name.getValue(),
        title: title.getValue(),
        welcomeTitle: welcome.getValue(),
        message: message.getValue(),
        photoNote: note.getValue(),
        photoBytes: photo?.bytes,
        photoFilename: photo?.name);
    if (!result.isSuccess && mounted) {
      _showMessage(result.failure!.message);
    } else if (mounted) {
      _showMessage('Alcalde guardado');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class InstitutionalPage extends StatefulWidget {
  const InstitutionalPage({super.key});
  @override
  State<InstitutionalPage> createState() => _InstitutionalPageState();
}

class _InstitutionalPageState extends AdminPageState<InstitutionalPage> {
  final formKey = GlobalKey<FormState>();
  final mission = ControllerFieldPro(), vision = ControllerFieldPro();
  List<dynamic> units = [];
  String? unitsError;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    mission.dispose();
    vision.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final result = await repository.institutional();
    if (!mounted) return;
    if (result.isSuccess) {
      mission.setValue(result.value!['mission'] ?? '');
      vision.setValue(result.value!['vision'] ?? '');
    } else {
      error = result.failure?.message;
    }
    await _loadUnits();
    if (mounted) setState(() => loading = false);
  }

  Future<void> _loadUnits() async {
    final session = context.read<SessionCubit>().state!;
    if (!hasPermission(session, 'gestion.organizational_units.read')) return;
    final result = await repository.organizationalUnits();
    if (!mounted) return;
    setState(() {
      if (result.isSuccess) units = result.value!;
      unitsError = result.failure?.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>().state!;
    final canReadUnits =
        hasPermission(session, 'gestion.organizational_units.read');
    final canManageUnits =
        hasPermission(session, 'gestion.organizational_units.manage');
    return loading
        ? busyOrError()
        : Form(
            key: formKey,
            child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                          controller: mission,
                          label: 'Misión',
                          minLines: 5,
                          maxLines: 10,
                          maxLength: 2000),
                      AppTextField(
                          controller: vision,
                          label: 'Visión',
                          minLines: 5,
                          maxLines: 10,
                          maxLength: 2000),
                      const SizedBox(height: 8),
                      Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton(
                              onPressed: () => _save(),
                              child: const Text('Guardar información'))),
                      if (canReadUnits) ...[
                        const SizedBox(height: 32),
                        if (unitsError != null)
                          Text(
                              'No se pudieron consultar las unidades: ${unitsError!}')
                        else
                          _OrganizationalUnitsSection(
                            units: units,
                            onCreate:
                                canManageUnits ? () => _unitDialog() : null,
                            onEdit: canManageUnits
                                ? (unit) => _unitDialog(existing: unit)
                                : null,
                            onToggle: canManageUnits ? _toggleUnit : null,
                            onMove: canManageUnits ? _moveUnit : null,
                          ),
                      ],
                    ])),
          );
  }

  Future<void> _save() async {
    if (!formKey.currentState!.validate()) {
      _showMessage('Revise los campos marcados.');
      return;
    }
    await run(() async {
      final result = await repository.saveInstitutional(
          mission.getValue(), vision.getValue());
      if (!result.isSuccess) throw result.failure!.message;
    });
    if (mounted && error == null) {
      _showMessage('Información institucional guardada.');
    }
  }

  Future<void> _moveUnit(int index, int delta) async {
    final next = index + delta;
    if (next < 0 || next >= units.length) return;
    final sorted = units.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final row = sorted.removeAt(index);
    sorted.insert(next, row);
    final ok = await runCmsSave(
      context,
      successMessage: 'Orden actualizado.',
      action: () => api.reorderOrganizationalUnits(sorted.map((e) => e['id'] as String).toList()),
    );
    if (ok) await _loadUnits();
  }

  Future<void> _toggleUnit(Map unit) async {
    final active = unit['is_active'] == true;
    final result = await repository.toggleOrganizationalUnit(
        unit['id'] as String, active ? 'deactivate' : 'activate');
    if (!mounted) return;
    if (result.isSuccess) {
      await _loadUnits();
    } else {
      _showMessage(result.failure!.message);
    }
  }

  Future<void> _unitDialog({Map? existing}) async {
    final name = ControllerFieldPro();
    final description = ControllerFieldPro();
    final order = ControllerFieldPro();
    name.setValue(existing?['name'] as String? ?? '');
    description.setValue(existing?['description'] as String? ?? '');
    order.setValue('${existing?['display_order'] ?? units.length}');
    final formKey = GlobalKey<FormState>();

    await showDialog(
        context: context,
        builder: (_) => AlertDialog(
                title: Text(existing == null
                    ? 'Nueva unidad organizacional'
                    : 'Editar unidad organizacional'),
                content: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppTextField(
                            controller: name,
                            label: 'Nombre',
                            maxLength: 200,
                            validators: [
                              RequiredValid(
                                  error: 'Indique el nombre de la unidad.'),
                            ]),
                        AppTextField(
                            controller: description,
                            label: 'Descripción',
                            minLines: 2,
                            maxLines: 5),
                        AppTextField(
                            controller: order,
                            label: 'Orden de visualización',
                            validators: [
                              RequiredValid(error: 'Indique el orden.'),
                            ]),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final displayOrder =
                            int.tryParse(order.getValue().trim());
                        if (displayOrder == null ||
                            displayOrder < 0 ||
                            displayOrder > 2147483647) {
                          _showMessage(
                              'Indique un orden de visualización válido.');
                          return;
                        }
                        final result = await repository.saveOrganizationalUnit(
                            id: existing?['id'] as String?,
                            name: name.getValue(),
                            description: description.getValue().isEmpty
                                ? null
                                : description.getValue(),
                            displayOrder: displayOrder,
                            active: existing?['is_active'] != false);
                        if (result.isSuccess && mounted) {
                          Navigator.pop(context);
                          await _loadUnits();
                        } else if (mounted) {
                          _showMessage(result.failure?.message ??
                              'No se pudo guardar la unidad.');
                        }
                      },
                      child: const Text('Guardar'))
                ]));
    name.dispose();
    description.dispose();
    order.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Unidades organizacionales: se administran dentro de la página
/// Institucional porque forman parte de la estructura institucional.
class _OrganizationalUnitsSection extends StatelessWidget {
  const _OrganizationalUnitsSection({
    required this.units,
    required this.onCreate,
    required this.onEdit,
    required this.onToggle,
    this.onMove,
  });

  final List<dynamic> units;
  final VoidCallback? onCreate;
  final ValueChanged<Map>? onEdit;
  final ValueChanged<Map>? onToggle;
  final void Function(int index, int delta)? onMove;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Unidades organizacionales',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                      'Se muestran en la sección Estructura del sitio web. Sólo las unidades activas son públicas.',
                      style: Theme.of(context).textTheme.bodySmall),
                ])),
            if (onCreate != null)
              FilledButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(Icons.add),
                  label: const Text('Nueva unidad')),
          ]),
          const SizedBox(height: 12),
          if (units.isEmpty)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('No hay unidades organizacionales registradas.'))
          else
            ...units.asMap().entries.map((entry) {
              final i = entry.key;
              final unit = entry.value as Map;
              final active = unit['is_active'] == true;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(unit['name'] as String? ?? ''),
                subtitle: Text(
                    '${unit['description'] ?? 'Sin descripción'} · Orden ${unit['display_order'] ?? 0}'),
                trailing: Wrap(
                  spacing: 8,
                  children: [
                    if (onMove != null) ...[
                      IconButton(
                        icon: const Icon(Icons.arrow_upward),
                        tooltip: 'Subir',
                        onPressed: i == 0 ? null : () => onMove!(i, -1),
                      ),
                      IconButton(
                        icon: const Icon(Icons.arrow_downward),
                        tooltip: 'Bajar',
                        onPressed: i >= units.length - 1 ? null : () => onMove!(i, 1),
                      ),
                    ],
                    Text(active ? 'Activa' : 'Inactiva'),
                    if (onEdit != null)
                      IconButton(
                          tooltip: 'Editar',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => onEdit!(unit)),
                    if (onToggle != null)
                      IconButton(
                          tooltip: active ? 'Desactivar' : 'Activar',
                          icon: Icon(active
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined),
                          onPressed: () => onToggle!(unit)),
                  ],
                ),
              );
            }),
        ],
      );
}

class ValuesPage extends StatefulWidget {
  const ValuesPage({super.key});
  @override
  State<ValuesPage> createState() => _ValuesPageState();
}

class _ValuesPageState extends AdminPageState<ValuesPage> {
  List<dynamic> items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await repository.values();
    if (result.isSuccess) {
      items = result.value!;
    } else {
      error = result.failure?.message;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => loading
      ? busyOrError()
      : Padding(
          padding: const EdgeInsets.all(28),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                    onPressed: () => _dialog(),
                    icon: const Icon(Icons.add),
                    label: const Text('Nuevo valor'))),
            const SizedBox(height: 18),
            Expanded(
                child: ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (_, i) {
                      final item = items[i] as Map;
                      return ListTile(
                          title: Text(item['value'] as String),
                          subtitle: Text('Orden: ${item['sort_order']}'),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.arrow_upward),
                                tooltip: 'Subir',
                                onPressed: i == 0 ? null : () => _moveValue(i, -1),
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_downward),
                                tooltip: 'Bajar',
                                onPressed: i >= items.length - 1 ? null : () => _moveValue(i, 1),
                              ),
                              Text(item['is_active'] == true ? 'Activo' : 'Inactivo'),
                            ],
                          ));
                    }))
          ]));
  Future<void> _moveValue(int index, int delta) async {
    final next = index + delta;
    if (next < 0 || next >= items.length) return;
    final sorted = items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final row = sorted.removeAt(index);
    sorted.insert(next, row);
    final ok = await runCmsSave(
      context,
      successMessage: 'Orden actualizado.',
      action: () => api.reorderInstitutionalValues(sorted.map((e) => e['id'] as String).toList()),
    );
    if (ok) await _load();
  }

  Future<void> _dialog() async {
    final controller = ControllerFieldPro();
    final formKey = GlobalKey<FormState>();
    await showDialog(
        context: context,
        builder: (_) => AlertDialog(
                title: const Text('Nuevo valor'),
                content: Form(
                    key: formKey,
                    child: AppTextField(
                        controller: controller,
                        label: 'Valor',
                        maxLength: 500,
                        validators: [
                          RequiredValid(
                              error: 'Indique el valor institucional.'),
                        ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final result = await repository.saveValue(
                            value: controller.getValue(),
                            sortOrder: items.length,
                            active: true);
                        if (result.isSuccess && mounted) {
                          Navigator.pop(context);
                          _load();
                        } else if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text(result.failure?.message ??
                                  'No se pudo guardar el valor.')));
                        }
                      },
                      child: const Text('Guardar'))
                ]));
    controller.dispose();
  }
}

class AuthoritiesPage extends StatefulWidget {
  const AuthoritiesPage({super.key});
  @override
  State<AuthoritiesPage> createState() => _AuthoritiesPageState();
}

class _AuthoritiesPageState extends AdminPageState<AuthoritiesPage> {
  List<dynamic> items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await repository.authorities();
    if (result.isSuccess) {
      items = result.value!;
    } else {
      error = result.failure?.message;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => loading
      ? busyOrError()
      : Padding(
          padding: const EdgeInsets.all(28),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                    onPressed: () => _dialog(),
                    icon: const Icon(Icons.add),
                    label: const Text('Nueva autoridad'))),
            const SizedBox(height: 18),
            Expanded(
                child: ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (_, i) {
                      final item = items[i] as Map;
                      final published = item['is_published'] == true;
                      final active = item['is_active'] == true;
                      return ListTile(
                          title: Text(item['name'] as String? ?? ''),
                          subtitle: Text(
                              '${item['position'] ?? ''} · Orden ${item['display_order'] ?? 0}'),
                          trailing: Wrap(
                            spacing: 8,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.arrow_upward),
                                tooltip: 'Subir',
                                onPressed: i == 0 ? null : () => _moveAuthority(i, -1),
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_downward),
                                tooltip: 'Bajar',
                                onPressed: i >= items.length - 1 ? null : () => _moveAuthority(i, 1),
                              ),
                              Text(published ? 'Publicada' : 'Borrador'),
                              Text(active ? 'Activa' : 'Inactiva'),
                              IconButton(
                                  tooltip: 'Editar',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _dialog(existing: item)),
                              IconButton(
                                  tooltip:
                                      published ? 'Despublicar' : 'Publicar',
                                  icon: Icon(published
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined),
                                  onPressed: () => _toggle(item['id'] as String,
                                      published ? 'unpublish' : 'publish')),
                            ],
                          ));
                    }))
          ]));

  Future<void> _toggle(String id, String action) async {
    await run(() async {
      final result = await repository.toggleAuthority(id, action);
      if (!result.isSuccess) throw result.failure!.message;
      await _load();
    });
  }

  Future<void> _moveAuthority(int index, int delta) async {
    final next = index + delta;
    if (next < 0 || next >= items.length) return;
    final sorted = items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final row = sorted.removeAt(index);
    sorted.insert(next, row);
    final ok = await runCmsSave(
      context,
      successMessage: 'Orden actualizado.',
      action: () => api.reorderAuthorities(sorted.map((e) => e['id'] as String).toList()),
    );
    if (ok) await _load();
  }

  Future<void> _dialog({Map? existing}) async {
    final name = ControllerFieldPro();
    final professionalTitle = ControllerFieldPro();
    final position = ControllerFieldPro();
    final description = ControllerFieldPro();
    final order = ControllerFieldPro();
    name.setValue(existing?['name'] as String? ?? '');
    professionalTitle
        .setValue(existing?['professional_title'] as String? ?? '');
    position.setValue(existing?['position'] as String? ?? '');
    description.setValue(existing?['description'] as String? ?? '');
    order.setValue('${existing?['display_order'] ?? items.length}');
    PlatformFile? photo;
    final formKey = GlobalKey<FormState>();
    final published = existing?['is_published'] == true;
    var publishNow = published;

    await showDialog(
        context: context,
        builder: (_) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
                    title: Text(existing == null
                        ? 'Nueva autoridad'
                        : 'Editar autoridad'),
                    content: SingleChildScrollView(
                      child: Form(
                        key: formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppTextField(
                                controller: name,
                                label: 'Nombre',
                                validators: [
                                  RequiredValid(
                                      error: 'Indique el nombre completo.'),
                                ]),
                            AppTextField(
                                controller: professionalTitle,
                                label: 'Título profesional'),
                            AppTextField(
                                controller: position,
                                label: 'Cargo',
                                validators: [
                                  RequiredValid(error: 'Indique el cargo.'),
                                ]),
                            AppTextField(
                                controller: description,
                                label: 'Descripción',
                                minLines: 3,
                                maxLines: 6),
                            AppTextField(
                                controller: order,
                                label: 'Orden de visualización',
                                validators: [
                                  RequiredValid(error: 'Indique el orden.'),
                                ]),
                            const SizedBox(height: 8),
                            Row(children: [
                              Checkbox(
                                  value: publishNow,
                                  onChanged: (value) => setDialogState(
                                      () => publishNow = value ?? false)),
                              const Expanded(
                                  child: Text('Publicar en el sitio web')),
                            ]),
                            TextButton.icon(
                                onPressed: () async {
                                  final picked = await FilePicker.platform
                                      .pickFiles(type: FileType.image);
                                  if (picked != null) {
                                    setDialogState(
                                        () => photo = picked.files.single);
                                  }
                                },
                                icon: const Icon(Icons.photo_outlined),
                                label: Text(photo?.name ?? 'Seleccionar foto')),
                          ],
                        ),
                      ),
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancelar')),
                      FilledButton(
                          onPressed: () async {
                            if (!formKey.currentState!.validate()) return;
                            final displayOrder =
                                int.tryParse(order.getValue()) ?? 0;
                            final result = await repository.saveAuthority(
                                id: existing?['id'] as String?,
                                name: name.getValue(),
                                professionalTitle: professionalTitle.getValue(),
                                position: position.getValue(),
                                description: description.getValue(),
                                displayOrder: displayOrder,
                                published: publishNow,
                                photoBytes: photo?.bytes,
                                photoFilename: photo?.name);
                            if (!mounted || !context.mounted) return;
                            if (result.isSuccess) {
                              Navigator.pop(context);
                              _load();
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text(result.failure?.message ??
                                          'No se pudo guardar la autoridad.')));
                            }
                          },
                          child: const Text('Guardar'))
                    ])));
    name.dispose();
    professionalTitle.dispose();
    position.dispose();
    description.dispose();
    order.dispose();
  }
}

class GacetaPage extends StatefulWidget {
  const GacetaPage({super.key});
  @override
  State<GacetaPage> createState() => _GacetaPageState();
}

class _GacetaPageState extends AdminPageState<GacetaPage> {
  static const _noEmitter = '';
  static const _otherEmitter = 'other';
  List<dynamic> categories = [], documents = [], units = [];
  String? unitsError;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => loading = true);
    final cats = await repository.categories();
    final docs = await repository.documents();
    if (!mounted) return;
    final session = context.read<SessionCubit>().state!;
    if (hasPermission(session, 'gestion.organizational_units.read') &&
        hasPermission(session, 'gestion.gaceta.manage')) {
      final unitList = await repository.organizationalUnits();
      if (unitList.isSuccess) units = unitList.value!;
      unitsError = unitList.failure?.message;
    }
    if (cats.isSuccess) categories = cats.value!;
    if (docs.isSuccess) documents = (docs.value!['items'] as List<dynamic>);
    if (!cats.isSuccess) error = cats.failure?.message;
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return busyOrError();
    final session = context.watch<SessionCubit>().state!;
    final canRead = hasPermission(session, 'gestion.gaceta.read');
    final canManage = hasPermission(session, 'gestion.gaceta.manage');
    final canPublish = hasPermission(session, 'gestion.gaceta.publish');
    if (!canRead) {
      return const Center(
          child: Text('No tienes permisos para ver la Gaceta.'));
    }

    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (canManage)
            FilledButton.icon(
                onPressed: _categoryDialog,
                icon: const Icon(Icons.category),
                label: const Text('Nueva categoría')),
          if (canManage) const SizedBox(width: 12),
          if (canManage)
            OutlinedButton.icon(
                onPressed: categories.isEmpty ? null : _categoriesOrderDialog,
                icon: const Icon(Icons.swap_vert),
                label: const Text('Ordenar categorías')),
          if (canManage) const SizedBox(width: 12),
          if (canManage)
            FilledButton.icon(
                onPressed: categories.isEmpty ? null : _documentDialog,
                icon: const Icon(Icons.add),
                label: const Text('Nuevo documento')),
        ]),
        const SizedBox(height: 18),
        _GacetaHeader(),
        const Divider(height: 1),
        Expanded(
            child: documents.isEmpty
                ? const Center(child: Text('No hay documentos de Gaceta.'))
                : ListView.separated(
                    itemCount: documents.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) => _documentRow(documents[i] as Map,
                        canManage: canManage, canPublish: canPublish),
                  ))
      ]),
    );
  }

  Widget _documentRow(Map doc,
      {required bool canManage, required bool canPublish}) {
    final published = doc['is_published'] == true;
    final pdf = doc['pdf'] as Map?;
    final emitter = doc['emitter'] as Map?;
    final emitterName = emitter?['name'] as String?;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: LayoutBuilder(builder: (context, constraints) {
        final details =
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${doc['number']} · ${doc['title']}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
              '${doc['category']['name']} · ${doc['published_at']}'
              '${emitterName != null && emitterName.isNotEmpty ? ' · $emitterName' : ''}',
              style: Theme.of(context).textTheme.bodySmall),
        ]);
        final status = Chip(
          avatar: Icon(published ? Icons.public : Icons.edit_note, size: 16),
          label: Text(published ? 'Publicado' : 'Borrador'),
          backgroundColor:
              published ? const Color(0xffd9f2e3) : const Color(0xfff1f1ed),
        );
        final actions = Wrap(spacing: 4, children: [
          _actionButton(
              Icons.info_outline, 'Ver detalle', () => _documentDetail(doc)),
          if (canManage)
            _actionButton(
                Icons.edit_outlined, 'Editar', () => _documentDialog(doc)),
          if (canPublish)
            _actionButton(
                published ? Icons.visibility_off_outlined : Icons.publish,
                published ? 'Despublicar' : 'Publicar',
                () => _togglePublish(doc, !published)),
          if (pdf != null)
            _actionButton(Icons.picture_as_pdf_outlined, 'Abrir PDF',
                () => html.window.open(pdf['url'] as String, '_blank')),
          if (canManage)
            _actionButton(
                Icons.delete_outline, 'Eliminar', () => _deleteDocument(doc)),
        ]);
        if (constraints.maxWidth < 900) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                details,
                const SizedBox(height: 8),
                Row(children: [status, const Spacer(), actions]),
              ]);
        }
        return Row(children: [
          Expanded(flex: 4, child: details),
          SizedBox(width: 130, child: Text(doc['category']['name'] as String)),
          SizedBox(width: 120, child: Text(doc['published_at'] as String)),
          SizedBox(width: 120, child: status),
          SizedBox(width: 260, child: actions),
        ]);
      }),
    );
  }

  Widget _actionButton(IconData icon, String label, VoidCallback onPressed) {
    return Tooltip(
      message: label,
      child: IconButton(
          onPressed: onPressed,
          icon: Icon(icon),
          visualDensity: VisualDensity.compact),
    );
  }

  Future<void> _togglePublish(Map doc, bool publish) async {
    final result =
        await repository.toggleDocument(doc['id'] as String, publish);
    if (!result.isSuccess && mounted) {
      _showMessage(result.failure!.message);
      return;
    }
    await _load();
    if (mounted) {
      _showMessage(
          publish ? 'Documento publicado.' : 'Documento despublicado.');
    }
  }

  Future<void> _deleteDocument(Map doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar documento'),
        content: Text('¿Deseas dar de baja "${doc['title']}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (confirmed != true) return;
    final result = await repository.deleteDocument(doc['id'] as String);
    if (!result.isSuccess && mounted) {
      _showMessage(result.failure!.message);
      return;
    }
    await _load();
    if (mounted) _showMessage('Documento dado de baja.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Categorías que puede usar el documento:
  /// - al crear: solo las activas;
  /// - al editar: las activas más la propia, aunque esté inactiva
  ///   (el backend acepta conservarla y solo exige que la nueva esté activa).
  List<Map> _availableCategories(Map? existing) {
    final currentId = existing?['category_id'] as String?;
    return categories
        .where((item) => item['is_active'] == true || item['id'] == currentId)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> _categoriesOrderDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) {
          Future<void> move(int index, int delta) async {
            final next = index + delta;
            if (next < 0 || next >= categories.length) return;
            final sorted = categories.map((e) => Map<String, dynamic>.from(e as Map)).toList();
            final row = sorted.removeAt(index);
            sorted.insert(next, row);
            final ok = await runCmsSave(
              context,
              successMessage: 'Orden de categorías actualizado.',
              action: () => api.reorderGacetaCategories(sorted.map((e) => e['id'] as String).toList()),
            );
            if (ok) {
              await _load();
              if (context.mounted) setDlg(() {});
            }
          }

          return AlertDialog(
            title: const Text('Orden de categorías'),
            content: SizedBox(
              width: 480,
              height: 380,
              child: categories.isEmpty
                  ? const Text('No hay categorías.')
                  : ListView.separated(
                      itemCount: categories.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final c = categories[i] as Map;
                        return ListTile(
                          title: Text(c['name'] as String? ?? ''),
                          subtitle: Text('Posición ${c['sort_order']} · ${c['is_active'] == true ? 'Activa' : 'Inactiva'}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Subir',
                                icon: const Icon(Icons.arrow_upward),
                                onPressed: i == 0 ? null : () => move(i, -1),
                              ),
                              IconButton(
                                tooltip: 'Bajar',
                                icon: const Icon(Icons.arrow_downward),
                                onPressed: i >= categories.length - 1 ? null : () => move(i, 1),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dlgContext), child: const Text('Cerrar')),
            ],
          );
        },
      ),
    );
  }

  Future<void> _categoryDialog() async {
    final name = ControllerFieldPro();
    final formKey = GlobalKey<FormState>();
    await showDialog(
        context: context,
        builder: (_) => AlertDialog(
                title: const Text('Nueva categoría'),
                content: Form(
                    key: formKey,
                    child: AppTextField(
                        controller: name,
                        label: 'Nombre',
                        maxLength: 150,
                        validators: [
                          RequiredValid(
                              error: 'Indique el nombre de la categoría.'),
                        ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final result = await repository.saveCategory(
                            name: name.getValue(),
                            sortOrder: categories.length,
                            active: true);
                        if (result.isSuccess && mounted) {
                          Navigator.pop(context);
                          _load();
                        } else if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text(result.failure?.message ??
                                  'No se pudo guardar la categoría.')));
                        }
                      },
                      child: const Text('Guardar'))
                ]));
    name.dispose();
  }

  Future<void> _documentDetail(Map document) async {
    final emitter = document['emitter'] as Map?;
    final description = document['description'] as String?;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(document['title'] as String),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                '${document['number']} · ${document['category']['name']} · ${document['published_at']}'),
            if (emitter != null) Text('Emisor: ${emitter['name']}'),
            if (description != null && description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(description),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Future<void> _documentDialog([Map? existing]) async {
    final number = ControllerFieldPro(),
        title = ControllerFieldPro(),
        description = ControllerFieldPro(),
        emitterLabel = ControllerFieldPro();
    final formKey = GlobalKey<FormState>();
    var publishedDate = parseApiDateOnly(initialPublishedAt(existing)) ?? DateTime.now();
    String? category = existing?['category_id'] as String? ??
        categories.first['id'] as String?;
    final existingEmitter = existing?['emitter'] as Map?;
    final currentUnit = existingEmitter?['unit_id'] as String?;
    final currentLabel =
        currentUnit == null ? (existingEmitter?['name'] as String?) : null;
    var emitter =
        currentUnit ?? (currentLabel == null ? _noEmitter : _otherEmitter);
    emitterLabel.setValue(currentLabel ?? '');
    final availableUnits = _availableUnits(existingEmitter);
    PlatformFile? file;
    final currentPdf = existing?['pdf'] as Map?;
    if (existing != null) {
      number.setValue(existing['number'] as String? ?? '');
      title.setValue(existing['title'] as String? ?? '');
      description.setValue(existing['description'] as String? ?? '');
    }
    await showDialog(
        context: context,
        builder: (_) => StatefulBuilder(
            builder: (context, refresh) => AlertDialog(
                    scrollable: true,
                    title: Text(existing == null
                        ? 'Nuevo documento de Gaceta'
                        : 'Editar documento de Gaceta'),
                    content: SizedBox(
                        width: 460,
                        child: Form(
                            key: formKey,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  DropdownButtonFormField<String>(
                                      value: category,
                                      decoration: decoration('Categoría'),
                                      validator: (value) =>
                                          Validator.validation(
                                              value,
                                              [
                                                RequiredValid(
                                                    error:
                                                        'Seleccione una categoría.')
                                              ],
                                              fieldLabel: 'Categoría'),
                                      items: _availableCategories(existing)
                                          .map((item) => DropdownMenuItem(
                                              value: item['id'] as String,
                                              child:
                                                  Text(item['name'] as String)))
                                          .toList(),
                                      onChanged: (value) =>
                                          refresh(() => category = value)),
                                  AppTextField(
                                      controller: number,
                                      label: 'Número',
                                      maxLength: 100,
                                      validators: [
                                        RequiredValid(
                                            error:
                                                'Indique el número del documento.'),
                                      ]),
                                  AppTextField(
                                      controller: title,
                                      label: 'Título',
                                      maxLength: 500,
                                      validators: [
                                        RequiredValid(
                                            error:
                                                'Indique el título del documento.'),
                                      ]),
                                  AppTextField(
                                      controller: description,
                                      label: 'Descripción',
                                      maxLength: 2000),
                                  DropdownButtonFormField<String>(
                                      value: emitter,
                                      isExpanded: true,
                                      decoration: decoration('Emisor').copyWith(
                                          helperText: unitsError == null
                                              ? null
                                              : 'No se pudo cargar el catálogo de unidades.'),
                                      items: [
                                        const DropdownMenuItem(
                                            value: _noEmitter,
                                            child: Text('Sin emisor')),
                                        ...availableUnits.map((item) =>
                                            DropdownMenuItem(
                                                value: item['id'] as String,
                                                child: Text(
                                                    item['name'] as String,
                                                    overflow: TextOverflow
                                                        .ellipsis))),
                                        const DropdownMenuItem(
                                            value: _otherEmitter,
                                            child: Text(
                                                'Otro / texto personalizado')),
                                      ],
                                      onChanged: (value) => refresh(
                                          () => emitter = value ?? _noEmitter)),
                                  if (emitter == _otherEmitter)
                                    AppTextField(
                                        controller: emitterLabel,
                                        label: 'Nombre del emisor',
                                        maxLength: 200,
                                        validators: [
                                          RequiredValid(
                                              error:
                                                  'Indique el nombre del emisor.'),
                                        ]),
                                  AppDatePickerField(
                                    initialValue: publishedDate,
                                    onChanged: (d) => refresh(() => publishedDate = d ?? publishedDate),
                                    label: 'Fecha de publicación',
                                    required: true,
                                  ),
                                  if (currentPdf != null && file == null)
                                    Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                            'PDF actual: ${currentPdf['original_filename']}')),
                                  OutlinedButton.icon(
                                      onPressed: () async {
                                        final result = await FilePicker.platform
                                            .pickFiles(
                                                type: FileType.custom,
                                                allowedExtensions: ['pdf'],
                                                withData: true);
                                        if (result != null) {
                                          refresh(
                                              () => file = result.files.single);
                                        }
                                      },
                                      icon: const Icon(Icons.upload_file),
                                      label: Text(file == null
                                          ? (existing == null
                                              ? 'Seleccionar PDF'
                                              : 'Reemplazar PDF')
                                          : file!.name))
                                ]))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancelar')),
                      FilledButton(
                          onPressed: (existing == null && file == null) ||
                                  category == null
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) {
                                    return;
                                  }
                                  final dateValue = formatApiDateOnly(publishedDate);
                                  final data = FormData.fromMap({
                                    'category_id': category,
                                    'number': number.getValue().trim(),
                                    'title': title.getValue(),
                                    'description': description.getValue(),
                                    'published_at': dateValue,
                                    'is_published':
                                        existing?['is_published'] == true
                                            ? 'true'
                                            : 'false',
                                    if (emitter == _noEmitter &&
                                        existingEmitter != null)
                                      'clear_emitter': 'true',
                                    if (emitter == _otherEmitter)
                                      'emitter_label':
                                          emitterLabel.getValue().trim(),
                                    if (emitter != _noEmitter &&
                                        emitter != _otherEmitter)
                                      'emitter_unit_id': emitter,
                                  });
                                  if (file != null) {
                                    data.files.add(MapEntry(
                                        'pdf',
                                        MultipartFile.fromBytes(file!.bytes!,
                                            filename: file!.name)));
                                  }
                                  final navigator = Navigator.of(context);
                                  final result =
                                      await repository.uploadDocument(data,
                                          id: existing?['id'] as String?);
                                  if (result.isSuccess && mounted) {
                                    navigator.pop();
                                    await _load();
                                    _showMessage(existing == null
                                        ? 'Documento creado.'
                                        : 'Documento actualizado.');
                                  } else if (mounted) {
                                    _showMessage(result.failure?.message ??
                                        'No se pudo guardar el documento.');
                                  }
                                },
                          child: const Text('Guardar'))
                    ])));
    number.dispose();
    title.dispose();
    description.dispose();
    emitterLabel.dispose();
  }

  List<Map> _availableUnits(Map? existingEmitter) {
    final currentId = existingEmitter?['unit_id'] as String?;
    final choices = units
        .cast<Map>()
        .where((item) => item['is_active'] == true || item['id'] == currentId)
        .toList();
    if (currentId != null && !choices.any((item) => item['id'] == currentId)) {
      choices.add({'id': currentId, 'name': existingEmitter!['name']});
    }
    return choices;
  }
}

class _GacetaHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Expanded(flex: 4, child: Text('Número / título')),
          SizedBox(width: 130, child: Text('Categoría')),
          SizedBox(width: 120, child: Text('Fecha')),
          SizedBox(width: 120, child: Text('Estado')),
          SizedBox(width: 260, child: Text('Acciones')),
        ]),
      );
}

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});
  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends AdminPageState<UsersPage> {
  List<dynamic> items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await repository.users();
    if (result.isSuccess) {
      items = result.value!;
    } else {
      error = result.failure?.message;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => loading
      ? busyOrError()
      : Padding(
          padding: const EdgeInsets.all(28),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Usuarios autorizados',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            Expanded(
                child: ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (_, i) {
                      final item = items[i] as Map;
                      final roles =
                          (item['roles'] as List<dynamic>? ?? []).join(', ');
                      return ListTile(
                          leading: const Icon(Icons.person_outline),
                          title: Text(item['username'] as String),
                          subtitle: Text('${item['email'] ?? ''} · $roles'),
                          trailing: Text(item['is_active'] == true
                              ? 'Activo'
                              : 'Inactivo'));
                    }))
          ]));
}

class RolesPage extends StatefulWidget {
  const RolesPage({super.key});
  @override
  State<RolesPage> createState() => _RolesPageState();
}

class _RolesPageState extends AdminPageState<RolesPage> {
  List<dynamic> items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await repository.roles();
    if (result.isSuccess) {
      items = result.value!;
    } else {
      error = result.failure?.message;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => loading
      ? busyOrError()
      : Padding(
          padding: const EdgeInsets.all(28),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Roles y permisos',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            Expanded(
                child: ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (_, i) {
                      final item = items[i] as Map;
                      final permissions =
                          (item['permission_ids'] as List<dynamic>? ?? [])
                              .length;
                      return ListTile(
                          leading: const Icon(Icons.security_outlined),
                          title: Text('${item['name']} (${item['code']})'),
                          subtitle: Text('$permissions permisos'),
                          trailing: Text(item['is_active'] == true
                              ? 'Activo'
                              : 'Inactivo'));
                    }))
          ]));
}
