import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers.dart';
import '../../services/export_service.dart';
import '../../widgets/form_helpers.dart';

/// Export the full record or chosen parts of it (SRS 3.8). The screen lists
/// exactly what will be included before anything is created.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});
  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  final _selected = {...ExportSection.values};
  bool _files = true;
  Future<ExportData>? _data;
  bool _busy = false;
  String? _done;

  @override
  void initState() {
    super.initState();
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid != null) _data = ref.read(exportServiceProvider).load(uid);
  }

  Future<void> _export(ExportData data) async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null || _selected.isEmpty) return;
    setState(() {
      _busy = true;
      _done = null;
    });
    try {
      final r = await ref
          .read(exportServiceProvider)
          .build(
            uid,
            data,
            ExportOptions(sections: {..._selected}, includeFiles: _files),
          );
      final saved = await ref.read(saveFileProvider)(
        r.fileName,
        r.bytes,
        'application/zip',
      );
      if (!mounted) return;
      setState(() {
        _done = saved
            ? 'Saved ${r.fileName}.'
                  '${r.missingFiles > 0 ? ' ${r.missingFiles} file(s) could not be read and were left out.' : ''}'
            : 'Export cancelled. Nothing was saved.';
      });
    } catch (_) {
      if (mounted) {
        showError(context, 'Could not create the export. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Export your information')),
      body: FutureBuilder<ExportData>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
              child: Text('Could not load your information. Try again.'),
            );
          }
          final data = snap.data;
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final docsChosen = _selected.contains(ExportSection.documents);
          final medsChosen = _selected.contains(ExportSection.medications);
          final files =
              (docsChosen
                  ? data.documents.where((d) => d.attachment != null).length
                  : 0) +
              (medsChosen
                  ? data.purchases.where((p) => p.receipt != null).length
                  : 0);
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Choose what to include. You get one ZIP file with a '
                    'report you can open in any browser or print, the same '
                    'data in JSON for other apps, and your measurements as a '
                    'spreadsheet (CSV).',
                  ),
                  const SizedBox(height: 8),
                  for (final s in ExportSection.values)
                    CheckboxListTile(
                      value: _selected.contains(s),
                      onChanged: (v) => setState(() {
                        v! ? _selected.add(s) : _selected.remove(s);
                        _done = null;
                      }),
                      title: Text('${s.label} (${data.count(s)})'),
                      subtitle: Text(s.description),
                    ),
                  SwitchListTile(
                    value: _files && files > 0,
                    onChanged: files == 0
                        ? null
                        : (v) => setState(() {
                            _files = v;
                            _done = null;
                          }),
                    title: Text('Include uploaded files ($files)'),
                    subtitle: const Text(
                      'Your record documents and receipt photos',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    color: theme.colorScheme.surfaceContainerHigh,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _selected.isEmpty
                              ? 'Nothing selected.'
                              : 'This export will include: '
                                    '${[for (final s in ExportSection.values)
                                      if (_selected.contains(s)) '${s.label.toLowerCase()} (${data.count(s)})'].join(', ')}'
                                    '${_files && files > 0 ? ', and $files uploaded file(s)' : ''}. '
                                    'It is not encrypted, so keep it somewhere '
                                    'safe and share it only with people you '
                                    'trust.',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _busy || _selected.isEmpty
                        ? null
                        : () => _export(data),
                    icon: const Icon(Icons.download),
                    label: Text(_busy ? 'Creating export…' : 'Create export'),
                  ),
                  if (_done != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(liveRegion: true, child: Text(_done!)),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'Sharing with a caregiver from inside the app is not '
                    'available yet. To share now, send the export file '
                    'yourself to someone you trust.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
