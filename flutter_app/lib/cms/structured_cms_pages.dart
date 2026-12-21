import 'package:flutter/material.dart';
import 'package:gestion_api/gestion_api.dart';

import 'media_picker_field.dart';
import 'youtube_util.dart';

InputDecoration _dec(String label) => InputDecoration(labelText: label, border: const OutlineInputBorder());

class NewsCmsPage extends StatefulWidget {
  const NewsCmsPage({required this.api, super.key});
  final GestionApi api;

  @override
  State<NewsCmsPage> createState() => _NewsCmsPageState();
}

class _NewsCmsPageState extends State<NewsCmsPage> {
  List<dynamic> items = [];
  var loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    items = await widget.api.newsList();
    if (mounted) setState(() => loading = false);
  }

  Future<void> _dialog({Map? existing}) async {
    final title = TextEditingController(text: existing?['title'] as String? ?? '');
    final slug = TextEditingController(text: existing?['slug'] as String? ?? '');
    final excerpt = TextEditingController(text: existing?['excerpt'] as String? ?? '');
    final body = TextEditingController(text: existing?['body'] as String? ?? '');
    final category = TextEditingController(text: existing?['category'] as String? ?? '');
    final author = TextEditingController(text: existing?['author'] as String? ?? '');
    final publishedAt = TextEditingController(text: existing?['published_at'] as String? ?? '');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    var featured = existing?['featured'] == true;
    String? coverId = (existing?['cover'] as Map?)?['id'] as String?;
    String? coverUrl = (existing?['cover'] as Map?)?['url'] as String?;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nueva noticia' : 'Editar noticia'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TextField(controller: title, decoration: _dec('Título')),
                  TextField(controller: slug, decoration: _dec('Slug (opcional)')),
                  TextField(controller: excerpt, decoration: _dec('Resumen'), maxLines: 2),
                  TextField(controller: body, decoration: _dec('Contenido'), maxLines: 6),
                  TextField(controller: category, decoration: _dec('Categoría')),
                  TextField(controller: author, decoration: _dec('Autor')),
                  TextField(controller: publishedAt, decoration: _dec('Fecha (AAAA-MM-DD)')),
                  TextField(controller: video, decoration: _dec('YouTube (opcional)')),
                  MediaPickerField(
                    api: widget.api,
                    label: 'Imagen de portada',
                    mediaId: coverId,
                    previewUrl: coverUrl,
                    onChanged: (id, url) => setDlg(() {
                      coverId = id;
                      coverUrl = url;
                    }),
                  ),
                  SwitchListTile(title: const Text('Publicada'), value: published, onChanged: (v) => setDlg(() => published = v)),
                  SwitchListTile(title: const Text('Destacada'), value: featured, onChanged: (v) => setDlg(() => featured = v)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final ytErr = YoutubeUtil.validate(video.text);
                if (ytErr != null) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ytErr)));
                  return;
                }
                Navigator.pop(context, true);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final payload = {
      'title': title.text.trim(),
      'slug': slug.text.trim().isEmpty ? null : slug.text.trim(),
      'excerpt': excerpt.text.trim(),
      'body': body.text.trim(),
      'category': category.text.trim(),
      'author': author.text.trim(),
      'published_at': publishedAt.text.trim(),
      'cover_media_id': coverId,
      'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
      'is_published': published,
      'featured': featured,
    };
    await widget.api.saveNews(payload, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(onPressed: () => _dialog(), icon: const Icon(Icons.add), label: const Text('Nueva noticia')),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (_, i) {
                final item = items[i] as Map;
                return ListTile(
                  title: Text(item['title'] as String? ?? ''),
                  subtitle: Text('${item['is_published'] == true ? 'Publicada' : 'Borrador'} · ${item['featured'] == true ? 'Destacada' : ''}'),
                  trailing: Wrap(
                    spacing: 4,
                    children: [
                      IconButton(icon: const Icon(Icons.edit), onPressed: () => _dialog(existing: item)),
                      IconButton(
                        icon: Icon(item['is_published'] == true ? Icons.visibility_off : Icons.visibility),
                        onPressed: () async {
                          await widget.api.newsAction(item['id'] as String, item['is_published'] == true ? 'unpublish' : 'publish');
                          await _load();
                        },
                      ),
                      IconButton(
                        icon: Icon(item['featured'] == true ? Icons.star : Icons.star_border),
                        onPressed: () async {
                          await widget.api.newsAction(item['id'] as String, item['featured'] == true ? 'unfeature' : 'feature');
                          await _load();
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// Eventos, avisos y demás módulos comparten el mismo patrón de lista + diálogo.
// Se mantienen en archivos compactos por módulo para facilitar mantenimiento.

class EventsCmsPage extends StatefulWidget {
  const EventsCmsPage({required this.api, super.key});
  final GestionApi api;
  @override
  State<EventsCmsPage> createState() => _EventsCmsPageState();
}

class _EventsCmsPageState extends State<EventsCmsPage> {
  List<dynamic> items = [];
  var loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    items = await widget.api.eventsList();
    if (mounted) setState(() => loading = false);
  }

  Future<void> _dialog({Map? existing}) async {
    final title = TextEditingController(text: existing?['title'] as String? ?? '');
    final description = TextEditingController(text: existing?['description'] as String? ?? '');
    final location = TextEditingController(text: existing?['location'] as String? ?? '');
    final starts = TextEditingController(text: existing?['starts_at'] as String? ?? '');
    final ends = TextEditingController(text: existing?['ends_at'] as String? ?? '');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    var featured = existing?['featured'] == true;
    String? mediaId = (existing?['media'] as Map?)?['id'] as String?;
    String? mediaUrl = (existing?['media'] as Map?)?['url'] as String?;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo evento' : 'Editar evento'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TextField(controller: title, decoration: _dec('Título')),
                  TextField(controller: description, decoration: _dec('Descripción'), maxLines: 4),
                  TextField(controller: location, decoration: _dec('Lugar')),
                  TextField(controller: starts, decoration: _dec('Inicio (ISO 8601)')),
                  TextField(controller: ends, decoration: _dec('Fin (opcional)')),
                  TextField(controller: video, decoration: _dec('YouTube (opcional)')),
                  MediaPickerField(api: widget.api, label: 'Imagen', mediaId: mediaId, previewUrl: mediaUrl, onChanged: (id, url) => setDlg(() { mediaId = id; mediaUrl = url; })),
                  SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
                  SwitchListTile(title: const Text('Destacado'), value: featured, onChanged: (v) => setDlg(() => featured = v)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(context, YoutubeUtil.validate(video.text) == null), child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await widget.api.saveEvent({
      'title': title.text.trim(),
      'description': description.text.trim(),
      'location': location.text.trim(),
      'starts_at': starts.text.trim(),
      'ends_at': ends.text.trim().isEmpty ? null : ends.text.trim(),
      'media_id': mediaId,
      'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
      'is_published': published,
      'featured': featured,
    }, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return _CmsScaffold(
      title: 'Eventos',
      onNew: () => _dialog(),
      child: _SimpleList(
        items: items,
        onEdit: (m) => _dialog(existing: m),
        onToggle: (m) async {
          await widget.api.eventAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
          await _load();
        },
      ),
    );
  }
}

class CouncilCmsPage extends StatefulWidget {
  const CouncilCmsPage({required this.api, super.key});
  final GestionApi api;
  @override
  State<CouncilCmsPage> createState() => _CouncilCmsPageState();
}

class _CouncilCmsPageState extends State<CouncilCmsPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  List<dynamic> members = [];
  Map<String, dynamic> settings = {};
  var loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    members = await widget.api.councilMembers();
    settings = await widget.api.councilSettings();
    if (mounted) setState(() => loading = false);
  }

  Future<void> _saveSettings() async {
    final president = TextEditingController(text: settings['president_name'] as String? ?? '');
    final schedule = TextEditingController(text: settings['session_schedule'] as String? ?? '');
    final info = TextEditingController(text: settings['supplementary_info'] as String? ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Configuración del Concejo'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: president, decoration: _dec('Presidente/a')),
              TextField(controller: schedule, decoration: _dec('Calendario de sesiones'), maxLines: 3),
              TextField(controller: info, decoration: _dec('Información institucional'), maxLines: 4),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.api.saveCouncilSettings({
      'president_name': president.text.trim(),
      'session_schedule': schedule.text.trim(),
      'supplementary_info': info.text.trim(),
    });
    await _load();
  }

  Future<void> _memberDialog({Map? existing}) async {
    final name = TextEditingController(text: existing?['name'] as String? ?? '');
    final role = TextEditingController(text: existing?['role'] as String? ?? '');
    final block = TextEditingController(text: existing?['block'] as String? ?? '');
    final commission = TextEditingController(text: existing?['commission'] as String? ?? '');
    final description = TextEditingController(text: existing?['description'] as String? ?? '');
    final order = TextEditingController(text: '${existing?['display_order'] ?? 0}');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    var active = existing?['is_active'] != false;
    String? photoId = (existing?['photo'] as Map?)?['id'] as String?;
    String? photoUrl = (existing?['photo'] as Map?)?['url'] as String?;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo concejal' : 'Editar concejal'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TextField(controller: name, decoration: _dec('Nombre')),
                  TextField(controller: role, decoration: _dec('Cargo')),
                  TextField(controller: block, decoration: _dec('Bancada / bloque')),
                  TextField(controller: commission, decoration: _dec('Comisión')),
                  TextField(controller: description, decoration: _dec('Descripción'), maxLines: 3),
                  TextField(controller: order, decoration: _dec('Orden')),
                  TextField(controller: video, decoration: _dec('YouTube (opcional)')),
                  MediaPickerField(api: widget.api, label: 'Foto', mediaId: photoId, previewUrl: photoUrl, onChanged: (id, url) => setDlg(() { photoId = id; photoUrl = url; })),
                  SwitchListTile(title: const Text('Activo'), value: active, onChanged: (v) => setDlg(() => active = v)),
                  SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(context, YoutubeUtil.validate(video.text) == null), child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await widget.api.saveCouncilMember({
      'name': name.text.trim(),
      'role': role.text.trim(),
      'block': block.text.trim(),
      'commission': commission.text.trim(),
      'description': description.text.trim(),
      'display_order': int.tryParse(order.text) ?? 0,
      'photo_media_id': photoId,
      'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
      'is_active': active,
      'is_published': published,
    }, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return Column(
      children: [
        TabBar(controller: _tabs, tabs: const [Tab(text: 'Miembros'), Tab(text: 'Configuración')]),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(onPressed: () => _memberDialog(), icon: const Icon(Icons.add), label: const Text('Nuevo concejal')),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: _SimpleList(
                        items: members,
                        onEdit: (m) => _memberDialog(existing: m),
                        onToggle: (m) async {
                          await widget.api.councilMemberAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
                          await _load();
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Presidente/a: ${settings['president_name'] ?? ''}'),
                    const SizedBox(height: 8),
                    Text(settings['session_schedule'] as String? ?? ''),
                    const SizedBox(height: 8),
                    Text(settings['supplementary_info'] as String? ?? ''),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _saveSettings, child: const Text('Editar configuración')),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }
}

class ContactInboxPage extends StatefulWidget {
  const ContactInboxPage({required this.api, super.key});
  final GestionApi api;
  @override
  State<ContactInboxPage> createState() => _ContactInboxPageState();
}

class _ContactInboxPageState extends State<ContactInboxPage> {
  List<dynamic> messages = [];
  var loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    messages = await widget.api.contactMessages();
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return ListView.separated(
      padding: const EdgeInsets.all(24),
      itemCount: messages.length,
      separatorBuilder: (_, __) => const Divider(),
      itemBuilder: (_, i) {
        final m = messages[i] as Map;
        return ListTile(
          title: Text(m['subject'] as String? ?? ''),
          subtitle: Text('${m['name']} · ${m['email']} · ${m['created_at']}'),
          onTap: () => showDialog(
            context: context,
            builder: (_) => AlertDialog(
              title: Text(m['subject'] as String? ?? 'Mensaje'),
              content: Text(m['message'] as String? ?? ''),
              actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
            ),
          ),
        );
      },
    );
  }
}

class SiteStatsCmsPage extends StatefulWidget {
  const SiteStatsCmsPage({required this.api, super.key});
  final GestionApi api;
  @override
  State<SiteStatsCmsPage> createState() => _SiteStatsCmsPageState();
}

class _SiteStatsCmsPageState extends State<SiteStatsCmsPage> {
  List<dynamic> items = [];
  var loading = true;
  Future<void> _load() async {
    setState(() => loading = true);
    items = await widget.api.siteStatsList();
    if (mounted) setState(() => loading = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _dialog({Map? existing}) async {
    final key = TextEditingController(text: existing?['key'] as String? ?? '');
    final label = TextEditingController(text: existing?['label'] as String? ?? '');
    final value = TextEditingController(text: existing?['value'] as String? ?? '');
    final unit = TextEditingController(text: existing?['unit'] as String? ?? '');
    final order = TextEditingController(text: '${existing?['display_order'] ?? 0}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Nuevo indicador' : 'Editar indicador'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: key, decoration: _dec('Clave (ej. communities)')),
            TextField(controller: label, decoration: _dec('Etiqueta')),
            TextField(controller: value, decoration: _dec('Valor')),
            TextField(controller: unit, decoration: _dec('Unidad')),
            TextField(controller: order, decoration: _dec('Orden')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.api.saveSiteStat({
      'stat_key': key.text.trim().isEmpty ? null : key.text.trim(),
      'label': label.text.trim(),
      'value': value.text.trim(),
      'unit': unit.text.trim(),
      'display_order': int.tryParse(order.text) ?? 0,
      'is_active': true,
    }, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return _CmsScaffold(title: 'Indicadores', onNew: () => _dialog(), child: _SimpleList(items: items, onEdit: (m) => _dialog(existing: m), onToggle: (m) async {
      await widget.api.siteStatAction(m['id'] as String, m['is_active'] == false ? 'activate' : 'deactivate');
      await _load();
    }));
  }
}

class EditorialLinksCmsPage extends StatefulWidget {
  const EditorialLinksCmsPage({required this.api, super.key});
  final GestionApi api;
  @override
  State<EditorialLinksCmsPage> createState() => _EditorialLinksCmsPageState();
}

class _EditorialLinksCmsPageState extends State<EditorialLinksCmsPage> {
  List<dynamic> items = [];
  var loading = true;
  Future<void> _load() async {
    setState(() => loading = true);
    items = await widget.api.editorialLinks();
    if (mounted) setState(() => loading = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _dialog({Map? existing}) async {
    final section = TextEditingController(text: existing?['section'] as String? ?? 'hero_shortcut');
    final label = TextEditingController(text: existing?['label'] as String? ?? '');
    final href = TextEditingController(text: existing?['href'] as String? ?? '');
    final description = TextEditingController(text: existing?['description'] as String? ?? '');
    final icon = TextEditingController(text: existing?['icon'] as String? ?? '');
    final order = TextEditingController(text: '${existing?['display_order'] ?? 0}');
    var published = existing?['is_published'] == true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo enlace' : 'Editar enlace'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: section, decoration: _dec('Sección (hero_shortcut, etc.)')),
              TextField(controller: label, decoration: _dec('Título')),
              TextField(controller: href, decoration: _dec('URL')),
              TextField(controller: description, decoration: _dec('Descripción')),
              TextField(controller: icon, decoration: _dec('Icono')),
              TextField(controller: order, decoration: _dec('Orden')),
              SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await widget.api.saveEditorialLink({
      'section': section.text.trim(),
      'label': label.text.trim(),
      'href': href.text.trim(),
      'description': description.text.trim(),
      'icon': icon.text.trim(),
      'display_order': int.tryParse(order.text) ?? 0,
      'is_published': published,
      'is_active': true,
    }, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return _CmsScaffold(title: 'Enlaces editoriales', onNew: () => _dialog(), child: _SimpleList(items: items, onEdit: (m) => _dialog(existing: m), onToggle: (m) async {
      await widget.api.editorialLinkAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
      await _load();
    }));
  }
}

// Re-export wrappers for main shell
Widget newsPage(GestionApi api) => NewsCmsPage(api: api);
Widget eventsPage(GestionApi api) => EventsCmsPage(api: api);
Widget councilPage(GestionApi api) => CouncilCmsPage(api: api);
Widget statsPage(GestionApi api) => SiteStatsCmsPage(api: api);
Widget linksPage(GestionApi api) => EditorialLinksCmsPage(api: api);
Widget contactInboxPage(GestionApi api) => ContactInboxPage(api: api);

// Avisos, galería, trámites, turismo y transparencia: delegamos al patrón de eventos
// mediante páginas ligeras (misma UX que EventsCmsPage).
Widget noticesPage(GestionApi api) => _GenericCmsPage(api: api, title: 'Avisos', loader: api.noticesList, saver: api.saveNotice, action: api.noticeAction);
Widget galleryPage(GestionApi api) => _GenericCmsPage(api: api, title: 'Galería', loader: api.galleryList, saver: api.saveGalleryItem, action: api.galleryAction);
Widget proceduresPage(GestionApi api) => _GenericCmsPage(api: api, title: 'Trámites', loader: api.proceduresList, saver: api.saveProcedure, action: api.procedureAction);
Widget tourismPage(GestionApi api) => _GenericCmsPage(api: api, title: 'Turismo', loader: api.tourismList, saver: api.saveTourism, action: api.tourismAction);
Widget transparencyPage(GestionApi api) => _GenericCmsPage(api: api, title: 'Transparencia', loader: api.transparencyList, saver: api.saveTransparency, action: api.transparencyAction);

class _CmsScaffold extends StatelessWidget {
  const _CmsScaffold({required this.title, required this.onNew, required this.child});
  final String title;
  final VoidCallback onNew;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(alignment: Alignment.centerLeft, child: FilledButton.icon(onPressed: onNew, icon: const Icon(Icons.add), label: Text('Nuevo – $title'))),
            const SizedBox(height: 12),
            Expanded(child: child),
          ],
        ),
      );
}

class _SimpleList extends StatelessWidget {
  const _SimpleList({required this.items, required this.onEdit, required this.onToggle});
  final List<dynamic> items;
  final void Function(Map) onEdit;
  final Future<void> Function(Map) onToggle;
  @override
  Widget build(BuildContext context) => ListView.separated(
        itemCount: items.length,
        separatorBuilder: (_, __) => const Divider(),
        itemBuilder: (_, i) {
          final m = items[i] as Map;
          return ListTile(
            title: Text(m['title'] as String? ?? m['name'] as String? ?? m['label'] as String? ?? ''),
            subtitle: Text(m['is_published'] == true ? 'Publicado' : 'Borrador'),
            trailing: Wrap(
              spacing: 4,
              children: [
                IconButton(icon: const Icon(Icons.edit), onPressed: () => onEdit(m)),
                IconButton(icon: const Icon(Icons.publish), onPressed: () => onToggle(m)),
              ],
            ),
          );
        },
      );
}

typedef _Loader = Future<List<dynamic>> Function();
typedef _Saver = Future<Map<String, dynamic>> Function(Map<String, dynamic> data, {String? id});
typedef _Action = Future<void> Function(String id, String action);

class _GenericCmsPage extends StatefulWidget {
  const _GenericCmsPage({required this.api, required this.title, required this.loader, required this.saver, required this.action});
  final GestionApi api;
  final String title;
  final _Loader loader;
  final _Saver saver;
  final _Action action;
  @override
  State<_GenericCmsPage> createState() => _GenericCmsPageState();
}

class _GenericCmsPageState extends State<_GenericCmsPage> {
  List<dynamic> items = [];
  var loading = true;
  Future<void> _load() async {
    setState(() => loading = true);
    items = await widget.loader();
    if (mounted) setState(() => loading = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _dialog({Map? existing}) async {
    final name = TextEditingController(text: existing?['title'] as String? ?? existing?['name'] as String? ?? '');
    final description = TextEditingController(text: existing?['description'] as String? ?? existing?['summary'] as String? ?? '');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
  String? mediaId = (existing?['media'] as Map?)?['id'] as String? ?? existing?['media_id'] as String?;
  String? mediaUrl = (existing?['media'] as Map?)?['url'] as String?;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(builder: (context, setDlg) => AlertDialog(
            title: Text('${widget.title}: ${existing == null ? 'Nuevo' : 'Editar'}'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(children: [
                  TextField(controller: name, decoration: _dec('Título / nombre')),
                  TextField(controller: description, decoration: _dec('Descripción'), maxLines: 4),
                  TextField(controller: video, decoration: _dec('YouTube (opcional)')),
                  MediaPickerField(api: widget.api, label: 'Imagen', mediaId: mediaId, previewUrl: mediaUrl, onChanged: (id, url) => setDlg(() { mediaId = id; mediaUrl = url; })),
                  SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
                ]),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(context, YoutubeUtil.validate(video.text) == null), child: const Text('Guardar')),
            ],
          )),
    );
    if (ok != true) return;
    final payload = <String, dynamic>{
      if (existing?.containsKey('name') == true || widget.title == 'Trámites' || widget.title == 'Turismo') 'name': name.text.trim(),
      'title': name.text.trim(),
      'description': description.text.trim(),
      'summary': description.text.trim(),
      'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
      'media_id': mediaId,
      'is_published': published,
    };
    if (widget.title == 'Galería' && mediaId != null) payload['media_id'] = mediaId;
    await widget.saver(payload, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return _CmsScaffold(
      title: widget.title,
      onNew: () => _dialog(),
      child: _SimpleList(items: items, onEdit: (m) => _dialog(existing: m), onToggle: (m) async {
        await widget.action(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
        await _load();
      }),
    );
  }
}