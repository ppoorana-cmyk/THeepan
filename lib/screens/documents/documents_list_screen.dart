import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/health_document.dart';
import '../../providers.dart';

/// Records list with search and filters by category, provider and date.
class DocumentsListScreen extends ConsumerStatefulWidget {
  const DocumentsListScreen({super.key});
  @override
  ConsumerState<DocumentsListScreen> createState() =>
      _DocumentsListScreenState();
}

class _DocumentsListScreenState extends ConsumerState<DocumentsListScreen> {
  static const _all = '\u0000all';
  final _search = TextEditingController();
  DocumentFilter _filter = const DocumentFilter();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _set({
    String? query,
    DocumentCategory? category,
    bool clearCategory = false,
    String? provider,
    bool clearProvider = false,
    DateTimeRange? range,
    bool clearRange = false,
  }) {
    setState(
      () => _filter = DocumentFilter(
        query: query ?? _filter.query,
        category: clearCategory ? null : (category ?? _filter.category),
        provider: clearProvider ? null : (provider ?? _filter.provider),
        from: clearRange ? null : (range?.start ?? _filter.from),
        to: clearRange ? null : (range?.end ?? _filter.to),
      ),
    );
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: now,
      initialDateRange: _filter.from != null && _filter.to != null
          ? DateTimeRange(start: _filter.from!, end: _filter.to!)
          : null,
    );
    if (range != null) _set(range: range);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(documentsProvider);
    final all = async.value ?? const <HealthDocument>[];
    final shown = _filter.apply(all);
    final providers = providersOf(all);
    final dateFmt = DateFormat.yMMMd();

    return Scaffold(
      appBar: AppBar(title: const Text('My records')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/records/new'),
        icon: const Icon(Icons.add),
        label: const Text('Add record'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Search title, provider, notes or tags',
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _search.clear();
                              _set(query: '');
                            },
                          ),
                  ),
                  onChanged: (v) => _set(query: v),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    // A null menu value counts as "cancelled", so "All" uses
                    // a sentinel.
                    PopupMenuButton<String>(
                      tooltip: 'Filter by type',
                      onSelected: (v) => v == _all
                          ? _set(clearCategory: true)
                          : _set(category: DocumentCategory.fromName(v)),
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: _all,
                          child: Text('All types'),
                        ),
                        for (final c in DocumentCategory.values)
                          PopupMenuItem(value: c.name, child: Text(c.label)),
                      ],
                      child: Chip(
                        avatar: const Icon(Icons.category_outlined, size: 18),
                        label: Text(_filter.category?.label ?? 'All types'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      tooltip: 'Filter by provider',
                      enabled: providers.isNotEmpty,
                      onSelected: (p) => p == _all
                          ? _set(clearProvider: true)
                          : _set(provider: p),
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: _all,
                          child: Text('All providers'),
                        ),
                        for (final p in providers)
                          PopupMenuItem(value: p, child: Text(p)),
                      ],
                      child: Chip(
                        avatar: const Icon(
                          Icons.local_hospital_outlined,
                          size: 18,
                        ),
                        label: Text(_filter.provider ?? 'All providers'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InputChip(
                      avatar: const Icon(Icons.date_range, size: 18),
                      label: Text(
                        _filter.from == null
                            ? 'Any date'
                            : '${dateFmt.format(_filter.from!)} – '
                                  '${dateFmt.format(_filter.to!)}',
                      ),
                      onPressed: _pickRange,
                      onDeleted: _filter.from == null
                          ? null
                          : () => _set(clearRange: true),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: async.isLoading && all.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : async.hasError
                    ? const Center(
                        child: Text(
                          'Could not load your records. '
                          'Check your connection.',
                        ),
                      )
                    : all.isEmpty
                    ? const _Empty(
                        text:
                            'No records yet. Tap "Add record" to '
                            'upload your first document.',
                      )
                    : shown.isEmpty
                    ? const _Empty(text: 'No records match your search.')
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 88),
                        itemCount: shown.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final d = shown[i];
                          return ListTile(
                            leading: Icon(_icon(d)),
                            title: Text(d.title),
                            subtitle: Text(
                              [
                                d.category.label,
                                dateFmt.format(d.recordDate),
                                if (d.provider.isNotEmpty) d.provider,
                              ].join(' · '),
                            ),
                            trailing: d.attachment != null
                                ? const Icon(
                                    Icons.attach_file,
                                    semanticLabel: 'Has file',
                                  )
                                : null,
                            onTap: () => context.push('/records/${d.id}'),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _icon(HealthDocument d) => switch (d.category) {
    DocumentCategory.labResult => Icons.science_outlined,
    DocumentCategory.imaging => Icons.monitor_heart_outlined,
    DocumentCategory.visitSummary => Icons.assignment_outlined,
    DocumentCategory.prescription => Icons.receipt_long_outlined,
    DocumentCategory.vaccination => Icons.vaccines_outlined,
    DocumentCategory.referral => Icons.forward_to_inbox_outlined,
    DocumentCategory.insurance => Icons.shield_outlined,
    DocumentCategory.other => Icons.description_outlined,
  };
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}
