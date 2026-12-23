import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../blocs/supplier/supplier_form_bloc.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/di/injection.dart';
import '../../../data/repositories/supplier_repository.dart';
import '../../../domain/entities/supplier.dart';
import '../../../domain/enums/app_module_enums.dart';
import '../../../domain/enums/raw_material_enums.dart';
import '../../routes/route_paths.dart';
import '../../utils/user_permissions_context.dart';
import '../../widgets/dialogs/app_bottom_sheet.dart';
import '../../widgets/dialogs/app_confirm_dialog.dart';
import '../../widgets/job_work/job_work_detail_row.dart';
import '../../widgets/job_work/job_work_detail_section.dart';
import '../../widgets/suppliers/supplier_actions_bar.dart';
import '../../widgets/suppliers/supplier_detail_hero.dart';
import '../../widgets/suppliers/supplier_purchases_section.dart';

class SupplierDetailScreen extends StatelessWidget {
  const SupplierDetailScreen({required this.supplierId, super.key});

  final String supplierId;

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: AppStrings.deleteSupplierTitle,
      message: AppStrings.deleteSupplierMessage,
      confirmLabel: AppStrings.delete,
      destructive: true,
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await getIt<SupplierRepository>().deleteSupplier(supplierId);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(AppStrings.supplierDeleted)));
      if (context.canPop()) {
        context.pop();
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Could not delete supplier. Please try again.'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SupplierFormBloc, SupplierFormState>(
      builder: (context, state) {
        if (state.status == SupplierFormStatus.loading ||
            state.status == SupplierFormStatus.initial) {
          return Scaffold(
            appBar: AppBar(title: const Text(AppStrings.supplierDetails)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        if (state.supplier == null) {
          return Scaffold(
            appBar: AppBar(title: const Text(AppStrings.supplierDetails)),
            body: Center(
              child: Text(state.errorMessage ?? AppStrings.supplierNotFound),
            ),
          );
        }

        final supplier = state.supplier!;
        final canRecordPurchase = context.userCanCreate(AppModule.expenses);
        final canStockIn = context.userCanCreate(AppModule.rawMaterials);

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(AppStrings.supplierDetails),
                Text(
                  supplier.name,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color:
                        (Theme.of(context).appBarTheme.foregroundColor ??
                                Theme.of(context).colorScheme.onSurface)
                            .withValues(alpha: 0.78),
                    fontWeight: FontWeight.w500,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: () =>
                    context.push(RoutePaths.supplierStatement(supplier.id)),
                icon: const Icon(Icons.receipt_long_outlined),
                tooltip: AppStrings.supplierStatement,
              ),
              if (context.userCanEdit(AppModule.suppliers))
                IconButton(
                  onPressed: () =>
                      context.push(RoutePaths.supplierEdit(supplier.id)),
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: AppStrings.editSupplier,
                ),
              if (context.userCanDelete(AppModule.suppliers))
                IconButton(
                  onPressed: () => _confirmDelete(context),
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: AppStrings.delete,
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              SupplierDetailHero(supplier: supplier),
              SupplierActionsBar(
                canRecordPurchase: canRecordPurchase,
                canStockIn: canStockIn,
                onRecordPurchase: () => context.push(
                  RoutePaths.expensesAddForSupplier(
                    supplierId: supplier.id,
                    payeeName: supplier.name,
                  ),
                ),
                onStockIn: () => _showMaterialPicker(context, supplier),
                onViewStatement: () =>
                    context.push(RoutePaths.supplierStatement(supplier.id)),
              ),
              SupplierPurchasesSection(supplierId: supplier.id),
              JobWorkDetailSection(
                title: AppStrings.contactInformation,
                icon: Icons.contact_phone_outlined,
                child: JobWorkDetailRows(
                  rows: [
                    JobWorkDetailRow(
                      label: AppStrings.phone,
                      value: supplier.phone,
                    ),
                    if (supplier.phoneSecondary != null)
                      JobWorkDetailRow(
                        label: AppStrings.secondaryPhone,
                        value: supplier.phoneSecondary!,
                      ),
                    if (supplier.contactPersonName != null)
                      JobWorkDetailRow(
                        label: AppStrings.contactPerson,
                        value: supplier.contactPersonName!,
                      ),
                    if (supplier.city != null)
                      JobWorkDetailRow(
                        label: AppStrings.city,
                        value: supplier.city!,
                      ),
                    if (supplier.address != null)
                      JobWorkDetailRow(
                        label: AppStrings.address,
                        value: supplier.address!,
                      ),
                  ],
                ),
              ),
              JobWorkDetailSection(
                title: AppStrings.supplierInformation,
                icon: Icons.info_outline,
                child: JobWorkDetailRows(
                  rows: [
                    JobWorkDetailRow(
                      label: AppStrings.paymentTerms,
                      value: supplier.paymentTerms.label,
                    ),
                    if (supplier.cnicNtn != null)
                      JobWorkDetailRow(
                        label: AppStrings.cnicNtn,
                        value: supplier.cnicNtn!,
                      ),
                    if (supplier.materialsSupplied != null)
                      JobWorkDetailRow(
                        label: AppStrings.materialsSupplied,
                        value: supplier.materialsSupplied!,
                      ),
                    if (supplier.notes != null)
                      JobWorkDetailRow(
                        label: AppStrings.notes,
                        value: supplier.notes!,
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showMaterialPicker(BuildContext context, Supplier supplier) {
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
}
