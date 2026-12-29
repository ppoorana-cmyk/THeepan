import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/health_document.dart';
import '../../providers.dart';
import '../../services/document_repository.dart';
import '../../widgets/form_helpers.dart';

/// Add or edit a medical record (SRS 3.2, flow "Add a medical record").
class DocumentEditScreen extends ConsumerStatefulWidget {
  const DocumentEditScreen({super.key, this.documentId});

  /// Null when adding a new record.
  final String? documentId;

  @override
  ConsumerState<DocumentEditScreen> createState() => _DocumentEditScreenState();
}

class _DocumentEditScreenState extends ConsumerState<DocumentEditScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _provider = TextEditingController();
  final _notes = TextEditingController();
  final _tags = TextEditingController();
  DocumentCategory _category = DocumentCategory.labResult;
  DateTime _recordDate = DateTime.now();
  PickedFile? _file;
  HealthDocument? _existing;
  bool _busy = false;

  bool get _isNew => widget.documentId == null;

  @override
  void dispose() {
    _title.dispose();
    _provider.dispose();
    _notes.dispose();
    _tags.dispose();
    super.dispose();
  }

  void _load(HealthDocument d) {
    if (_existing != null) return;
    _existing = d;
    _title.text = d.title;
    _provider.text = d.provider;
    _notes.text = d.notes;
    _tags.text = d.tags.join(', ');
    _category = d.category;
    _recordDate = localCalendarDay(d.recordDate);
  }

  Future<void> _pickFile() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: UploadPolicy.extensions,
    );
    if (picked == null) return;
    final size = picked.lengthSync() ?? await picked.length() ?? 0;
    final problem = UploadPolicy.validate(picked.name, size);
    if (problem != null) {
      if (mounted) showError(context, problem);
      return;
    }
    final bytes = await picked.readAsBytes();
    setState(
      () => _file = PickedFile(
        name: picked.name,
        bytes: bytes,
        contentType: UploadPolicy.contentTypeFor(picked.name)!,
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _recordDate,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      helpText: 'Record date',
    );
    if (picked != null) setState(() => _recordDate = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    final repo = ref.read(documentRepositoryProvider);
    final date = DateTime.utc(
      _recordDate.year,
      _recordDate.month,
      _recordDate.day,
    );
    setState(() => _busy = true);
    try {
      if (_isNew) {
        final now = DateTime.now().toUtc();
        final id = repo.newId(user.uid);
        await repo.create(
          user.uid,
          HealthDocument(
            id: id,
            category: _category,
            title: _title.text.trim(),
            recordDate: date,
            provider: _provider.text.trim(),
            notes: _notes.text.trim(),
            tags: parseTags(_tags.text),
            createdAt: now,
            updatedAt: now,
          ),
          _file,
        );
        if (!mounted) return;
        final canRead =
            _category == DocumentCategory.prescription &&
            _file != null &&
            ref.read(documentTextReaderProvider).canRead(_file!.contentType);
        // A medication prescription goes straight to the review of the
        // medications found in it; the record itself is already saved.
        context.pushReplacement(
          canRead ? '/records/$id/read-medications?after=save' : '/records/$id',
        );
      } else {
        await repo.update(
          user.uid,
          _existing!.copyWith(
            category: _category,
            title: _title.text.trim(),
            recordDate: date,
            provider: _provider.text.trim(),
            notes: _notes.text.trim(),
            tags: parseTags(_tags.text),
          ),
          _file,
        );
        if (mounted) context.pop();
      }
      if (mounted) showError(context, 'Record saved');
    } catch (_) {
      // Entered values stay in the form so nothing is lost (SRS 7).
      if (mounted) {
        showError(
          context,
          'Could not save the record. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isNew) {
      final async = ref.watch(documentProvider(widget.documentId!));
      final doc = async.value;
      if (doc == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit record')),
          body: Center(
            child: async.isLoading
                ? const CircularProgressIndicator()
                : const Text('This record no longer exists.'),
          ),
        );
      }
      _load(doc);
    }
    final providers = providersOf(ref.watch(documentsProvider).value ?? []);
    final current = _existing?.attachment;

    return NarrowPage(
      title: _isNew ? 'Add a record' : 'Edit record',
      children: [
        _AttachmentPicker(
          newFile: _file,
          current: current,
          onPick: _busy ? null : _pickFile,
          onClear: _busy ? null : () => setState(() => _file = null),
        ),
        const SizedBox(height: 16),
        Form(
          key: _form,
          child: Column(
            children: [
              DropdownButtonFormField<DocumentCategory>(
                isExpanded: true,
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [
                  for (final c in DocumentCategory.values)
                    DropdownMenuItem(value: c, child: Text(c.label)),
                ],
                onChanged: (v) => setState(() => _category = v ?? _category),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'e.g. Annual blood work',
                ),
                textCapitalization: TextCapitalization.sentences,
                validator: (v) => requiredField(v, 'title'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Record date'),
                subtitle: Text(DateFormat.yMMMMd().format(_recordDate)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: _pickDate,
              ),
              Autocomplete<String>(
                initialValue: TextEditingValue(text: _provider.text),
                optionsBuilder: (v) => v.text.isEmpty
                    ? const Iterable<String>.empty()
                    : providers.where(
                        (p) => p.toLowerCase().contains(v.text.toLowerCase()),
                      ),
                onSelected: (v) => _provider.text = v,
                fieldViewBuilder: (context, controller, focus, onSubmit) {
                  return TextFormField(
                    controller: controller,
                    focusNode: focus,
                    onChanged: (v) => _provider.text = v,
                    decoration: const InputDecoration(
                      labelText: 'Provider or facility (optional)',
                      hintText: 'e.g. City Medical Lab',
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                ),
                minLines: 2,
                maxLines: 5,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tags,
                decoration: const InputDecoration(
                  labelText: 'Tags (optional)',
                  hintText: 'Separate with commas, e.g. cholesterol, yearly',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 12),
                    Text(_file != null ? 'Uploading…' : 'Saving…'),
                  ],
                )
              : const Text('Save record'),
        ),
      ],
    );
  }
}

class _AttachmentPicker extends StatelessWidget {
  const _AttachmentPicker({
    required this.newFile,
    required this.current,
    required this.onPick,
    required this.onClear,
  });

  final PickedFile? newFile;
  final Attachment? current;
  final VoidCallback? onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String subtitle;
    if (newFile != null) {
      title = newFile!.name;
      subtitle = current == null
          ? 'Will be uploaded when you save'
          : 'Will replace ${current!.fileName} when you save';
    } else if (current != null) {
      title = current!.fileName;
      subtitle = 'Current file';
    } else {
      title = 'No file attached';
      subtitle = 'PDF or image, up to 20 MB. A file is optional.';
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.attach_file),
              title: Text(title),
              subtitle: Text(subtitle),
              trailing: newFile != null
                  ? IconButton(
                      tooltip: 'Remove chosen file',
                      icon: const Icon(Icons.close),
                      onPressed: onClear,
                    )
                  : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.upload_file),
                label: Text(
                  current == null && newFile == null
                      ? 'Choose file'
                      : 'Choose a different file',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
