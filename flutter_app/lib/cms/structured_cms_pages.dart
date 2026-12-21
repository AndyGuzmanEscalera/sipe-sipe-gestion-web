import 'package:flutter/material.dart';
import 'package:gestion_api/gestion_api.dart';

import 'package:sipe_sipe_gestion/core/cms_display_order.dart';
import 'package:sipe_sipe_gestion/core/datetime/la_paz_datetime.dart';

import 'council_roles.dart' show councilRolePresets, correspondenceQueryHref;
import 'cms_common.dart';
import 'cms_form_helpers.dart';
import 'cms_save.dart';
import 'media_picker_field.dart';
import 'youtube_util.dart';
import '../shared/widgets/form/app_date_picker_field.dart';
import '../shared/widgets/form/app_datetime_picker_field.dart';
import '../shared/widgets/form/app_icon_picker_field.dart';
import '../shared/widgets/form/editorial_icon_catalog.dart';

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
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    var featured = existing?['featured'] == true;
    var publishedDate = parseApiDateOnly(existing?['published_at'] as String?) ?? DateTime.now();
    String? coverId = (existing?['cover'] as Map?)?['id'] as String?;
    String? coverUrl = (existing?['cover'] as Map?)?['url'] as String?;
    final formKey = GlobalKey<FormState>();
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nueva noticia' : 'Editar noticia'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: title,
                      decoration: cmsField('Título', required: true),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Indique el título.' : null,
                    ),
                    cmsFieldGap,
                    TextFormField(controller: slug, decoration: cmsField('Slug (opcional)')),
                    TextFormField(controller: excerpt, decoration: cmsField('Resumen'), maxLines: 2),
                    TextFormField(controller: body, decoration: cmsField('Contenido'), maxLines: 6),
                    TextFormField(controller: category, decoration: cmsField('Categoría')),
                    TextFormField(controller: author, decoration: cmsField('Autor')),
                    AppDatePickerField(
                      initialValue: publishedDate,
                      onChanged: (d) => setDlg(() => publishedDate = d ?? publishedDate),
                      label: 'Fecha de publicación',
                      required: true,
                    ),
                    TextFormField(controller: video, decoration: cmsField('YouTube (opcional)')),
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
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dlgContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      final ytErr = YoutubeUtil.validate(video.text);
                      if (ytErr != null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ytErr)));
                        return;
                      }
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: existing == null ? 'Noticia creada.' : 'Noticia actualizada.',
                        action: () => widget.api.saveNews({
                          'title': title.text.trim(),
                          'slug': slug.text.trim().isEmpty ? null : slug.text.trim(),
                          'excerpt': excerpt.text.trim(),
                          'body': body.text.trim(),
                          'category': category.text.trim(),
                          'author': author.text.trim(),
                          'published_at': formatApiDateOnly(publishedDate),
                          'cover_media_id': coverId,
                          'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
                          'is_published': published,
                          'featured': featured,
                        }, id: existing?['id'] as String?),
                      );
                      if (ok && dlgContext.mounted) {
                        Navigator.pop(dlgContext);
                        await _load();
                      } else if (context.mounted) {
                        setDlg(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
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
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    var featured = existing?['featured'] == true;
    var starts = LaPazDateTime.fromApi(existing?['starts_at'] as String?) ?? LaPazDateTime(DateTime.now(), 9, 0);
    LaPazDateTime? ends = LaPazDateTime.fromApi(existing?['ends_at'] as String?);
    String? mediaId = (existing?['media'] as Map?)?['id'] as String?;
    String? mediaUrl = (existing?['media'] as Map?)?['url'] as String?;
    final formKey = GlobalKey<FormState>();
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo evento' : 'Editar evento'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: title,
                      decoration: cmsField('Título', required: true),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Indique el título.' : null,
                    ),
                    cmsFieldGap,
                    TextFormField(controller: description, decoration: cmsField('Descripción'), maxLines: 4),
                    cmsFieldGap,
                    TextFormField(controller: location, decoration: cmsField('Lugar')),
                    cmsFieldGap,
                    AppDateTimePickerField(
                      initialValue: starts,
                      onChanged: (v) => setDlg(() => starts = v ?? starts),
                      dateLabel: 'Fecha de inicio',
                      required: true,
                    ),
                    AppDateTimePickerField(
                      initialValue: ends,
                      onChanged: (v) => setDlg(() => ends = v),
                      dateLabel: 'Fecha de fin (opcional)',
                      required: false,
                      allowClear: true,
                    ),
                    cmsFieldGap,
                    TextFormField(controller: video, decoration: cmsField('YouTube (opcional)')),
                    cmsFieldGap,
                    MediaPickerField(
                      api: widget.api,
                      label: 'Imagen',
                      mediaId: mediaId,
                      previewUrl: mediaUrl,
                      onChanged: (id, url) => setDlg(() {
                        mediaId = id;
                        mediaUrl = url;
                      }),
                    ),
                    SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
                    SwitchListTile(title: const Text('Destacado'), value: featured, onChanged: (v) => setDlg(() => featured = v)),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dlgContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      if (YoutubeUtil.validate(video.text) != null) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('URL de YouTube inválida.')));
                        return;
                      }
                      final endValue = ends;
                      if (endValue != null) {
                        final startDt = DateTime(starts.date.year, starts.date.month, starts.date.day, starts.hour, starts.minute);
                        final endDt = DateTime(endValue.date.year, endValue.date.month, endValue.date.day, endValue.hour, endValue.minute);
                        if (endDt.isBefore(startDt)) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('La fecha de fin debe ser posterior al inicio.')),
                          );
                          return;
                        }
                      }
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: existing == null ? 'Evento creado.' : 'Evento actualizado.',
                        action: () => widget.api.saveEvent({
                          'title': title.text.trim(),
                          'description': description.text.trim(),
                          'location': location.text.trim(),
                          'starts_at': starts.toApi(),
                          'ends_at': ends?.toApi(),
                          'media_id': mediaId,
                          'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
                          'is_published': published,
                          'featured': featured,
                        }, id: existing?['id'] as String?),
                      );
                      if (ok && dlgContext.mounted) {
                        Navigator.pop(dlgContext);
                        await _load();
                      } else if (context.mounted) {
                        setDlg(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return CmsScaffold(
      title: 'Eventos',
      onNew: () => _dialog(),
      child: CmsSimpleList(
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
    final schedule = TextEditingController(text: settings['session_schedule'] as String? ?? '');
    final info = TextEditingController(text: settings['supplementary_info'] as String? ?? '');
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: const Text('Configuración del Concejo'),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'La presidencia, vicepresidencia y secretaría se definen en el cargo de cada miembro publicado.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                cmsFieldGap,
                TextField(controller: schedule, decoration: cmsField('Calendario de sesiones'), maxLines: 3),
                cmsFieldGap,
                TextField(controller: info, decoration: cmsField('Información institucional'), maxLines: 4),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dlgContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: 'Configuración guardada.',
                        action: () => widget.api.saveCouncilSettings({
                          'president_name': settings['president_name'] ?? '',
                          'session_schedule': schedule.text.trim(),
                          'supplementary_info': info.text.trim(),
                        }),
                      );
                      if (ok && dlgContext.mounted) {
                        Navigator.pop(dlgContext);
                        await _load();
                      } else if (context.mounted) {
                        setDlg(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _memberDialog({Map? existing}) async {
    final name = TextEditingController(text: existing?['name'] as String? ?? '');
    final role = TextEditingController(text: existing?['role'] as String? ?? 'Concejal/a');
    var rolePreset = councilRolePresets.contains(role.text) ? role.text : councilRolePresets.last;
    final block = TextEditingController(text: existing?['block'] as String? ?? '');
    final commission = TextEditingController(text: existing?['commission'] as String? ?? '');
    final description = TextEditingController(text: existing?['description'] as String? ?? '');
    final order = TextEditingController(text: '${existing?['display_order'] ?? 0}');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    var active = existing?['is_active'] != false;
    String? photoId = (existing?['photo'] as Map?)?['id'] as String?;
    String? photoUrl = (existing?['photo'] as Map?)?['url'] as String?;
    final memberFormKey = GlobalKey<FormState>();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo concejal' : 'Editar concejal'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: memberFormKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: name,
                      decoration: cmsField('Nombre completo', required: true),
                      validator: (v) => cmsRequiredText(v, message: 'Indique el nombre.'),
                    ),
                    cmsFieldGap,
                    DropdownButtonFormField<String>(
                      value: rolePreset,
                      decoration: cmsField('Cargo institucional', required: true),
                      items: councilRolePresets
                          .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                          .toList(),
                      onChanged: (v) => setDlg(() {
                        rolePreset = v ?? rolePreset;
                        role.text = v ?? role.text;
                      }),
                    ),
                    cmsFieldGap,
                    TextFormField(
                      controller: role,
                      decoration: cmsField('Texto del cargo (visible en web)', required: true),
                      validator: (v) => cmsRequiredText(v, message: 'Indique el cargo.'),
                    ),
                    cmsFieldGap,
                    TextFormField(controller: block, decoration: cmsField('Bancada / bloque')),
                    cmsFieldGap,
                    TextFormField(controller: commission, decoration: cmsField('Comisión')),
                    cmsFieldGap,
                    TextFormField(controller: description, decoration: cmsField('Descripción'), maxLines: 3),
                    cmsFieldGap,
                    TextFormField(
                      controller: order,
                      decoration: cmsField('Orden'),
                      keyboardType: TextInputType.number,
                      validator: cmsNonNegativeInt,
                    ),
                    cmsFieldGap,
                  TextField(controller: video, decoration: cmsField('YouTube (opcional)')),
                  MediaPickerField(api: widget.api, label: 'Foto', mediaId: photoId, previewUrl: photoUrl, onChanged: (id, url) => setDlg(() { photoId = id; photoUrl = url; })),
                  SwitchListTile(title: const Text('Activo'), value: active, onChanged: (v) => setDlg(() => active = v)),
                    SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dlgContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!memberFormKey.currentState!.validate()) return;
                      final ytErr = YoutubeUtil.validate(video.text);
                      if (ytErr != null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ytErr)));
                        return;
                      }
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: existing == null ? 'Concejal creado.' : 'Concejal actualizado.',
                        action: () => widget.api.saveCouncilMember({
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
                        }, id: existing?['id'] as String?),
                      );
                      if (ok && dlgContext.mounted) {
                        Navigator.pop(dlgContext);
                        await _load();
                      } else if (context.mounted) {
                        setDlg(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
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
                      child: CmsSimpleList(
                        items: members,
                        onEdit: (m) => _memberDialog(existing: m),
                        onToggle: (m) async {
                          await widget.api.councilMemberAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
                          await _load();
                        },
                        onReorder: (sorted) async {
                          await widget.api.reorderCouncilMembers(sorted.map((e) => e['id'] as String).toList());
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

  Future<void> _openDetail(Map m) async {
    if (m['is_read'] != true) {
      await widget.api.markContactRead(m['id'] as String);
      m['is_read'] = true;
      if (mounted) setState(() {});
    }
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(m['subject'] as String? ?? 'Mensaje'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('De: ${m['name']} <${m['email']}>'),
              Text('Fecha: ${m['created_at']}'),
              const SizedBox(height: 12),
              Text(m['message'] as String? ?? ''),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
      ),
    );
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
        final read = m['is_read'] == true;
        return ListTile(
          leading: Icon(read ? Icons.mark_email_read_outlined : Icons.mark_email_unread_outlined),
          title: Text(m['subject'] as String? ?? '', style: TextStyle(fontWeight: read ? FontWeight.normal : FontWeight.bold)),
          subtitle: Text('${m['name']} · ${m['email']} · ${m['created_at']}'),
          onTap: () => _openDetail(m),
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
    var active = existing?['is_active'] != false;
    final formKey = GlobalKey<FormState>();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo indicador' : 'Editar indicador'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: key,
                    decoration: cmsField('Clave (ej. communities)'),
                    validator: (v) => cmsMaxLength(v, 80),
                  ),
                  cmsFieldGap,
                  TextFormField(
                    controller: label,
                    decoration: cmsField('Etiqueta', required: true),
                    validator: (v) => cmsRequiredText(v, message: 'Indique la etiqueta.'),
                  ),
                  cmsFieldGap,
                  TextFormField(
                    controller: value,
                    decoration: cmsField('Valor', required: true),
                    validator: (v) => cmsRequiredText(v, message: 'Indique el valor.'),
                  ),
                  cmsFieldGap,
                  TextFormField(
                    controller: unit,
                    decoration: cmsField('Unidad'),
                    validator: (v) => cmsMaxLength(v, 80),
                  ),
                  cmsFieldGap,
                  TextFormField(
                    controller: order,
                    decoration: cmsField('Orden'),
                    keyboardType: TextInputType.number,
                    validator: cmsNonNegativeInt,
                  ),
                  cmsFieldGap,
                  SwitchListTile(title: const Text('Activo'), value: active, onChanged: (v) => setDlg(() => active = v)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dlgContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: existing == null ? 'Indicador creado.' : 'Indicador actualizado.',
                        action: () => widget.api.saveSiteStat({
                          'stat_key': key.text.trim().isEmpty ? null : key.text.trim(),
                          'label': label.text.trim(),
                          'value': value.text.trim(),
                          'unit': unit.text.trim(),
                          'display_order': int.tryParse(order.text) ?? 0,
                          'is_active': active,
                        }, id: existing?['id'] as String?),
                      );
                      if (ok && dlgContext.mounted) {
                        Navigator.pop(dlgContext);
                        await _load();
                      } else if (context.mounted) {
                        setDlg(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return CmsScaffold(
      title: 'Indicadores',
      onNew: () => _dialog(),
      child: CmsSimpleList(
        items: items,
        onEdit: (m) => _dialog(existing: m),
        onToggle: (m) async {
          await widget.api.siteStatAction(m['id'] as String, m['is_active'] == false ? 'activate' : 'deactivate');
          await _load();
        },
        onReorder: (sorted) async {
          await widget.api.reorderSiteStats(sorted.map((e) => e['id'] as String).toList());
          await _load();
        },
        subtitleFor: (m) =>
            '${displayOrderLabel(m['display_order'])} · ${m['is_active'] == true ? 'Activo' : 'Inactivo'}',
      ),
    );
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

  static const _sections = [
    'hero_shortcut',
    'correspondence_query',
    'services',
    'topbar',
    'transparency',
    'external',
  ];

  static String _sectionLabel(String s) => switch (s) {
        'hero_shortcut' => 'Acceso rápido (inicio)',
        'correspondence_query' => 'Consulta hoja de ruta',
        'services' => 'Servicios',
        'topbar' => 'Barra superior',
        'transparency' => 'Transparencia',
        'external' => 'Externo',
        _ => s,
      };

  static bool _externalSection(String s) =>
      s == 'external' || s == 'correspondence_query' || s == 'services';

  Future<void> _dialog({Map? existing}) async {
    var section = (existing?['section'] as String?) ?? 'hero_shortcut';
    if (!_sections.contains(section)) section = 'hero_shortcut';
    final label = TextEditingController(text: existing?['label'] as String? ?? '');
    final href = TextEditingController(text: existing?['href'] as String? ?? '');
    final description = TextEditingController(text: existing?['description'] as String? ?? '');
    var iconId = normalizeEditorialIconId(existing?['icon'] as String?);
    var usesCorrespondenceShortcut =
        (existing?['href'] as String?)?.trim() == correspondenceQueryHref;
    final order = TextEditingController(text: '${existing?['display_order'] ?? _itemsInSection(section).length}');
    var published = existing?['is_published'] == true;
    var openNewTab = existing?['open_in_new_tab'] == true || (existing == null && section == 'correspondence_query');
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo enlace' : 'Editar enlace'),
          content: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: section,
                decoration: cmsField('Sección / grupo'),
                items: _sections
                    .map((s) => DropdownMenuItem(value: s, child: Text(_sectionLabel(s))))
                    .toList(),
                onChanged: (v) => setDlg(() {
                  section = v ?? section;
                  if (_externalSection(section)) openNewTab = true;
                }),
              ),
              TextField(controller: label, decoration: cmsField('Título', required: true)),
              if (section == 'correspondence_query')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Aquí se configura la URL HTTPS única de consulta. Trámites y pie de página usan este registro.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (section == 'hero_shortcut') ...[
                cmsFieldGap,
                SwitchListTile(
                  title: const Text('Mostrar consulta de hoja de ruta'),
                  subtitle: const Text(
                    'La URL se toma de la sección «Consulta hoja de ruta». Aquí solo define posición, título e icono en el inicio.',
                  ),
                  value: usesCorrespondenceShortcut,
                  onChanged: (v) => setDlg(() {
                    usesCorrespondenceShortcut = v;
                    if (v) {
                      href.text = correspondenceQueryHref;
                      openNewTab = true;
                      if (label.text.trim().isEmpty) label.text = 'Consultar hoja de ruta';
                      iconId = normalizeEditorialIconId('route');
                    }
                  }),
                ),
              ],
              if (!usesCorrespondenceShortcut) ...[
                cmsFieldGap,
                TextField(
                  controller: href,
                  decoration: cmsField(_externalSection(section) ? 'URL (https://…)' : 'URL o ruta interna', required: true),
                ),
              ],
              cmsFieldGap,
              TextField(controller: description, decoration: cmsField('Descripción')),
              cmsFieldGap,
              AppIconPickerField(
                initialValue: iconId,
                onChanged: (v) => setDlg(() => iconId = v),
                label: 'Icono',
                helperText: 'Visible en accesos rápidos y otras secciones del sitio.',
              ),
              cmsFieldGap,
              TextField(
                controller: order,
                decoration: cmsField('Orden', helper: 'Use flechas en el listado para reordenar sin calcular manualmente.'),
                keyboardType: TextInputType.number,
              ),
              SwitchListTile(
                title: const Text('Abrir en nueva pestaña'),
                value: openNewTab,
                onChanged: (v) => setDlg(() => openNewTab = v),
              ),
              SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
            ],
          ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dlgContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final resolvedHref =
                          usesCorrespondenceShortcut ? correspondenceQueryHref : href.text.trim();
                      if (label.text.trim().isEmpty || resolvedHref.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Indique título y destino.')));
                        return;
                      }
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: existing == null ? 'Enlace creado.' : 'Enlace actualizado.',
                        action: () => widget.api.saveEditorialLink({
                          'section': section,
                          'label': label.text.trim(),
                          'href': resolvedHref,
                          'description': description.text.trim(),
                          'icon': iconId,
                          'display_order': int.tryParse(order.text) ?? 0,
                          'open_in_new_tab': openNewTab,
                          'is_published': published,
                          'is_active': true,
                        }, id: existing?['id'] as String?),
                      );
                      if (ok && dlgContext.mounted) {
                        Navigator.pop(dlgContext);
                        await _load();
                      } else if (context.mounted) {
                        setDlg(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  List<Map> _itemsInSection(String section) =>
      items.map((e) => Map<String, dynamic>.from(e as Map)).where((m) => (m['section'] as String?) == section).toList();

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
  return CmsScaffold(
      title: 'Enlaces editoriales',
      onNew: () => _dialog(),
      child: ListView(
        children: [
          for (final section in _sections) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Text(_sectionLabel(section), style: Theme.of(context).textTheme.titleSmall),
            ),
            if (_itemsInSection(section).isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No hay enlaces en esta sección.'),
              )
            else
              CmsSimpleList(
                shrinkWrap: true,
                items: _itemsInSection(section),
                onEdit: (m) => _dialog(existing: m),
                onToggle: (m) async {
                  await widget.api.editorialLinkAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
                  await _load();
                },
                onReorder: (sorted) async {
                  await widget.api.reorderEditorialLinks(section, sorted.map((e) => e['id'] as String).toList());
                  await _load();
                },
                subtitleFor: (m) =>
                    '${m['is_published'] == true ? 'Publicado' : 'Borrador'} · ${displayOrderLabel(m['display_order'])}',
              ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

// Re-export wrappers for main shell
Widget newsPage(GestionApi api) => NewsCmsPage(api: api);
Widget eventsPage(GestionApi api) => EventsCmsPage(api: api);
Widget councilPage(GestionApi api) => CouncilCmsPage(api: api);
Widget statsPage(GestionApi api) => SiteStatsCmsPage(api: api);
Widget linksPage(GestionApi api) => EditorialLinksCmsPage(api: api);
Widget contactInboxPage(GestionApi api) => ContactInboxPage(api: api);