import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/health_document.dart';
import '../../providers.dart';
import '../../services/file_opener.dart';
import '../../widgets/form_helpers.dart';

class DocumentDetailScreen extends ConsumerWidget {
  const DocumentDetailScreen({super.key, required this.documentId});
  final String documentId;

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    HealthDocument doc,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this record?'),
        content: Text(
          doc.attachment == null
              ? '"${doc.title}" will be permanently deleted.'
              : '"${doc.title}" and its file will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => c.pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => c.pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    try {
      await ref.read(documentRepositoryProvider).delete(user.uid, doc);
      if (context.mounted) {
        context.pop();
        showError(context, 'Record deleted');
      }
    } catch (_) {
      if (context.mounted) {
        showError(context, 'Could not delete. Please try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(documentProvider(documentId));
    final doc = async.value;
    if (doc == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Record')),
        body: Center(
          child: async.isLoading
              ? const CircularProgressIndicator()
              : const Text('This record no longer exists.'),
        ),
      );
    }
    final dateFmt = DateFormat.yMMMMd();
    final stampFmt = DateFormat.yMMMd().add_jm();
    final text = Theme.of(context).textTheme;

    Widget field(String label, String value) => value.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: text.labelLarge),
                const SizedBox(height: 2),
                SelectableText(value),
              ],
            ),
          );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Record'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/records/${doc.id}/edit'),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, ref, doc),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(doc.title, style: text.headlineSmall),
              const SizedBox(height: 4),
              Text('${doc.category.label} · ${dateFmt.format(doc.recordDate)}'),
              const SizedBox(height: 16),
              field('Provider or facility', doc.provider),
              field('Notes', doc.notes),
              if (doc.tags.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [for (final t in doc.tags) Chip(label: Text(t))],
                ),
                const SizedBox(height: 12),
              ],
              if (doc.attachment != null)
                _AttachmentView(
                  attachment: doc.attachment!,
                  documentId: doc.id,
                ),
              if (doc.category == DocumentCategory.prescription)
                _PrescriptionLinks(
                  documentId: doc.id,
                  canRead:
                      doc.attachment != null &&
                      ref
                          .read(documentTextReaderProvider)
                          .canRead(doc.attachment!.contentType),
                ),
              const SizedBox(height: 16),
              Text(
                'Added ${stampFmt.format(doc.createdAt.toLocal())}\n'
                'Last changed ${stampFmt.format(doc.updatedAt.toLocal())}',
                style: text.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttachmentView extends ConsumerStatefulWidget {
  const _AttachmentView({required this.attachment, required this.documentId});
  final Attachment attachment;
  final String documentId;

  @override
  ConsumerState<_AttachmentView> createState() => _AttachmentViewState();
}

class _AttachmentViewState extends ConsumerState<_AttachmentView> {
  Future<Uint8List?>? _image;

  @override
  void didUpdateWidget(covariant _AttachmentView old) {
    super.didUpdateWidget(old);
    if (old.attachment.storagePath != widget.attachment.storagePath) {
      _image = null;
    }
  }

  Future<void> _open() async {
    final repo = ref.read(documentRepositoryProvider);
    final a = widget.attachment;
    try {
      await openAttachment(
        loadBytes: () => repo.downloadBytes(a),
        loadUrl: () => repo.downloadUrl(a),
        contentType: a.contentType,
      );
      final uid = ref.read(authStateProvider).value?.uid;
      if (uid != null) {
        await repo.recordFileOpened(uid, widget.documentId);
      }
    } catch (e) {
      if (mounted) {
        showError(
          context,
          e is UnsupportedError
              ? e.message ?? 'Could not open the file.'
              : 'Could not open the file. Check your connection and try again.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.attachment;
    final kb = (a.sizeBytes / 1024).ceil();
    final size = kb >= 1024 ? '${(kb / 1024).toStringAsFixed(1)} MB' : '$kb KB';
    if (a.isImage && a.contentType != 'image/heic') {
      _image ??= ref.read(documentRepositoryProvider).downloadBytes(a);
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_image != null)
            FutureBuilder<Uint8List?>(
              future: _image,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const SizedBox(
                    height: 200,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.data == null) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Preview not available.'),
                  );
                }
                return Semantics(
                  label: 'Preview of ${a.fileName}',
                  child: Image.memory(snap.data!, fit: BoxFit.contain),
                );
              },
            ),
          ListTile(
            leading: Icon(
              a.isPdf ? Icons.picture_as_pdf : Icons.image_outlined,
            ),
            title: Text(a.fileName),
            subtitle: Text('Original file · $size'),
            trailing: TextButton(onPressed: _open, child: const Text('Open')),
          ),
        ],
      ),
    );
  }
}

/// On a prescription record: add it to the medication list or vision history,
/// and show what has already been added from it.
class _PrescriptionLinks extends ConsumerWidget {
  const _PrescriptionLinks({required this.documentId, required this.canRead});
  final String documentId;
  final bool canRead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meds = (ref.watch(medicationsProvider).value ?? const [])
        .where((m) => m.documentId == documentId)
        .toList();
    final eyes = (ref.watch(visionProvider).value ?? const [])
        .where((v) => v.documentId == documentId)
        .toList();
    final text = Theme.of(context).textTheme;
    final date = DateFormat.yMMMd();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Add to your history', style: text.titleMedium),
          const SizedBox(height: 4),
          const Text(
            'Copy this prescription into your medication list or your '
            'vision history. You enter the details from the prescription; '
            'the date and prescriber are filled in, and the record stays '
            'linked.',
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canRead)
                FilledButton.icon(
                  onPressed: () =>
                      context.push('/records/$documentId/read-medications'),
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: const Text('Read medications from the file'),
                ),
              OutlinedButton.icon(
                onPressed: () =>
                    context.push('/medications/new?document=$documentId'),
                icon: const Icon(Icons.medication_outlined),
                label: const Text('Add to my medications'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    context.push('/vision/new?document=$documentId'),
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('Add to vision history'),
              ),
            ],
          ),
          if (meds.isNotEmpty || eyes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Added from this record', style: text.labelLarge),
            for (final m in meds)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.medication_outlined),
                title: Text(m.displayName),
                subtitle: const Text('Medication'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/medications/${m.id}'),
              ),
            for (final v in eyes)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.visibility_outlined),
                title: Text('${v.type.label} prescription'),
                subtitle: Text(date.format(v.date)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/vision/${v.id}'),
              ),
          ],
        ],
      ),
    );
  }
}
