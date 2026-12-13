import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/health_document.dart';
import '../../models/medication.dart';
import '../../providers.dart';
import '../../services/document_repository.dart';
import '../../widgets/form_helpers.dart';

/// Record a purchase: date, pharmacy, quantity and an optional receipt or
/// package photo (SRS 3.4).
class PurchaseEditScreen extends ConsumerStatefulWidget {
  const PurchaseEditScreen({super.key, required this.medicationId});
  final String medicationId;
  @override
  ConsumerState<PurchaseEditScreen> createState() => _PurchaseEditScreenState();
}

class _PurchaseEditScreenState extends ConsumerState<PurchaseEditScreen> {
  final _pharmacy = TextEditingController();
  final _quantity = TextEditingController();
  DateTime _date = DateTime.now();
  PickedFile? _receipt;
  bool _busy = false;

  @override
  void dispose() {
    _pharmacy.dispose();
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt() async {
    final f = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'heic', 'webp', 'pdf'],
    );
    if (f == null) return;
    final size = f.lengthSync() ?? await f.length() ?? 0;
    final problem = UploadPolicy.validate(f.name, size);
    if (problem != null) {
      if (mounted) showError(context, problem);
      return;
    }
    final bytes = await f.readAsBytes();
    setState(
      () => _receipt = PickedFile(
        name: f.name,
        bytes: bytes,
        contentType: UploadPolicy.contentTypeFor(f.name)!,
      ),
    );
  }

  Future<void> _save() async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(medicationRepositoryProvider)
          .addPurchase(
            uid,
            Purchase(
              id: '',
              medicationId: widget.medicationId,
              date: DateTime.utc(_date.year, _date.month, _date.day),
              pharmacy: _pharmacy.text.trim(),
              quantity: _quantity.text.trim(),
              createdAt: DateTime.now().toUtc(),
            ),
            _receipt,
          );
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) {
        showError(
          context,
          'Could not save. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final med = (ref.watch(medicationsProvider).value ?? const <Medication>[])
        .where((m) => m.id == widget.medicationId)
        .firstOrNull;
    return NarrowPage(
      title: 'Add purchase',
      children: [
        if (med != null)
          Text(med.displayName, style: Theme.of(context).textTheme.titleLarge),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Purchase date'),
          subtitle: Text(DateFormat.yMMMMd().format(_date)),
          trailing: const Icon(Icons.edit_calendar_outlined),
          onTap: () async {
            final p = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: DateTime(2000),
              lastDate: DateTime.now(),
            );
            if (p != null) setState(() => _date = p);
          },
        ),
        TextField(
          controller: _pharmacy,
          decoration: const InputDecoration(labelText: 'Pharmacy (optional)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _quantity,
          decoration: const InputDecoration(
            labelText: 'Quantity (optional)',
            hintText: 'e.g. 30 tablets',
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.photo_camera_back_outlined),
            title: Text(_receipt?.name ?? 'No receipt or package photo'),
            subtitle: const Text('Optional. Image or PDF, up to 20 MB.'),
            trailing: _receipt == null
                ? TextButton(
                    onPressed: _pickReceipt,
                    child: const Text('Choose'),
                  )
                : IconButton(
                    tooltip: 'Remove photo',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _receipt = null),
                  ),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(
            _busy && _receipt != null ? 'Uploading…' : 'Save purchase',
          ),
        ),
      ],
    );
  }
}
