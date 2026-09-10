import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/features/shared/app_shell.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  String _search = '';

  void _showAddEditDialog({CategoryEntity? category}) {
    final nameCtrl = TextEditingController(text: category?.name ?? '');
    final imageUrlCtrl = TextEditingController(text: category?.imageUrl ?? '');
    final t = AppLocalizations.of(context);
    final isEdit = category != null;

    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(isEdit ? t.tr('editCategory') : t.tr('addCategory')),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: t.tr('categoryName'),
                      hintText: t.tr('categoryNameHint'),
                    ),
                    onSubmitted: (_) =>
                        _submitCategory(ctx, nameCtrl, imageUrlCtrl, category),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: imageUrlCtrl,
                    decoration: InputDecoration(
                      labelText: t.tr('imageUrl'),
                      hintText: 'https://...',
                      prefixIcon: const Icon(Icons.image_outlined, size: 18),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t.tr('cancel')),
              ),
              FilledButton(
                onPressed: () =>
                    _submitCategory(ctx, nameCtrl, imageUrlCtrl, category),
                child: Text(t.tr('save')),
              ),
            ],
          ),
    );
  }

  Future<void> _submitCategory(
    BuildContext ctx,
    TextEditingController ctrl,
    TextEditingController imageUrlCtrl,
    CategoryEntity? existing,
  ) async {
    final name = ctrl.text.trim();
    if (name.isEmpty) return;
    final imageUrl = imageUrlCtrl.text.trim();
    final nav = Navigator.of(ctx);
    final svc = ref.read(productServiceProvider);
    if (existing != null) {
      await svc.updateCategory(
        existing.id,
        name,
        imageUrl: imageUrl.isEmpty ? null : imageUrl,
      );
    } else {
      await svc.createCategory(
        name,
        imageUrl: imageUrl.isEmpty ? null : imageUrl,
      );
    }
    ref.invalidate(categoryListProvider);
    if (mounted) nav.pop();
  }

  Future<void> _deleteCategory(CategoryEntity category) async {
    final t = AppLocalizations.of(context);
    final count = await ref
        .read(productServiceProvider)
        .productCountForCategory(category.id);
    if (!mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(t.tr('delete')),
            content: Text(
              count > 0
                  ? '${t.tr('deleteCategoryWarning')} ($count ${t.tr('products').toLowerCase()})'
                  : '${t.tr('deleteCategoryConfirm')} "${category.name}"?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t.tr('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                ),
                child: Text(t.tr('delete')),
              ),
            ],
          ),
    );
    if (confirm != true) return;

    await ref.read(productServiceProvider).deleteCategory(category.id);
    ref.invalidate(categoryListProvider);
    ref.invalidate(productListProvider);
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoryListProvider);
    final t = AppLocalizations.of(context);

    return AppShell(
      currentRoute: Routes.categories,
      body: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 780;

                final addButton = FilledButton.icon(
                  onPressed: () => _showAddEditDialog(),
                  icon: const Icon(Icons.add),
                  label: Text(t.tr('addCategory')),
                );

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.tr('categories'),
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                          addButton,
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        decoration: InputDecoration(
                          hintText: t.tr('searchCategories'),
                          prefixIcon: const Icon(Icons.search),
                        ),
                        onChanged:
                            (v) => setState(() => _search = v.toLowerCase()),
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Text(
                      t.tr('categories'),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: 240,
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: t.tr('searchCategories'),
                          prefixIcon: const Icon(Icons.search),
                        ),
                        onChanged:
                            (v) => setState(() => _search = v.toLowerCase()),
                      ),
                    ),
                    const SizedBox(width: 12),
                    addButton,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Category list
          Expanded(
            child: categoriesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('${t.tr('error')}: $e')),
              data: (categories) {
                final filtered =
                    _search.isEmpty
                        ? categories
                        : categories
                            .where(
                              (c) => c.name.toLowerCase().contains(_search),
                            )
                            .toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.category,
                          size: 64,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 12),
                        Text(t.tr('noCategories')),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(24),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final cat = filtered[i];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              Theme.of(context).colorScheme.primaryContainer,
                          backgroundImage: cat.imageUrl != null &&
                                  cat.imageUrl!.isNotEmpty
                              ? NetworkImage(cat.imageUrl!)
                              : null,
                          child: cat.imageUrl != null && cat.imageUrl!.isNotEmpty
                              ? null
                              : Icon(
                            Icons.category,
                            color:
                                Theme.of(
                                  context,
                                ).colorScheme.onPrimaryContainer,
                          ),
                        ),
                        title: Text(
                          cat.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: FutureBuilder<int>(
                          future: ref
                              .read(productServiceProvider)
                              .productCountForCategory(cat.id),
                          builder: (_, snap) {
                            final count = snap.data ?? 0;
                            return Text(
                              '$count ${t.tr('products').toLowerCase()}',
                            );
                          },
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 20),
                              tooltip: t.tr('edit'),
                              onPressed:
                                  () => _showAddEditDialog(category: cat),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, size: 20),
                              tooltip: t.tr('delete'),
                              onPressed: () => _deleteCategory(cat),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
