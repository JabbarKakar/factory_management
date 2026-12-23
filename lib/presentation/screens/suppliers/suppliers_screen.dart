import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../blocs/supplier/supplier_list_bloc.dart';
import '../../../core/constants/app_strings.dart';
import '../../../domain/entities/supplier.dart';
import '../../../domain/enums/app_module_enums.dart';
import '../../../domain/enums/raw_material_enums.dart';
import '../../../domain/enums/supplier_enums.dart';
import '../../routes/route_paths.dart';
import '../../utils/auth_context.dart';
import '../../utils/user_permissions_context.dart';
import '../../widgets/app_extended_fab.dart';
import '../../widgets/dialogs/app_bottom_sheet.dart';
import '../../widgets/dialogs/app_confirm_dialog.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/job_work/job_work_search_bar.dart';
import '../../widgets/suppliers/supplier_filter_bar.dart';
import '../../widgets/suppliers/supplier_list_tile.dart';
import '../../widgets/suppliers/supplier_summary_card.dart';
import '../../widgets/tile_options_menu.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchClear() {
    _searchController.clear();
    context.read<SupplierListBloc>().add(const SupplierListSearchChanged(''));
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  Future<void> _copyPhoneNumber(Supplier supplier) async {
    await Clipboard.setData(ClipboardData(text: supplier.phone.trim()));
    if (!mounted) return;
    _showSnack(AppStrings.phoneNumberCopied);
  }

  Future<void> _confirmDelete(BuildContext context, String supplierId) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: AppStrings.deleteSupplierTitle,
      message: AppStrings.deleteSupplierMessage,
      confirmLabel: AppStrings.delete,
      destructive: true,
    );
    if (confirmed == true && context.mounted) {
      context.read<SupplierListBloc>().add(
        SupplierListDeleteRequested(supplierId),
      );
    }
  }

  void _showMaterialPicker(Supplier supplier) {
    AppBottomSheet.show<void>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppBottomSheet(
            title: AppStrings.selectMaterialForStockIn,
            icon: Icons.inventory_2_outlined,
            child: const SizedBox.shrink(),
          ),
          ...RawMaterialType.values.map(
            (materialType) => AppBottomSheetListTile(
              title: materialType.label,
              subtitle: materialType.unit.label,
              leadingIcon: Icons.inventory_2_outlined,
              onTap: () {
                Navigator.pop(context);
                context.push(
                  RoutePaths.rawMaterialStockIn(
                    materialType.name,
                    supplierId: supplier.id,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  List<TileMenuAction> _menuActionsFor(Supplier supplier) {
    final canEdit = context.userCanEdit(AppModule.suppliers);
    final canDelete = context.userCanDelete(AppModule.suppliers);
    final canRecordPurchase = context.userCanCreate(AppModule.expenses);
    final canStockIn = context.userCanCreate(AppModule.rawMaterials);
    final actions = <TileMenuAction>[
      TileMenuAction(
        label: AppStrings.viewSupplier,
        icon: Icons.storefront_outlined,
        onSelected: () => context.push(RoutePaths.supplierDetail(supplier.id)),
      ),
    ];

    if (canEdit) {
      actions.add(
        TileMenuAction(
          label: AppStrings.editSupplier,
          icon: Icons.edit_outlined,
          onSelected: () => context.push(RoutePaths.supplierEdit(supplier.id)),
        ),
      );
    }

    if (canRecordPurchase) {
      actions.add(
        TileMenuAction(
          label: AppStrings.recordPurchase,
          icon: Icons.add_shopping_cart_outlined,
          onSelected: () => context.push(
            RoutePaths.expensesAddForSupplier(
              supplierId: supplier.id,
              payeeName: supplier.name,
            ),
          ),
        ),
      );
    }

    if (canStockIn) {
      actions.add(
        TileMenuAction(
          label: AppStrings.stockIn,
          icon: Icons.inventory_2_outlined,
          onSelected: () => _showMaterialPicker(supplier),
        ),
      );
    }

    actions.add(
      TileMenuAction(
        label: AppStrings.viewSupplierStatement,
        icon: Icons.receipt_long_outlined,
        onSelected: () =>
            context.push(RoutePaths.supplierStatement(supplier.id)),
      ),
    );

    if (supplier.phone.trim().isNotEmpty) {
      actions.add(
        TileMenuAction(
          label: AppStrings.copyPhoneNumber,
          icon: Icons.copy_rounded,
          onSelected: () => _copyPhoneNumber(supplier),
        ),
      );
    }

    if (canDelete) {
      actions.add(
        TileMenuAction(
          label: AppStrings.delete,
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onSelected: () => _confirmDelete(context, supplier.id),
        ),
      );
    }

    return actions;
  }

  int _countForType(List<Supplier> suppliers, SupplierType type) {
    return suppliers.where((s) => s.supplierType == type).length;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SupplierListBloc, SupplierListState>(
      listenWhen: (prev, curr) =>
          prev.snackbarMessage != curr.snackbarMessage &&
          curr.snackbarMessage != null,
      listener: (context, state) {
        final message = state.snackbarMessage;
        if (message == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
        context.read<SupplierListBloc>().add(
          const SupplierListSnackbarCleared(),
        );
      },
      child: Scaffold(
        appBar: AppBar(
          title: BlocBuilder<SupplierListBloc, SupplierListState>(
            buildWhen: (prev, curr) =>
                prev.visibleSuppliers.length != curr.visibleSuppliers.length ||
                prev.supplierTypeFilter != curr.supplierTypeFilter,
            builder: (context, state) {
              final appBarForeground =
                  Theme.of(context).appBarTheme.foregroundColor ??
                  Theme.of(context).colorScheme.onSurface;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(AppStrings.suppliers),
                  Text(
                    '${state.visibleSuppliers.length} suppliers'
                    '${state.supplierTypeFilter != null ? ' · ${state.supplierTypeFilter!.label}' : ''}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: appBarForeground.withValues(alpha: 0.78),
                      fontWeight: FontWeight.w500,
                      fontSize: 11,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        floatingActionButton: context.userCanCreate(AppModule.suppliers)
            ? AppExtendedFab(
                heroTag: 'fab-suppliers',
                onPressed: () => context.push(RoutePaths.suppliersAdd),
                icon: Icons.add_business_outlined,
                label: AppStrings.addSupplier,
              )
            : null,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BlocBuilder<SupplierListBloc, SupplierListState>(
              buildWhen: (prev, curr) =>
                  prev.suppliers != curr.suppliers ||
                  prev.supplierTypeFilter != curr.supplierTypeFilter ||
                  prev.status != curr.status,
              builder: (context, state) {
                if (state.status != SupplierListStatus.loaded ||
                    state.suppliers.isEmpty) {
                  return const SizedBox.shrink();
                }

                final marbleCount = _countForType(
                  state.suppliers,
                  SupplierType.marbleBlockSlab,
                );
                final filteredCount = state.supplierTypeFilter != null
                    ? _countForType(state.suppliers, state.supplierTypeFilter!)
                    : null;

                return SupplierSummaryCard(
                  totalCount: state.suppliers.length,
                  marbleVendorCount: marbleCount,
                  typeFilter: state.supplierTypeFilter,
                  filteredCount: filteredCount,
                );
              },
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: JobWorkSearchBar(
                controller: _searchController,
                hintText: AppStrings.searchSuppliers,
                onChanged: (value) => context.read<SupplierListBloc>().add(
                  SupplierListSearchChanged(value),
                ),
                onClear: _onSearchClear,
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: BlocBuilder<SupplierListBloc, SupplierListState>(
                buildWhen: (prev, curr) =>
                    prev.supplierTypeFilter != curr.supplierTypeFilter,
                builder: (context, state) {
                  return SupplierFilterBar(
                    selected: state.supplierTypeFilter,
                    onChanged: (type) => context.read<SupplierListBloc>().add(
                      SupplierListFilterChanged(type),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: BlocBuilder<SupplierListBloc, SupplierListState>(
                builder: (context, state) {
                  if (state.status == SupplierListStatus.loading &&
                      state.suppliers.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (state.status == SupplierListStatus.failure) {
                    return EmptyStateView(
                      icon: Icons.error_outline,
                      title: AppStrings.suppliersLoadError,
                      subtitle: state.errorMessage,
                      action: ElevatedButton(
                        onPressed: () {
                          final factoryId = readFactoryId(context);
                          if (factoryId != null) {
                            context.read<SupplierListBloc>().add(
                              SupplierListWatchStarted(factoryId),
                            );
                          }
                        },
                        child: const Text(AppStrings.retry),
                      ),
                    );
                  }

                  if (state.visibleSuppliers.isEmpty) {
                    return EmptyStateView(
                      icon: Icons.local_shipping_outlined,
                      title:
                          state.searchQuery.isNotEmpty ||
                              state.supplierTypeFilter != null
                          ? AppStrings.noSuppliersFound
                          : AppStrings.noSuppliersYet,
                      subtitle:
                          state.searchQuery.isNotEmpty ||
                              state.supplierTypeFilter != null
                          ? AppStrings.tryDifferentSearch
                          : AppStrings.addFirstSupplier,
                      action:
                          state.searchQuery.isEmpty &&
                              state.supplierTypeFilter == null
                          ? ElevatedButton.icon(
                              onPressed: () =>
                                  context.push(RoutePaths.suppliersAdd),
                              icon: const Icon(Icons.add),
                              label: const Text(AppStrings.addSupplier),
                            )
                          : null,
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: () async {
                      final factoryId = readFactoryId(context);
                      if (factoryId == null) return;
                      context.read<SupplierListBloc>().add(
                        SupplierListWatchStarted(factoryId),
                      );
                    },
                    child: ListView.builder(
                      padding: const EdgeInsets.only(top: 4, bottom: 84),
                      itemCount: state.visibleSuppliers.length,
                      itemBuilder: (context, index) {
                        final supplier = state.visibleSuppliers[index];
                        return SupplierListTile(
                          supplier: supplier,
                          isBusy: state.deletingSupplierId == supplier.id,
                          menuActions: _menuActionsFor(supplier),
                          onTap: () => context.push(
                            RoutePaths.supplierDetail(supplier.id),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
