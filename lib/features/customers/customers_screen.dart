import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/auth/permissions.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/features/shared/app_shell.dart';

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customerListProvider);
    final t = AppLocalizations.of(context);
    final canManage = roleCan(
      ref.watch(currentUserProvider)?.role,
      Permission.manageCustomers,
    );

    return AppShell(
      currentRoute: Routes.customers,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 800;

                final addButton = FilledButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).pushNamed(Routes.customerForm);
                    ref.invalidate(customerListProvider);
                  },
                  icon: const Icon(Icons.person_add),
                  label: Text(t.tr('addCustomer')),
                );

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.tr('customers'),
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
                          hintText: t.tr('searchCustomers'),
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
                      t.tr('customers'),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: 280,
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: t.tr('searchCustomers'),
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
          Expanded(
            child: customersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('${t.tr('error')}: $e')),
              data: (customers) {
                final filtered =
                    _search.isEmpty
                        ? customers
                        : customers
                            .where(
                              (c) =>
                                  c.name.toLowerCase().contains(_search) ||
                                  (c.phone?.toLowerCase().contains(_search) ??
                                      false),
                            )
                            .toList();

                if (filtered.isEmpty) {
                  return Center(child: Text(t.tr('noCustomers')));
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: LayoutBuilder(
                    builder:
                        (context, constraints) => SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: constraints.maxWidth,
                            ),
                            child: DataTable(
                              columns: [
                                const DataColumn(label: Text('#')),
                                DataColumn(label: Text(t.tr('name'))),
                                DataColumn(label: Text(t.tr('phone'))),
                                DataColumn(label: Text(t.tr('email'))),
                                DataColumn(
                                  label: Text(t.tr('creditLimit')),
                                  numeric: true,
                                ),
                                DataColumn(label: Text(t.tr('actions'))),
                              ],
                              rows: List.generate(filtered.length, (i) {
                                final c = filtered[i];
                                return DataRow(
                                  cells: [
                                    DataCell(Text('${i + 1}')),
                                    DataCell(Text(c.name)),
                                    DataCell(Text(c.phone ?? '–')),
                                    DataCell(Text(c.email ?? '–')),
                                    DataCell(
                                      Text(
                                        c.creditLimit?.toStringAsFixed(2) ??
                                            '–',
                                      ),
                                    ),
                                    DataCell(
                                      canManage
                                          ? Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.edit,
                                                  size: 18,
                                                ),
                                                onPressed: () async {
                                                  await Navigator.of(
                                                    context,
                                                  ).pushNamed(
                                                    Routes.customerForm,
                                                    arguments: c.id,
                                                  );
                                                  ref.invalidate(
                                                    customerListProvider,
                                                  );
                                                },
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.delete,
                                                  size: 18,
                                                ),
                                                onPressed: () async {
                                                  await ref
                                                      .read(
                                                        customerServiceProvider,
                                                      )
                                                      .delete(c.id);
                                                  ref.invalidate(
                                                    customerListProvider,
                                                  );
                                                },
                                              ),
                                            ],
                                          )
                                          : const SizedBox.shrink(),
                                    ),
                                  ],
                                );
                              }),
                            ),
                          ),
                        ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
