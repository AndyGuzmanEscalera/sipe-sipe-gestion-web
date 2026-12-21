import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:gestion_api/gestion_api.dart';

import 'package:sipe_sipe_gestion/core/datetime/la_paz_datetime.dart';
import 'package:sipe_sipe_gestion/shared/widgets/form/app_date_picker_field.dart';

import 'cms_common.dart';
import 'cms_form_helpers.dart';
import 'cms_save.dart';
import '../shared/widgets/form/app_icon_picker_field.dart';
import '../shared/widgets/form/editorial_icon_catalog.dart';
import 'media_picker_field.dart';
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
    var startDate = parseApiDateOnly(existing?['start_date'] as String?) ?? DateTime.now();
    DateTime? endDate = parseApiDateOnly(existing?['end_date'] as String?);
    final priority = TextEditingController(text: '${existing?['priority'] ?? 0}');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var published = existing?['is_published'] == true;
    String? coverId = (existing?['cover'] as Map?)?['id'] as String?;
    String? coverUrl = (existing?['cover'] as Map?)?['url'] as String?;
    final formKey = GlobalKey<FormState>();
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo aviso' : 'Editar aviso'),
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
                    TextFormField(controller: tag, decoration: cmsField('Tipo / etiqueta')),
                    TextFormField(controller: description, decoration: cmsField('Descripción'), maxLines: 4),
                    TextFormField(controller: link, decoration: cmsField('Enlace (opcional)')),
                    AppDatePickerField(
                      initialValue: startDate,
                      onChanged: (d) => setDlg(() => startDate = d ?? startDate),
                      label: 'Fecha inicio',
                      required: true,
                    ),
                    AppDatePickerField(
                      initialValue: endDate,
                      onChanged: (d) => setDlg(() => endDate = d),
                      label: 'Fecha fin (opcional)',
                      required: false,
                    ),
                    TextFormField(
                      controller: priority,
                      decoration: cmsField('Prioridad (mayor = más arriba)'),
                      keyboardType: TextInputType.number,
                    ),
                    TextFormField(controller: video, decoration: cmsField('YouTube (opcional)')),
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
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dlgContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      if (!_confirmYoutube(context, video.text)) return;
                      if (endDate != null && endDate!.isBefore(startDate)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('La fecha fin debe ser igual o posterior al inicio.')),
                        );
                        return;
                      }
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: existing == null ? 'Aviso creado.' : 'Aviso actualizado.',
                        action: () => widget.api.saveNotice({
                          'title': title.text.trim(),
                          'tag': tag.text.trim(),
                          'description': description.text.trim(),
                          'link_url': link.text.trim(),
                          'start_date': formatApiDateOnly(startDate),
                          'end_date': endDate == null ? null : formatApiDateOnly(endDate!),
                          'priority': int.tryParse(priority.text.trim()) ?? 0,
                          'cover_media_id': coverId,
                          'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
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

    final formKey = GlobalKey<FormState>();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo ítem' : 'Editar galería'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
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
                  TextFormField(
                    controller: title,
                    decoration: cmsField('Título'),
                    validator: (v) => cmsMaxLength(v, 500),
                  ),
                  cmsFieldGap,
                  TextFormField(
                    controller: caption,
                    decoration: cmsField('Pie de foto'),
                    maxLines: 2,
                    validator: (v) => cmsMaxLength(v, 2000),
                  ),
                  cmsFieldGap,
                  TextFormField(
                    controller: credit,
                    decoration: cmsField('Crédito'),
                    validator: (v) => cmsMaxLength(v, 300),
                  ),
                  cmsFieldGap,
                  TextFormField(
                    controller: order,
                    decoration: cmsField('Orden'),
                    keyboardType: TextInputType.number,
                    validator: cmsNonNegativeInt,
                  ),
                  cmsFieldGap,
                  TextFormField(controller: video, decoration: cmsField('YouTube (opcional)')),
                  cmsFieldGap,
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
                      if (!formKey.currentState!.validate()) return;
                      if (mediaId == null) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seleccione una imagen')));
                        return;
                      }
                      if (!_confirmYoutube(context, video.text)) return;
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: existing == null ? 'Ítem de galería creado.' : 'Galería actualizada.',
                        action: () => widget.api.saveGalleryItem({
                          'media_id': mediaId,
                          'title': title.text.trim(),
                          'caption': caption.text.trim(),
                          'credit': credit.text.trim(),
                          'display_order': int.tryParse(order.text) ?? 0,
                          'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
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
        onReorder: (sorted) async {
          await widget.api.reorderGallery(sorted.map((e) => e['id'] as String).toList());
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

    final formKey = GlobalKey<FormState>();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo trámite' : 'Editar trámite'),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  children: [
                  TextFormField(
                    controller: name,
                    decoration: cmsField('Nombre', required: true),
                    validator: (v) => cmsRequiredText(v, message: 'Indique el nombre del trámite.'),
                  ),
                  cmsFieldGap,
                  TextField(controller: description, decoration: cmsField('Descripción'), maxLines: 3),
                  TextField(controller: requirements, decoration: cmsField('Requisitos'), maxLines: 5),
                  TextField(controller: cost, decoration: cmsField('Costo')),
                  TextField(controller: hours, decoration: cmsField('Horario')),
                  TextField(controller: unit, decoration: cmsField('Unidad / oficina')),
                  TextFormField(
                    controller: duration,
                    decoration: cmsField('Días hábiles (opcional)'),
                    keyboardType: TextInputType.number,
                    validator: cmsOptionalNonNegativeInt,
                  ),
                  cmsFieldGap,
                  TextField(controller: links, decoration: cmsField('Enlaces (título|url por línea)'), maxLines: 3),
                  cmsFieldGap,
                  TextField(controller: documents, decoration: cmsField('Documentos (título|url por línea)'), maxLines: 3),
                  cmsFieldGap,
                  TextFormField(
                    controller: order,
                    decoration: cmsField('Orden'),
                    keyboardType: TextInputType.number,
                    validator: cmsNonNegativeInt,
                  ),
                  cmsFieldGap,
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
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dlgContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      if (!_confirmYoutube(context, video.text)) return;
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: existing == null ? 'Trámite creado.' : 'Trámite actualizado.',
                        action: () => widget.api.saveProcedure({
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
      title: 'Trámites',
      onNew: () => _dialog(),
      child: CmsSimpleList(
        items: items,
        onEdit: (m) => _dialog(existing: m),
        onToggle: (m) async {
          await widget.api.procedureAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
          await _load();
        },
        onReorder: (sorted) async {
          await widget.api.reorderProcedures(sorted.map((e) => e['id'] as String).toList());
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

    final formKey = GlobalKey<FormState>();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo lugar' : 'Editar turismo'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  children: [
                  TextFormField(
                    controller: name,
                    decoration: cmsField('Nombre', required: true),
                    validator: (v) => cmsRequiredText(v, message: 'Indique el nombre del lugar.'),
                  ),
                  cmsFieldGap,
                  TextFormField(controller: slug, decoration: cmsField('Slug (opcional)'), validator: (v) => cmsMaxLength(v, 200)),
                  cmsFieldGap,
                  TextFormField(controller: summary, decoration: cmsField('Descripción'), maxLines: 4, validator: (v) => cmsMaxLength(v, 10000)),
                  cmsFieldGap,
                  TextFormField(controller: location, decoration: cmsField('Ubicación'), validator: (v) => cmsMaxLength(v, 300)),
                  cmsFieldGap,
                  TextFormField(controller: distance, decoration: cmsField('Distancia (km, texto)'), validator: (v) => cmsMaxLength(v, 80)),
                  cmsFieldGap,
                  TextFormField(controller: extra, decoration: cmsField('Información adicional'), maxLines: 3, validator: (v) => cmsMaxLength(v, 5000)),
                  cmsFieldGap,
                  TextFormField(
                    controller: order,
                    decoration: cmsField('Orden (destacados primero)'),
                    keyboardType: TextInputType.number,
                    validator: cmsNonNegativeInt,
                  ),
                  cmsFieldGap,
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
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dlgContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      if (!_confirmYoutube(context, video.text)) return;
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: existing == null ? 'Lugar creado.' : 'Turismo actualizado.',
                        action: () => widget.api.saveTourism({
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
      title: 'Turismo',
      onNew: () => _dialog(),
      child: CmsSimpleList(
        items: items,
        onEdit: (m) => _dialog(existing: m),
        onToggle: (m) async {
          await widget.api.tourismAction(m['id'] as String, m['is_published'] == true ? 'unpublish' : 'publish');
          await _load();
        },
        onReorder: (sorted) async {
          await widget.api.reorderTourism(sorted.map((e) => e['id'] as String).toList());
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
    var iconId = normalizeEditorialIconId(existing?['icon'] as String?);
    final order = TextEditingController(text: '${existing?['display_order'] ?? 0}');
    final video = TextEditingController(text: existing?['video_url'] as String? ?? '');
    var itemType = (existing?['item_type'] as String?) ?? 'link';
    var published = existing?['is_published'] == true;
    String? mediaId = (existing?['media'] as Map?)?['id'] as String?;
    String? mediaUrl = (existing?['media'] as Map?)?['url'] as String?;

    final formKey = GlobalKey<FormState>();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dlgContext) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Nuevo ítem' : 'Editar transparencia'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  children: [
                  TextFormField(
                    controller: title,
                    decoration: cmsField('Título', required: true),
                    validator: (v) => cmsRequiredText(v, message: 'Indique el título.'),
                  ),
                  cmsFieldGap,
                  TextFormField(
                    controller: description,
                    decoration: cmsField('Descripción'),
                    maxLines: 3,
                    validator: (v) => cmsMaxLength(v, 5000),
                  ),
                  cmsFieldGap,
                  DropdownButtonFormField<String>(
                    value: _types.contains(itemType) ? itemType : 'link',
                    decoration: cmsField('Tipo'),
                    items: _types.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                    onChanged: (v) => setDlg(() => itemType = v ?? 'link'),
                  ),
                  cmsFieldGap,
                  TextFormField(
                    controller: url,
                    decoration: cmsField('URL'),
                    validator: (v) => cmsMaxLength(v, 500),
                  ),
                  cmsFieldGap,
                  AppIconPickerField(
                    initialValue: iconId,
                    onChanged: (v) => setDlg(() => iconId = v),
                    label: 'Icono en el sitio web',
                  ),
                  cmsFieldGap,
                  TextFormField(
                    controller: order,
                    decoration: cmsField('Orden'),
                    keyboardType: TextInputType.number,
                    validator: cmsNonNegativeInt,
                  ),
                  cmsFieldGap,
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
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dlgContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      if (!_confirmYoutube(context, video.text)) return;
                      setDlg(() => saving = true);
                      final ok = await runCmsSave(
                        context,
                        successMessage: existing == null ? 'Ítem creado.' : 'Transparencia actualizada.',
                        action: () => widget.api.saveTransparency({
                          'title': title.text.trim(),
                          'description': description.text.trim(),
                          'url': url.text.trim(),
                          'item_type': itemType,
                          'icon': iconId,
                          'display_order': int.tryParse(order.text) ?? 0,
                          'media_id': mediaId,
                          'video_url': video.text.trim().isEmpty ? null : video.text.trim(),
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
        onReorder: (sorted) async {
          await widget.api.reorderTransparency(sorted.map((e) => e['id'] as String).toList());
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