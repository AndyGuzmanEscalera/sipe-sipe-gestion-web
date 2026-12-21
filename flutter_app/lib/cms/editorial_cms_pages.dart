import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:gestion_api/gestion_api.dart';

import 'media_picker_field.dart';
import 'cms_common.dart';
import 'youtube_util.dart';

String _linksToText(dynamic links) {
  if (links is! List) return '';
  final lines = <String>[];
  for (final entry in links) {
    if (entry is! Map) continue;
    final label = (entry['label'] ?? entry['title'] ?? '').toString().trim();
    final url = (entry['url'] ?? entry['href'] ?? '').toString().trim();
    if (label.isNotEmpty && url.isNotEmpty) lines.add('$label|$url');
  }
  return lines.join('\n');
}

String _encodeLinkLines(String text) => jsonEncode(_parseLinkLines(text));

List<Map<String, String>> _parseLinkLines(String text) {
  final out = <Map<String, String>>[];
  for (final line in text.split('\n')) {
    final idx = line.indexOf('|');
    if (idx <= 0) continue;
    final label = line.substring(0, idx).trim();
    final url = line.substring(idx + 1).trim();
    if (label.isNotEmpty && url.isNotEmpty) out.add({'label': label, 'url': url});
  }
  return out;
}

bool _confirmYoutube(BuildContext context, String raw) {
  final err = YoutubeUtil.validate(raw);
  if (err != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    return false;
  }
  return true;
}

class NoticesCmsPage extends StatefulWidget {
  const NoticesCmsPage({required this.api, super.key});
  final GestionApi api;
  @override
  State<NoticesCmsPage> createState() => _NoticesCmsPageState();
}

class _NoticesCmsPageState extends State<NoticesCmsPage> {
  List<dynamic> items = [];
  var loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    items = await widget.api.noticesList();
    if (mounted) setState(() => loading = false);
  }

  Future<void> _dialog({Map? existing}) async {
    final title = TextEditingController(text: existing?['title'] as String? ?? '');
    final tag = TextEditingController(text: existing?['tag'] as String? ?? 'Aviso');
    final description = TextEditingController(text: existing?['description'] as String? ?? '');
    final link = TextEditingController(text: existing?['link_url'] as String? ?? '');
    final start = TextEditingController(text: existing?['start_date'] as String? ?? '');
    final end = TextEditingController(text: existing?['end_date'] as String? ?? '');
    final priority = TextEditingController(text: '${existing?['priority'] ?? 0}');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    String? coverId = (existing?['cover'] as Map?)?['id'] as String?;
    String? coverUrl = (existing?['cover'] as Map?)?['url'] as String?;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo aviso' : 'Editar aviso'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TextField(controller: title, decoration: cmsField('Título')),
                  TextField(controller: tag, decoration: cmsField('Tipo / etiqueta')),
                  TextField(controller: description, decoration: cmsField('Descripción'), maxLines: 4),
                  TextField(controller: link, decoration: cmsField('Enlace (opcional)')),
                  TextField(controller: start, decoration: cmsField('Fecha inicio (AAAA-MM-DD)')),
                  TextField(controller: end, decoration: cmsField('Fecha fin (opcional)')),
                  TextField(controller: priority, decoration: cmsField('Prioridad (mayor = más arriba)')),
                  TextField(controller: video, decoration: cmsField('YouTube (opcional)')),
                  MediaPickerField(
                    api: widget.api,
                    label: 'Imagen (opcional)',
                    mediaId: coverId,
                    previewUrl: coverUrl,
                    onChanged: (id, url) => setDlg(() {
                      coverId = id;
                      coverUrl = url;
                    }),
                  ),
                  SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (!_confirmYoutube(context, video.text)) return;
                Navigator.pop(context, true);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
  final startDate = start.text.trim().isEmpty ? DateTime.now().toIso8601String().substring(0, 10) : start.text.trim();
    await widget.api.saveNotice({
      'title': title.text.trim(),
      'tag': tag.text.trim(),
      'description': description.text.trim(),
      'link_url': link.text.trim(),
      'start_date': startDate,
      'end_date': end.text.trim().isEmpty ? null : end.text.trim(),
      'priority': int.tryParse(priority.text) ?? 0,
      'cover_media_id': coverId,
      'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
      'is_published': published,
    }, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return CmsScaffold(
      title: 'Avisos',
      onNew: () => _dialog(),
      child: ListView.separated(
        itemCount: items.length,
        separatorBuilder: (_, __) => const Divider(),
        itemBuilder: (_, i) {
          final m = items[i] as Map;
          return ListTile(
            title: Text(m['title'] as String? ?? ''),
            subtitle: Text('${m['tag']} · pri ${m['priority']} · ${m['is_published'] == true ? 'Publicado' : 'Borrador'}'),
            trailing: Wrap(
              spacing: 4,
              children: [
                IconButton(icon: const Icon(Icons.edit), onPressed: () => _dialog(existing: m)),
                IconButton(
                  icon: Icon(m['is_published'] == true ? Icons.visibility_off : Icons.visibility),
                  onPressed: () async {
                    await widget.api.noticeAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
                    await _load();
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await widget.api.noticeAction(m['id'] as String, 'delete');
                    await _load();
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class GalleryCmsPage extends StatefulWidget {
  const GalleryCmsPage({required this.api, super.key});
  final GestionApi api;
  @override
  State<GalleryCmsPage> createState() => _GalleryCmsPageState();
}

class _GalleryCmsPageState extends State<GalleryCmsPage> {
  List<dynamic> items = [];
  var loading = true;
  Future<void> _load() async {
    setState(() => loading = true);
    items = await widget.api.galleryList();
    if (mounted) setState(() => loading = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _dialog({Map? existing}) async {
    final title = TextEditingController(text: existing?['title'] as String? ?? '');
    final caption = TextEditingController(text: existing?['caption'] as String? ?? '');
    final credit = TextEditingController(text: existing?['credit'] as String? ?? '');
    final order = TextEditingController(text: '${existing?['display_order'] ?? 0}');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    String? mediaId = (existing?['media'] as Map?)?['id'] as String?;
    String? mediaUrl = (existing?['media'] as Map?)?['url'] as String?;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo ítem' : 'Editar galería'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                children: [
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
                  TextField(controller: title, decoration: cmsField('Título')),
                  TextField(controller: caption, decoration: cmsField('Pie de foto'), maxLines: 2),
                  TextField(controller: credit, decoration: cmsField('Crédito')),
                  TextField(controller: order, decoration: cmsField('Orden')),
                  TextField(controller: video, decoration: cmsField('YouTube (opcional)')),
                  SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (mediaId == null) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seleccione una imagen')));
                  return;
                }
                if (!_confirmYoutube(context, video.text)) return;
                Navigator.pop(context, true);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || mediaId == null) return;
    await widget.api.saveGalleryItem({
      'media_id': mediaId,
      'title': title.text.trim(),
      'caption': caption.text.trim(),
      'credit': credit.text.trim(),
      'display_order': int.tryParse(order.text) ?? 0,
      'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
      'is_published': published,
    }, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return CmsScaffold(
      title: 'Galería',
      onNew: () => _dialog(),
      child: CmsSimpleList(
        items: items,
        onEdit: (m) => _dialog(existing: m),
        onToggle: (m) async {
          await widget.api.galleryAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
          await _load();
        },
      ),
    );
  }
}

class ProceduresCmsPage extends StatefulWidget {
  const ProceduresCmsPage({required this.api, super.key});
  final GestionApi api;
  @override
  State<ProceduresCmsPage> createState() => _ProceduresCmsPageState();
}

class _ProceduresCmsPageState extends State<ProceduresCmsPage> {
  List<dynamic> items = [];
  var loading = true;
  Future<void> _load() async {
    setState(() => loading = true);
    items = await widget.api.proceduresList();
    if (mounted) setState(() => loading = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _dialog({Map? existing}) async {
    final name = TextEditingController(text: existing?['name'] as String? ?? '');
    final description = TextEditingController(text: existing?['description'] as String? ?? '');
    final requirements = TextEditingController(text: existing?['requirements'] as String? ?? '');
    final cost = TextEditingController(text: existing?['cost_label'] as String? ?? '');
    final hours = TextEditingController(text: existing?['hours_label'] as String? ?? '');
    final unit = TextEditingController(text: existing?['unit_name'] as String? ?? '');
    final duration = TextEditingController(text: existing?['duration_days']?.toString() ?? '');
    final links = TextEditingController(text: _linksToText(existing?['links']));
    final documents = TextEditingController(text: _linksToText(existing?['documents']));
    final order = TextEditingController(text: '${existing?['display_order'] ?? 0}');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    String? mediaId = (existing?['media'] as Map?)?['id'] as String?;
    String? mediaUrl = (existing?['media'] as Map?)?['url'] as String?;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo trámite' : 'Editar trámite'),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TextField(controller: name, decoration: cmsField('Nombre')),
                  TextField(controller: description, decoration: cmsField('Descripción'), maxLines: 3),
                  TextField(controller: requirements, decoration: cmsField('Requisitos'), maxLines: 5),
                  TextField(controller: cost, decoration: cmsField('Costo')),
                  TextField(controller: hours, decoration: cmsField('Horario')),
                  TextField(controller: unit, decoration: cmsField('Unidad / oficina')),
                  TextField(controller: duration, decoration: cmsField('Días hábiles (opcional)')),
                  TextField(controller: links, decoration: cmsField('Enlaces (título|url por línea)'), maxLines: 3),
                  TextField(controller: documents, decoration: cmsField('Documentos (título|url por línea)'), maxLines: 3),
                  TextField(controller: order, decoration: cmsField('Orden')),
                  TextField(controller: video, decoration: cmsField('YouTube (opcional)')),
                  MediaPickerField(
                    api: widget.api,
                    label: 'Imagen (opcional)',
                    mediaId: mediaId,
                    previewUrl: mediaUrl,
                    onChanged: (id, url) => setDlg(() {
                      mediaId = id;
                      mediaUrl = url;
                    }),
                  ),
                  SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (!_confirmYoutube(context, video.text)) return;
                Navigator.pop(context, true);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await widget.api.saveProcedure({
      'name': name.text.trim(),
      'description': description.text.trim(),
      'requirements': requirements.text.trim(),
      'cost_label': cost.text.trim(),
      'hours_label': hours.text.trim(),
      'unit_name': unit.text.trim(),
      'duration_days': int.tryParse(duration.text),
      'links_json': _encodeLinkLines(links.text),
      'documents_json': _encodeLinkLines(documents.text),
      'display_order': int.tryParse(order.text) ?? 0,
      'media_id': mediaId,
      'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
      'is_published': published,
    }, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return CmsScaffold(
      title: 'Trámites',
      onNew: () => _dialog(),
      child: CmsSimpleList(
        items: items,
        onEdit: (m) => _dialog(existing: m),
        onToggle: (m) async {
          await widget.api.procedureAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
          await _load();
        },
      ),
    );
  }
}

class TourismCmsPage extends StatefulWidget {
  const TourismCmsPage({required this.api, super.key});
  final GestionApi api;
  @override
  State<TourismCmsPage> createState() => _TourismCmsPageState();
}

class _TourismCmsPageState extends State<TourismCmsPage> {
  List<dynamic> items = [];
  var loading = true;
  Future<void> _load() async {
    setState(() => loading = true);
    items = await widget.api.tourismList();
    if (mounted) setState(() => loading = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _dialog({Map? existing}) async {
    final name = TextEditingController(text: existing?['name'] as String? ?? '');
    final slug = TextEditingController(text: existing?['slug'] as String? ?? '');
    final summary = TextEditingController(text: existing?['summary'] as String? ?? '');
    final location = TextEditingController(text: existing?['location_label'] as String? ?? '');
    final distance = TextEditingController(text: existing?['distance_km'] as String? ?? '');
    final extra = TextEditingController(text: existing?['extra_info'] as String? ?? '');
    final order = TextEditingController(text: '${existing?['display_order'] ?? 0}');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    String? mediaId = (existing?['media'] as Map?)?['id'] as String?;
    String? mediaUrl = (existing?['media'] as Map?)?['url'] as String?;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo lugar' : 'Editar turismo'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TextField(controller: name, decoration: cmsField('Nombre')),
                  TextField(controller: slug, decoration: cmsField('Slug (opcional)')),
                  TextField(controller: summary, decoration: cmsField('Descripción'), maxLines: 4),
                  TextField(controller: location, decoration: cmsField('Ubicación')),
                  TextField(controller: distance, decoration: cmsField('Distancia (km, texto)')),
                  TextField(controller: extra, decoration: cmsField('Información adicional'), maxLines: 3),
                  TextField(controller: order, decoration: cmsField('Orden (destacados primero)')),
                  TextField(controller: video, decoration: cmsField('YouTube (opcional)')),
                  MediaPickerField(
                    api: widget.api,
                    label: 'Imagen principal',
                    mediaId: mediaId,
                    previewUrl: mediaUrl,
                    onChanged: (id, url) => setDlg(() {
                      mediaId = id;
                      mediaUrl = url;
                    }),
                  ),
                  SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (!_confirmYoutube(context, video.text)) return;
                Navigator.pop(context, true);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await widget.api.saveTourism({
      'name': name.text.trim(),
      'slug': slug.text.trim().isEmpty ? null : slug.text.trim(),
      'summary': summary.text.trim(),
      'location_label': location.text.trim(),
      'distance_km': distance.text.trim().isEmpty ? null : distance.text.trim(),
      'extra_info': extra.text.trim(),
      'display_order': int.tryParse(order.text) ?? 0,
      'media_id': mediaId,
      'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
      'is_published': published,
    }, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return CmsScaffold(
      title: 'Turismo',
      onNew: () => _dialog(),
      child: CmsSimpleList(
        items: items,
        onEdit: (m) => _dialog(existing: m),
        onToggle: (m) async {
          await widget.api.tourismAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
          await _load();
        },
      ),
    );
  }
}

class TransparencyCmsPage extends StatefulWidget {
  const TransparencyCmsPage({required this.api, super.key});
  final GestionApi api;
  @override
  State<TransparencyCmsPage> createState() => _TransparencyCmsPageState();
}

class _TransparencyCmsPageState extends State<TransparencyCmsPage> {
  List<dynamic> items = [];
  var loading = true;
  static const _types = ['link', 'document', 'page'];

  Future<void> _load() async {
    setState(() => loading = true);
    items = await widget.api.transparencyList();
    if (mounted) setState(() => loading = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _dialog({Map? existing}) async {
    final title = TextEditingController(text: existing?['title'] as String? ?? '');
    final description = TextEditingController(text: existing?['description'] as String? ?? '');
    final url = TextEditingController(text: existing?['url'] as String? ?? '');
    final icon = TextEditingController(text: existing?['icon'] as String? ?? 'document');
    final order = TextEditingController(text: '${existing?['display_order'] ?? 0}');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var itemType = (existing?['item_type'] as String?) ?? 'link';
    var published = existing?['is_published'] == true;
    String? mediaId = (existing?['media'] as Map?)?['id'] as String?;
    String? mediaUrl = (existing?['media'] as Map?)?['url'] as String?;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo ítem' : 'Editar transparencia'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TextField(controller: title, decoration: cmsField('Título')),
                  TextField(controller: description, decoration: cmsField('Descripción'), maxLines: 3),
                  DropdownButtonFormField<String>(
                    value: _types.contains(itemType) ? itemType : 'link',
                    decoration: cmsField('Tipo'),
                    items: _types.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                    onChanged: (v) => setDlg(() => itemType = v ?? 'link'),
                  ),
                  TextField(controller: url, decoration: cmsField('URL')),
                  TextField(controller: icon, decoration: cmsField('Icono')),
                  TextField(controller: order, decoration: cmsField('Orden')),
                  TextField(controller: video, decoration: cmsField('YouTube (opcional)')),
                  MediaPickerField(
                    api: widget.api,
                    label: 'Documento / imagen',
                    mediaId: mediaId,
                    previewUrl: mediaUrl,
                    onChanged: (id, u) => setDlg(() {
                      mediaId = id;
                      mediaUrl = u;
                    }),
                  ),
                  SwitchListTile(title: const Text('Publicado'), value: published, onChanged: (v) => setDlg(() => published = v)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (!_confirmYoutube(context, video.text)) return;
                Navigator.pop(context, true);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await widget.api.saveTransparency({
      'title': title.text.trim(),
      'description': description.text.trim(),
      'url': url.text.trim(),
      'item_type': itemType,
      'icon': icon.text.trim(),
      'display_order': int.tryParse(order.text) ?? 0,
      'media_id': mediaId,
      'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
      'is_published': published,
    }, id: existing?['id'] as String?);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return CmsScaffold(
      title: 'Transparencia',
      onNew: () => _dialog(),
      child: CmsSimpleList(
        items: items,
        onEdit: (m) => _dialog(existing: m),
        onToggle: (m) async {
          await widget.api.transparencyAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
          await _load();
        },
      ),
    );
  }
}

Widget noticesPage(GestionApi api) => NoticesCmsPage(api: api);
Widget galleryPage(GestionApi api) => GalleryCmsPage(api: api);
Widget proceduresPage(GestionApi api) => ProceduresCmsPage(api: api);
Widget tourismPage(GestionApi api) => TourismCmsPage(api: api);
Widget transparencyPage(GestionApi api) => TransparencyCmsPage(api: api);