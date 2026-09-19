import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/utils/currency_utils.dart';
import 'package:cave_pos/features/products/product_csv_actions.dart';
import 'package:cave_pos/features/shared/app_shell.dart';
import 'package:cave_pos/features/products/label_print_dialog.dart';
import 'package:cave_pos/features/products/bulk_barcode_dialog.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  String _search = '';
  String _sortBy = 'name_asc';
  bool _gridView = false;

  List<ProductEntity> _sortAndFilter(List<ProductEntity> products) {
    var filtered =
        _search.isEmpty
            ? products.toList()
            : products
                .where(
                  (p) =>
                      p.name.toLowerCase().contains(_search) ||
                      p.sku.toLowerCase().contains(_search) ||
                      p.barcode.toLowerCase().contains(_search),
                )
                .toList();

    switch (_sortBy) {
      case 'name_asc':
        filtered.sort((a, b) => a.name.compareTo(b.name));
      case 'name_desc':
        filtered.sort((a, b) => b.name.compareTo(a.name));
      case 'price_asc':
        filtered.sort((a, b) => a.sellPrice.compareTo(b.sellPrice));
      case 'price_desc':
        filtered.sort((a, b) => b.sellPrice.compareTo(a.sellPrice));
      case 'stock_asc':
        filtered.sort((a, b) => a.stockQty.compareTo(b.stockQty));
      case 'stock_desc':
        filtered.sort((a, b) => b.stockQty.compareTo(a.stockQty));
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productListProvider);
    final imagesEnabledAsync = ref.watch(productImagesEnabledProvider);
    final currenciesAsync = ref.watch(currencyListProvider);
    final shopProfileAsync = ref.watch(shopProfileProvider);
    final posDisplayCurrencyAsync = ref.watch(posDisplayCurrencyProvider);

    final showImages = imagesEnabledAsync.value ?? true;
    final currencies = currenciesAsync.valueOrNull ?? const <CurrencyEntity>[];
    final baseCurrency = shopProfileAsync.valueOrNull?.baseCurrency ?? 'USD';
    final selectedDisplayCurrency = posDisplayCurrencyAsync.valueOrNull;
    final effectiveDisplayCurrency =
        (selectedDisplayCurrency == null ||
                selectedDisplayCurrency == baseCurrency)
            ? baseCurrency
            : selectedDisplayCurrency;

    final t = AppLocalizations.of(context);

    return AppShell(
      currentRoute: Routes.products,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 900;

                final sortControl = SizedBox(
                  width: isCompact ? 170 : 200,
                  child: DropdownButtonFormField<String>(
                    initialValue: _sortBy,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.sort),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'name_asc',
                        child: Text(t.tr('sortNameAsc')),
                      ),
                      DropdownMenuItem(
                        value: 'name_desc',
                        child: Text(t.tr('sortNameDesc')),
                      ),
                      DropdownMenuItem(
                        value: 'price_asc',
                        child: Text(t.tr('sortPriceAsc')),
                      ),
                      DropdownMenuItem(
                        value: 'price_desc',
                        child: Text(t.tr('sortPriceDesc')),
                      ),
                      DropdownMenuItem(
                        value: 'stock_asc',
                        child: Text(t.tr('sortStockAsc')),
                      ),
                      DropdownMenuItem(
                        value: 'stock_desc',
                        child: Text(t.tr('sortStockDesc')),
                      ),
                    ],
                    onChanged: (v) => setState(() => _sortBy = v ?? 'name_asc'),
                  ),
                );

                final viewToggle = IconButton(
                  icon: Icon(_gridView ? Icons.view_list : Icons.grid_view),
                  tooltip: _gridView ? t.tr('tableView') : t.tr('gridView'),
                  onPressed: () => setState(() => _gridView = !_gridView),
                );

                final addButton = FilledButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).pushNamed(Routes.productForm);
                    ref.invalidate(productListProvider);
                  },
                  icon: const Icon(Icons.add),
                  label: Text(t.tr('addProduct')),
                );

                final bulkBarcodeButton = OutlinedButton.icon(
                  onPressed: () => showBulkBarcodeDialog(context, ref),
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: Text(t.tr('bulkGenerateBarcodes')),
                );

                final csvMenu = buildProductCsvMenu(context, ref);

                if (isCompact) {
                  final compactSortControl = DropdownButtonFormField<String>(
                    initialValue: _sortBy,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.sort),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'name_asc',
                        child: Text(t.tr('sortNameAsc')),
                      ),
                      DropdownMenuItem(
                        value: 'name_desc',
                        child: Text(t.tr('sortNameDesc')),
                      ),
                      DropdownMenuItem(
                        value: 'price_asc',
                        child: Text(t.tr('sortPriceAsc')),
                      ),
                      DropdownMenuItem(
                        value: 'price_desc',
                        child: Text(t.tr('sortPriceDesc')),
                      ),
                      DropdownMenuItem(
                        value: 'stock_asc',
                        child: Text(t.tr('sortStockAsc')),
                      ),
                      DropdownMenuItem(
                        value: 'stock_desc',
                        child: Text(t.tr('sortStockDesc')),
                      ),
                    ],
                    onChanged: (v) => setState(() => _sortBy = v ?? 'name_asc'),
                  );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.tr('products'),
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                          csvMenu,
                          const SizedBox(width: 8),
                          bulkBarcodeButton,
                          const SizedBox(width: 8),
                          addButton,
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        decoration: InputDecoration(
                          hintText: t.tr('searchProducts'),
                          prefixIcon: const Icon(Icons.search),
                        ),
                        onChanged:
                            (v) => setState(() => _search = v.toLowerCase()),
                      ),
                      const SizedBox(height: 8),
                      compactSortControl,
                      const SizedBox(height: 4),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: viewToggle,
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Text(
                      t.tr('products'),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: 280,
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: t.tr('searchProducts'),
                          prefixIcon: const Icon(Icons.search),
                        ),
                        onChanged:
                            (v) => setState(() => _search = v.toLowerCase()),
                      ),
                    ),
                    const SizedBox(width: 12),
                    sortControl,
                    const SizedBox(width: 6),
                    viewToggle,
                    const SizedBox(width: 8),
                    csvMenu,
                    const SizedBox(width: 8),
                    bulkBarcodeButton,
                    const SizedBox(width: 8),
                    addButton,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('${t.tr('error')}: $e')),
              data: (products) {
                final filtered = _sortAndFilter(products);

                if (filtered.isEmpty) {
                  return Center(child: Text(t.tr('noProducts')));
                }

                return _gridView
                    ? _buildGridView(
                      context,
                      filtered,
                      showImages,
                      currencies,
                      effectiveDisplayCurrency,
                    )
                    : _buildTableView(
                      context,
                      filtered,
                      t,
                      showImages,
                      currencies,
                      effectiveDisplayCurrency,
                    );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridView(
    BuildContext context,
    List<ProductEntity> products,
    bool showImages,
    List<CurrencyEntity> currencies,
    String effectiveDisplayCurrency,
  ) {
    final cardRatio = showImages ? 0.72 : 1.28;
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: cardRatio,
      ),
      itemCount: products.length,
      itemBuilder: (_, i) {
        final product = products[i];
        return _ProductCard(
          product: product,
          formattedPrice: productPriceLabel(
            product: product,
            displayCode: effectiveDisplayCurrency,
            currencies: currencies,
          ),
          onEdit: () async {
            await Navigator.of(
              context,
            ).pushNamed(Routes.productForm, arguments: product.id);
            ref.invalidate(productListProvider);
          },
          onDelete: () async {
            final t = AppLocalizations.of(context);
            final confirmed = await showDialog<bool>(
              context: context,
              builder:
                  (ctx) => AlertDialog(
                    title: Text(t.tr('confirmDeleteProduct')),
                    content: Text(t.tr('confirmDeleteProductDesc')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(t.tr('cancel')),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(t.tr('delete')),
                      ),
                    ],
                  ),
            );
            if (confirmed == true) {
              await ref.read(productServiceProvider).deactivate(product.id);
              ref.invalidate(productListProvider);
            }
          },
          onPrintLabel: () => showLabelPrintDialog(context, ref, product),
          showImages: showImages,
        );
      },
    );
  }

  Widget _buildTableView(
    BuildContext context,
    List<ProductEntity> products,
    AppLocalizations t,
    bool showImages,
    List<CurrencyEntity> currencies,
    String effectiveDisplayCurrency,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: LayoutBuilder(
        builder:
            (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: DataTable(
                  columns: [
                    const DataColumn(label: Text('#')),
                    DataColumn(label: Text(t.tr('name'))),
                    DataColumn(label: Text(t.tr('sku'))),
                    DataColumn(label: Text(t.tr('barcode'))),
                    DataColumn(label: Text(t.tr('price')), numeric: true),
                    DataColumn(label: Text(t.tr('stock')), numeric: true),
                    DataColumn(label: Text(t.tr('actions'))),
                  ],
                  rows: List.generate(products.length, (index) {
                    final product = products[index];
                    return DataRow(
                      color:
                          product.isLowStock
                              ? WidgetStatePropertyAll(
                                Colors.orange.withValues(alpha: 0.08),
                              )
                              : null,
                      cells: [
                        DataCell(Text('${index + 1}')),
                        DataCell(
                          Row(
                            children: [
                              if (showImages && product.imagePath != null)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: Image.file(
                                      File(product.imagePath!),
                                      width: 32,
                                      height: 32,
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (_, __, ___) =>
                                              const Icon(Icons.image, size: 32),
                                    ),
                                  ),
                                ),
                              Flexible(child: Text(product.name)),
                            ],
                          ),
                        ),
                        DataCell(Text(product.sku)),
                        DataCell(Text(product.barcode)),
                        DataCell(
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              productPriceLabel(
                                product: product,
                                displayCode: effectiveDisplayCurrency,
                                currencies: currencies,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Align(
                            alignment: Alignment.centerRight,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(productQtyLabel(product)),
                                if (product.isLowStock)
                                  const Padding(
                                    padding: EdgeInsets.only(left: 4),
                                    child: Icon(
                                      Icons.warning,
                                      size: 14,
                                      color: Colors.orange,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.label_outline, size: 18),
                                tooltip: t.tr('printLabels'),
                                onPressed: () => showLabelPrintDialog(
                                  context,
                                  ref,
                                  product,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit, size: 18),
                                onPressed: () async {
                                  await Navigator.of(context).pushNamed(
                                    Routes.productForm,
                                    arguments: product.id,
                                  );
                                  ref.invalidate(productListProvider);
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, size: 18),
                                onPressed: () async {
                                  final t = AppLocalizations.of(context);
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder:
                                        (ctx) => AlertDialog(
                                          title: Text(
                                            t.tr('confirmDeleteProduct'),
                                          ),
                                          content: Text(
                                            t.tr('confirmDeleteProductDesc'),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed:
                                                  () =>
                                                      Navigator.pop(ctx, false),
                                              child: Text(t.tr('cancel')),
                                            ),
                                            FilledButton(
                                              onPressed:
                                                  () =>
                                                      Navigator.pop(ctx, true),
                                              child: Text(t.tr('delete')),
                                            ),
                                          ],
                                        ),
                                  );
                                  if (confirmed == true) {
                                    await ref
                                        .read(productServiceProvider)
                                        .deactivate(product.id);
                                    ref.invalidate(productListProvider);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.formattedPrice,
    required this.onEdit,
    required this.onDelete,
    required this.onPrintLabel,
    required this.showImages,
  });

  final ProductEntity product;
  final String formattedPrice;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onPrintLabel;
  final bool showImages;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showImages)
              Expanded(
                flex: 3,
                child: Container(
                  color: cs.surfaceContainerHighest,
                  child:
                      product.imagePath != null
                          ? Image.file(
                            File(product.imagePath!),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _placeholder(cs),
                          )
                          : _placeholder(cs),
                ),
              ),
            Expanded(
              flex: showImages ? 2 : 3,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child:
                    showImages
                        ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.name,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formattedPrice,
                              style: TextStyle(
                                color: cs.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            Row(
                              children: [
                                Icon(
                                  Icons.inventory_2,
                                  size: 14,
                                  color:
                                      product.isLowStock
                                          ? Colors.orange
                                          : Colors.grey,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  productQtyLabel(product),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color:
                                        product.isLowStock
                                            ? Colors.orange
                                            : null,
                                  ),
                                ),
                                const Spacer(),
                                InkWell(
                                  onTap: onPrintLabel,
                                  child: const Icon(
                                    Icons.label_outline,
                                    size: 16,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                InkWell(
                                  onTap: onDelete,
                                  child: const Icon(
                                    Icons.delete_outline,
                                    size: 16,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        )
                        : Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    product.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formattedPrice,
                                    style: TextStyle(
                                      color: cs.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.inventory_2,
                                        size: 13,
                                        color:
                                            product.isLowStock
                                                ? Colors.orange
                                                : cs.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        productQtyLabel(product),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color:
                                              product.isLowStock
                                                  ? Colors.orange
                                                  : cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: onPrintLabel,
                              icon: const Icon(Icons.label_outline, size: 18),
                            ),
                            IconButton(
                              onPressed: onDelete,
                              icon: const Icon(Icons.delete_outline, size: 18),
                            ),
                          ],
                        ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(ColorScheme cs) {
    return Center(
      child: Icon(Icons.image_outlined, size: 40, color: cs.outline),
    );
  }
}
