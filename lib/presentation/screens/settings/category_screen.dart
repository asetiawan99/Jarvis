import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/category_service.dart';
import '../../../domain/category_catalog.dart';
import '../../../domain/models.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../theme/tokens.dart';

/// Pengaturan → Kategori: tambah, ubah, urutkan, hapus (keputusan
/// pengguna 30 Nov 2026).
class CategoryListScreen extends StatelessWidget {
  const CategoryListScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/categories'),
      builder: (_) => const CategoryListScreen(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final service = CategoryService(AppScope.of(context).repository);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: const ScreenHeader(
        title: 'Kategori',
        subtitle: 'Tahan lalu geser untuk mengurutkan',
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('category-add'),
        onPressed: () => CategoryEditScreen.open(context),
        icon: const Icon(Icons.add),
        label: const Text('Tambah kategori'),
      ),
      body: ListenableBuilder(
        listenable: CategoryCatalog.current,
        builder: (context, _) {
          final items = CategoryCatalog.current.items;
          return ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              120,
            ),
            itemCount: items.length,
            onReorderItem: (from, to) {
              final ids = [for (final c in items) c.id];
              final id = ids.removeAt(from);
              ids.insert(to, id);
              service.reorder(ids);
            },
            itemBuilder: (context, i) {
              final info = items[i];
              final style = CategoryStyle.fromInfo(info);
              return Padding(
                key: ValueKey(info.id),
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  child: ListTile(
                    key: Key('category-${info.id}'),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    leading: CircleAvatar(
                      backgroundColor: style.background,
                      child: Icon(style.icon, color: style.foreground),
                    ),
                    title: Text(info.label, style: text.titleSmall),
                    subtitle: Text(
                      [
                        info.alert == AlertType.alarm ? 'Alarm' : 'Notifikasi',
                        if (info.keywords.isNotEmpty)
                          'kata kunci: ${info.keywords.join(', ')}',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: style.dot,
                            shape: BoxShape.circle,
                          ),
                        ),
                        ReorderableDragStartListener(
                          index: i,
                          child: const Padding(
                            padding: EdgeInsets.all(12),
                            child: Icon(Icons.drag_handle),
                          ),
                        ),
                      ],
                    ),
                    onTap: () => CategoryEditScreen.open(context, info: info),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Tambah atau ubah satu kategori.
class CategoryEditScreen extends StatefulWidget {
  const CategoryEditScreen({this.info, super.key});

  final CategoryInfo? info;

  static Future<void> open(BuildContext context, {CategoryInfo? info}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/categories/edit'),
          builder: (_) => CategoryEditScreen(info: info),
        ),
      );

  @override
  State<CategoryEditScreen> createState() => _CategoryEditScreenState();
}

class _CategoryEditScreenState extends State<CategoryEditScreen> {
  late final TextEditingController _name;
  late final TextEditingController _keywords;
  late int _color;
  late String _icon;
  late AlertType _alert;
  String? _error;
  bool _busy = false;

  bool get _isNew => widget.info == null;

  @override
  void initState() {
    super.initState();
    final info = widget.info;
    _name = TextEditingController(text: info?.label ?? '');
    _keywords = TextEditingController(text: info?.keywords.join(', ') ?? '');
    _color = info?.color ?? _unusedColor();
    _icon = info?.icon ?? 'label';
    _alert = info?.alert ?? AlertType.notification;
  }

  int _unusedColor() {
    final used = {for (final c in CategoryCatalog.current.items) c.color};
    for (var i = 0; i < CategoryPalette.colors.length; i++) {
      if (!used.contains(i)) return i;
    }
    return 0;
  }

  @override
  void dispose() {
    _name.dispose();
    _keywords.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final service = CategoryService(AppScope.of(context).repository);
    final error = service.validateLabel(_name.text, exceptId: widget.info?.id);
    setState(() => _error = error);
    if (error != null) return;
    setState(() => _busy = true);
    final keywords = parseKeywords(_keywords.text);
    if (_isNew) {
      await service.add(
        label: _name.text,
        color: _color,
        icon: _icon,
        keywords: keywords,
        alert: _alert,
      );
    } else {
      await service.update(
        widget.info!.copyWith(
          label: _name.text,
          color: _color,
          icon: _icon,
          keywords: keywords,
          alert: _alert,
        ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final info = widget.info!;
    final service = CategoryService(AppScope.of(context).repository);
    final others = [
      for (final c in CategoryCatalog.current.items)
        if (c.id != info.id) c,
    ];
    if (others.isEmpty) {
      showStatus(context, 'Minimal harus ada satu kategori.');
      return;
    }
    final count = await service.countInCategory(info.id);
    if (!mounted) return;
    Category? target = others.first.category;
    if (count > 0) {
      target = await showDialog<Category>(
        context: context,
        builder: (context) =>
            _MoveDialog(label: info.label, count: count, options: others),
      );
      if (target == null) return;
    } else {
      final ok = await confirmAction(
        context,
        title: 'Hapus kategori?',
        message: 'Kategori "${info.label}" belum dipakai kegiatan apa pun.',
        confirmLabel: 'Hapus',
        destructive: true,
      );
      if (!ok) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final moved = await service.delete(info.id, moveTo: target);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          moved == 0
              ? 'Kategori "${info.label}" dihapus.'
              : 'Kategori "${info.label}" dihapus; $moved kegiatan dipindah '
                    'ke ${target.label}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final preview = CategoryStyle.fromInfo(
      CategoryInfo(id: '_', label: _name.text, color: _color, icon: _icon),
    );
    return Scaffold(
      appBar: ScreenHeader(
        title: _isNew ? 'Kategori baru' : 'Ubah kategori',
        actions: [
          if (!_isNew)
            IconButton(
              key: const Key('category-delete'),
              tooltip: 'Hapus kategori',
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      // Tombol Simpan selalu terlihat di bawah.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.md,
          ),
          child: FilledButton(
            key: const Key('category-save'),
            onPressed: _busy ? null : _save,
            child: const Text('Simpan'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          0,
          AppSpacing.screen,
          AppSpacing.xxxl,
        ),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: preview.background,
                child: Icon(preview.icon, color: preview.foreground),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TextField(
                  key: const Key('category-name'),
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 40,
                  decoration: InputDecoration(
                    labelText: 'Nama kategori',
                    errorText: _error,
                  ),
                  onChanged: (_) => setState(() => _error = null),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Warna', style: text.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (var i = 0; i < CategoryPalette.colors.length; i++)
                Semantics(
                  button: true,
                  selected: i == _color,
                  label: 'Warna ${i + 1}',
                  child: InkWell(
                    key: Key('category-color-$i'),
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = i),
                    child: Container(
                      width: kMinTouch,
                      height: kMinTouch,
                      decoration: BoxDecoration(
                        color: CategoryPalette.colors[i].dot,
                        shape: BoxShape.circle,
                        border: i == _color
                            ? Border.all(color: AppColors.text, width: 3)
                            : null,
                      ),
                      child: i == _color
                          ? const Icon(Icons.check, color: Colors.white)
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Ikon', style: text.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final e in CategoryIcons.icons.entries)
                IconButton(
                  key: Key('category-icon-${e.key}'),
                  isSelected: e.key == _icon,
                  style: IconButton.styleFrom(
                    backgroundColor: e.key == _icon
                        ? preview.background
                        : AppColors.surface,
                    foregroundColor: e.key == _icon
                        ? preview.foreground
                        : AppColors.text,
                  ),
                  onPressed: () => setState(() => _icon = e.key),
                  icon: Icon(e.value),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Pengingat bawaan untuk kegiatan baru', style: text.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<AlertType>(
            key: const Key('category-alert'),
            segments: const [
              ButtonSegment(
                value: AlertType.notification,
                label: Text('Notifikasi'),
                icon: Icon(Icons.notifications_outlined),
              ),
              ButtonSegment(
                value: AlertType.alarm,
                label: Text('Alarm'),
                icon: Icon(Icons.alarm),
              ),
            ],
            selected: {_alert},
            onSelectionChanged: (s) => setState(() => _alert = s.first),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            key: const Key('category-keywords'),
            controller: _keywords,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Kata kunci chat dan impor (opsional)',
              helperText:
                  'Pisahkan dengan koma, mis. "bank, setor, transfer". Nama '
                  'kategori otomatis ikut dipakai.',
              helperMaxLines: 3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Memilih kategori tujuan untuk kegiatan kategori yang dihapus.
class _MoveDialog extends StatefulWidget {
  const _MoveDialog({
    required this.label,
    required this.count,
    required this.options,
  });

  final String label;
  final int count;
  final List<CategoryInfo> options;

  @override
  State<_MoveDialog> createState() => _MoveDialogState();
}

class _MoveDialogState extends State<_MoveDialog> {
  late Category _target = widget.options.first.category;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hapus kategori?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.count} kegiatan memakai "${widget.label}". '
              'Pindahkan ke:',
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButton<Category>(
              key: const Key('category-move-target'),
              isExpanded: true,
              value: _target,
              items: [
                for (final o in widget.options)
                  DropdownMenuItem(value: o.category, child: Text(o.label)),
              ],
              onChanged: (c) => setState(() => _target = c ?? _target),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('confirm-ok'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: () => Navigator.pop(context, _target),
          child: const Text('Pindahkan dan hapus'),
        ),
      ],
    );
  }
}
