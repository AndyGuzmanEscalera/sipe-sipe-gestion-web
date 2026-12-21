import 'package:flutter/material.dart';
import 'package:gestion_api/gestion_api.dart';

typedef Loader = Future<List<dynamic>> Function(GestionApi api);
typedef Saver = Future<void> Function(GestionApi api, Map<String, dynamic> item);
typedef ActionFn = Future<void> Function(GestionApi api, String id, String action);

class CmsJsonListPage extends StatefulWidget {
  const CmsJsonListPage({
    required this.title,
    required this.api,
    required this.load,
    required this.fields,
    this.onSave,
    this.publishActions = true,
    super.key,
  });

  final String title;
  final GestionApi api;
  final Loader load;
  final List<String> fields;
  final Saver? onSave;
  final bool publishActions;

  @override
  State<CmsJsonListPage> createState() => _CmsJsonListPageState();
}

class _CmsJsonListPageState extends State<CmsJsonListPage> {
  List<dynamic> items = [];
  var loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      items = await widget.load(widget.api);
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _dialog({Map? existing}) async {
    if (widget.onSave == null) return;
    final controllers = {
      for (final f in widget.fields) f: TextEditingController(text: '${existing?[f] ?? ''}')
    };
  final published = existing?['is_published'] == true;
    var publish = published;
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Crear' : 'Editar'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...widget.fields.map((f) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: controllers[f],
                        decoration: InputDecoration(labelText: f),
                        maxLines: f.contains('body') || f.contains('description') ? 4 : 1,
                      ),
                    )),
                if (widget.publishActions)
                  SwitchListTile(
                    value: publish,
                    onChanged: (v) => setDlg(() => publish = v),
                    title: const Text('Publicado'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () async {
                final data = <String, dynamic>{
                  for (final f in widget.fields) f: controllers[f]!.text.trim(),
                };
                data['is_published'] = publish;
                if (existing != null) data['id'] = existing['id'];
                await widget.onSave!(widget.api, data);
                if (context.mounted) Navigator.pop(context);
                await _reload();
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    for (final c in controllers.values) {
      c.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) return Center(child: Text(error!));
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Text(widget.title, style: Theme.of(context).textTheme.headlineSmall),
            const Spacer(),
            if (widget.onSave != null)
              FilledButton.icon(onPressed: () => _dialog(), icon: const Icon(Icons.add), label: const Text('Nuevo')),
          ]),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (_, i) {
                final item = items[i] as Map;
                final title = item['title'] ?? item['name'] ?? item['label'] ?? item['id'];
                return ListTile(
                  title: Text('$title'),
                  subtitle: Text(item['is_published'] == true ? 'Publicado' : 'Borrador'),
                  trailing: widget.onSave == null
                      ? null
                      : IconButton(icon: const Icon(Icons.edit), onPressed: () => _dialog(existing: item)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Widget newsPage(GestionApi api) => CmsJsonListPage(
      title: 'Noticias',
      api: api,
      load: (a) => a.newsList(),
      fields: const ['title', 'slug', 'excerpt', 'body', 'category', 'author', 'published_at'],
      onSave: (a, data) async {
        final id = data.remove('id') as String?;
        final payload = {
          'title': data['title'],
          'slug': data['slug'].toString().isEmpty ? null : data['slug'],
          'excerpt': data['excerpt'],
          'body': data['body'],
          'category': data['category'],
          'author': data['author'],
          'published_at': data['published_at'],
          'is_published': data['is_published'] == true,
        };
        await a.saveNews(payload, id: id);
      },
    );

Widget eventsPage(GestionApi api) => CmsJsonListPage(
      title: 'Eventos',
      api: api,
      load: (a) => a.eventsList(),
      fields: const ['title', 'description', 'location', 'starts_at', 'ends_at'],
      onSave: (a, data) async {
        final id = data.remove('id') as String?;
        await a.saveEvent({
          'title': data['title'],
          'description': data['description'],
          'location': data['location'],
          'starts_at': data['starts_at'],
          'ends_at': data['ends_at'].toString().isEmpty ? null : data['ends_at'],
          'is_published': data['is_published'] == true,
        }, id: id);
      },
    );

Widget noticesPage(GestionApi api) => CmsJsonListPage(
      title: 'Avisos',
      api: api,
      load: (a) => a.noticesList(),
      fields: const ['title', 'tag', 'description', 'link_url', 'start_date', 'end_date', 'priority'],
      onSave: (a, data) async {
        final id = data.remove('id') as String?;
        await a.saveNotice({
          'title': data['title'],
          'tag': data['tag'],
          'description': data['description'],
          'link_url': data['link_url'],
          'start_date': data['start_date'],
          'end_date': data['end_date'].toString().isEmpty ? null : data['end_date'],
          'priority': int.tryParse('${data['priority']}') ?? 0,
          'is_published': data['is_published'] == true,
        }, id: id);
      },
    );

Widget statsPage(GestionApi api) => CmsJsonListPage(
      title: 'Indicadores',
      api: api,
      load: (a) => a.siteStatsList(),
      fields: const ['stat_key', 'label', 'value', 'unit', 'display_order'],
      publishActions: false,
      onSave: (a, data) async {
        final id = data.remove('id') as String?;
        await a.saveSiteStat({
          'stat_key': data['stat_key'].toString().isEmpty ? null : data['stat_key'],
          'label': data['label'],
          'value': data['value'],
          'unit': data['unit'],
          'display_order': int.tryParse('${data['display_order']}') ?? 0,
          'is_active': true,
        }, id: id);
      },
    );

Widget galleryPage(GestionApi api) => CmsJsonListPage(
      title: 'Galería',
      api: api,
      load: (a) => a.galleryList(),
      fields: const ['media_id', 'title', 'caption', 'credit', 'display_order'],
      onSave: (a, data) async {
        final id = data.remove('id') as String?;
        await a.saveGalleryItem({
          'media_id': data['media_id'],
          'title': data['title'],
          'caption': data['caption'],
          'credit': data['credit'],
          'display_order': int.tryParse('${data['display_order']}') ?? 0,
          'is_published': data['is_published'] == true,
        }, id: id);
      },
    );

Widget proceduresPage(GestionApi api) => CmsJsonListPage(
      title: 'Trámites',
      api: api,
      load: (a) => a.proceduresList(),
      fields: const ['name', 'description', 'requirements', 'cost_label', 'hours_label', 'unit_name'],
      onSave: (a, data) async {
        final id = data.remove('id') as String?;
        await a.saveProcedure({
          'name': data['name'],
          'description': data['description'],
          'requirements': data['requirements'],
          'cost_label': data['cost_label'],
          'hours_label': data['hours_label'],
          'unit_name': data['unit_name'],
          'is_published': data['is_published'] == true,
        }, id: id);
      },
    );

Widget tourismPage(GestionApi api) => CmsJsonListPage(
      title: 'Turismo',
      api: api,
      load: (a) => a.tourismList(),
      fields: const ['name', 'slug', 'summary', 'location_label', 'distance_km', 'extra_info'],
      onSave: (a, data) async {
        final id = data.remove('id') as String?;
        await a.saveTourism({
          'name': data['name'],
          'slug': data['slug'].toString().isEmpty ? null : data['slug'],
          'summary': data['summary'],
          'location_label': data['location_label'],
          'distance_km': data['distance_km'],
          'extra_info': data['extra_info'],
          'is_published': data['is_published'] == true,
        }, id: id);
      },
    );

Widget transparencyPage(GestionApi api) => CmsJsonListPage(
      title: 'Transparencia',
      api: api,
      load: (a) => a.transparencyList(),
      fields: const ['title', 'description', 'url', 'icon', 'display_order'],
      onSave: (a, data) async {
        final id = data.remove('id') as String?;
        await a.saveTransparency({
          'title': data['title'],
          'description': data['description'],
          'url': data['url'],
          'icon': data['icon'],
          'display_order': int.tryParse('${data['display_order']}') ?? 0,
          'is_published': data['is_published'] == true,
        }, id: id);
      },
    );

Widget linksPage(GestionApi api) => CmsJsonListPage(
      title: 'Accesos rápidos',
      api: api,
      load: (a) => a.editorialLinks(),
      fields: const ['section', 'label', 'href', 'description', 'icon', 'display_order'],
      onSave: (a, data) async {
        final id = data.remove('id') as String?;
        await a.saveEditorialLink({
          'section': data['section'],
          'label': data['label'],
          'href': data['href'],
          'description': data['description'],
          'icon': data['icon'],
          'display_order': int.tryParse('${data['display_order']}') ?? 0,
          'is_published': data['is_published'] == true,
          'is_active': true,
        }, id: id);
      },
    );