import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:gestion_api/gestion_api.dart';

class MediaPickerField extends StatefulWidget {
  const MediaPickerField({
    required this.api,
    required this.label,
    this.mediaId,
    this.previewUrl,
    this.onChanged,
    super.key,
  });

  final GestionApi api;
  final String label;
  final String? mediaId;
  final String? previewUrl;
  final void Function(String? id, String? url)? onChanged;

  @override
  State<MediaPickerField> createState() => _MediaPickerFieldState();
}

class _MediaPickerFieldState extends State<MediaPickerField> {
  String? _id;
  String? _url;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _id = widget.mediaId;
    _url = widget.previewUrl;
  }

  Future<void> _upload() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (picked == null || picked.files.isEmpty || picked.files.single.bytes == null) return;
    final file = picked.files.single;
    setState(() => _busy = true);
    try {
      final row = await widget.api.uploadMedia(file.bytes!, file.name);
      setState(() {
        _id = row['id'] as String?;
        _url = row['url'] as String?;
      });
      widget.onChanged?.call(_id, _url);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickExisting() async {
    final items = await widget.api.listMedia();
    if (!mounted) return;
    final selected = await showDialog<Map>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Seleccionar imagen'),
        content: SizedBox(
          width: 420,
          height: 360,
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) {
              final item = items[i] as Map;
              return ListTile(
                leading: item['url'] != null
                    ? Image.network(item['url'] as String, width: 48, height: 48, fit: BoxFit.cover)
                    : const Icon(Icons.image),
                title: Text(item['original_filename'] as String? ?? ''),
                onTap: () => Navigator.pop(context, item),
              );
            },
          ),
        ),
      ),
    );
    if (selected == null) return;
    setState(() {
      _id = selected['id'] as String?;
      _url = selected['url'] as String?;
    });
    widget.onChanged?.call(_id, _url);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        if (_url != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(_url!, height: 120, width: double.infinity, fit: BoxFit.cover),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _busy ? null : _upload,
              icon: const Icon(Icons.upload),
              label: const Text('Subir'),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickExisting,
              icon: const Icon(Icons.collections),
              label: const Text('Biblioteca'),
            ),
            if (_id != null)
              TextButton(
                onPressed: () {
                  setState(() {
                    _id = null;
                    _url = null;
                  });
                  widget.onChanged?.call(null, null);
                },
                child: const Text('Quitar'),
              ),
          ],
        ),
      ],
    );
  }
}