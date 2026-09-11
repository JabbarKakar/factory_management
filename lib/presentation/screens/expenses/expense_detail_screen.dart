import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../blocs/expense/expense_detail_bloc.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/di/injection.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/employee_repository.dart';
import '../../../data/repositories/expense_repository.dart';
import '../../../data/repositories/supplier_repository.dart';
import '../../../domain/entities/expense.dart';
import '../../../domain/entities/expense_payment.dart';
import '../../../domain/enums/app_module_enums.dart';
import '../../routes/route_paths.dart';
import '../../utils/user_permissions_context.dart';
import '../../widgets/dialogs/app_confirm_dialog.dart';
import '../../widgets/expenses/expense_detail_hero.dart';
import '../../widgets/expenses/expense_payment_history_section.dart';
import '../../widgets/expenses/record_expense_payment_dialog.dart';
import '../../widgets/job_work/job_work_detail_row.dart';
import '../../widgets/job_work/job_work_detail_section.dart';

class ExpenseDetailScreen extends StatelessWidget {
  const ExpenseDetailScreen({required this.expenseId, super.key});

  final String expenseId;

  Future<void> _openEdit(BuildContext context) async {
    await context.push<bool>(RoutePaths.expenseEdit(expenseId));
  }

  Future<void> _recordPayment(BuildContext context, Expense expense) async {
    if (expense.effectiveDueAmount <= 0.005) return;
    await RecordExpensePaymentDialog.show(context, expense: expense);
  }

  Future<void> _editPayment(
    BuildContext context, {
    required Expense expense,
    required ExpensePayment payment,
  }) async {
    if (payment.isPostedFromWorkerWage) return;
    await RecordExpensePaymentDialog.show(
      context,
      expense: expense,
      existingPayment: payment,
    );
  }

  Future<void> _deletePayment(
    BuildContext context,
    ExpensePayment payment,
  ) async {
    if (payment.isPostedFromWorkerWage) return;
    final confirmed = await AppConfirmDialog.show(
      context,
      title: AppStrings.deletePaymentTitle,
      message: AppStrings.deleteExpensePaymentMessage,
      confirmLabel: AppStrings.delete,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    try {
      await getIt<ExpenseRepository>().deleteExpensePayment(payment.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.paymentDeleted)),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_errorMessage(error)),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _deleteExpense(
    BuildContext context, {
    required Expense expense,
  }) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: AppStrings.deleteExpenseTitle,
      message: expense.isPostedFromWorkerWage
          ? AppStrings.deleteWorkerWageExpenseMessage
          : AppStrings.deleteExpenseMessage,
      confirmLabel: AppStrings.delete,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    context.read<ExpenseDetailBloc>().add(
          ExpenseDetailDeleteRequested(expense.id),
        );
  }

  String _errorMessage(Object error) {
    return error
        .toString()
        .replaceFirst('Exception: ', '')
        .replaceFirst('Bad state: ', '');
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExpenseDetailBloc, ExpenseDetailState>(
      listenWhen: (previous, current) =>
          current.status == ExpenseDetailStatus.deleted ||
          (current.errorMessage != null &&
              current.errorMessage != previous.errorMessage),
      listener: (context, state) {
        if (state.status == ExpenseDetailStatus.deleted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text(AppStrings.expenseDeleted)),
          );
          if (context.canPop()) {
            context.pop();
          }
          return;
        }
        if (state.errorMessage != null &&
            state.status != ExpenseDetailStatus.failure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
      },
      builder: (context, state) {
        if (state.status == ExpenseDetailStatus.loading ||
            state.status == ExpenseDetailStatus.initial) {
          return Scaffold(
            appBar: AppBar(title: const Text(AppStrings.expenseDetails)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        final expense = state.expense;
        if (expense == null || state.status == ExpenseDetailStatus.failure) {
          return Scaffold(
            appBar: AppBar(title: const Text(AppStrings.expenseDetails)),
            body: Center(
              child: Text(
                state.errorMessage ?? AppStrings.expenseNotFound,
              ),
            ),
          );
        }

        final canEdit = context.userCanEdit(AppModule.expenses);
        final canDelete = context.userCanDelete(AppModule.expenses);
        final isDeleting = state.status == ExpenseDetailStatus.deleting;
        final canRecord = canEdit &&
            !expense.isPostedFromWorkerWage &&
            expense.effectiveDueAmount > 0.005;
        final canCorrectPayments = canEdit && state.payments.isNotEmpty;
        final hasOptionalDetails =
            (expense.payeeName != null &&
                expense.payeeName!.trim().isNotEmpty) ||
            (expense.supplierId != null && expense.supplierId!.isNotEmpty) ||
            (expense.billNumber != null &&
                expense.billNumber!.trim().isNotEmpty) ||
            (expense.employeeId != null && expense.employeeId!.isNotEmpty) ||
            (expense.notes != null && expense.notes!.trim().isNotEmpty);

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(AppStrings.expenseDetails),
                Text(
                  expense.expenseNumber,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: (Theme.of(context).appBarTheme.foregroundColor ??
                                Theme.of(context).colorScheme.onSurface)
                            .withValues(alpha: 0.78),
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                      ),
                ),
              ],
            ),
            actions: [
              if (canEdit)
                IconButton(
                  onPressed: isDeleting ? null : () => _openEdit(context),
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: AppStrings.editExpense,
                ),
              if (canDelete)
                IconButton(
                  onPressed: isDeleting
                      ? null
                      : () => _deleteExpense(
                            context,
                            expense: expense,
                          ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: AppStrings.delete,
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              ExpenseDetailHero(expense: expense),
              if (expense.isPostedFromWorkerWage)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .primaryContainer
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.groups_outlined,
                          size: 20,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            AppStrings.workerWageExpenseNote,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  fontSize: 11,
                                  height: 1.35,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              JobWorkDetailSection(
                title: AppStrings.expenseDetails,
                icon: Icons.receipt_outlined,
                child: JobWorkDetailRows(
                  rows: [
                    JobWorkDetailRow(
                      label: AppStrings.expenseNumber,
                      value: expense.expenseNumber,
                      bold: true,
                    ),
                    JobWorkDetailRow(
                      label: AppStrings.expenseDate,
                      value: DateFormat.yMMMd().format(expense.expenseDate),
                    ),
                    JobWorkDetailRow(
                      label: AppStrings.expenseCategory,
                      value: expense.category.label,
                    ),
                    JobWorkDetailRow(
                      label: AppStrings.description,
                      value: expense.description,
                    ),
                    JobWorkDetailRow(
                      label: AppStrings.totalAmountLabel,
                      value: Formatters.currencyPkr(expense.amount),
                      bold: true,
                    ),
                    JobWorkDetailRow(
                      label: AppStrings.amountPaid,
                      value: Formatters.currencyPkr(expense.paidAmount),
                    ),
                    JobWorkDetailRow(
                      label: AppStrings.amountDue,
                      value: Formatters.currencyPkr(expense.effectiveDueAmount),
                      bold: expense.effectiveDueAmount > 0.005,
                      highlight: expense.effectiveDueAmount > 0.005,
                    ),
                    JobWorkDetailRow(
                      label: AppStrings.paymentStatus,
                      value: expense.paymentStatus.label,
                    ),
                    JobWorkDetailRow(
                      label: AppStrings.paymentMethod,
                      value: expense.paymentMethod.label,
                    ),
                    JobWorkDetailRow(
                      label: 'Recorded',
                      value: DateFormat.yMMMd().format(expense.createdAt),
                    ),
                    if (expense.updatedAt != null)
                      JobWorkDetailRow(
                        label: 'Updated',
                        value: DateFormat.yMMMd().format(expense.updatedAt!),
                      ),
                  ],
                ),
              ),
              ExpensePaymentHistorySection(
                expense: expense,
                payments: state.payments,
                paymentsError: state.paymentsError,
                canCorrect: canCorrectPayments && !isDeleting,
                canRecord: canRecord && !isDeleting,
                onRecord: canRecord && !isDeleting
                    ? () => _recordPayment(context, expense)
                    : null,
                onEdit: canCorrectPayments && !isDeleting
                    ? (payment) => _editPayment(
                          context,
                          expense: expense,
                          payment: payment,
                        )
                    : null,
                onDelete: canCorrectPayments && !isDeleting
                    ? (payment) => _deletePayment(context, payment)
                    : null,
              ),
              if (hasOptionalDetails)
                JobWorkDetailSection(
                  title: AppStrings.optionalDetails,
                  icon: Icons.notes_outlined,
                  child: JobWorkDetailRows(
                    rows: [
                      if (expense.payeeName != null &&
                          expense.payeeName!.trim().isNotEmpty)
                        JobWorkDetailRow(
                          label: AppStrings.payeeName,
                          value: expense.payeeName!,
                        ),
                      if (expense.supplierId != null &&
                          expense.supplierId!.isNotEmpty)
                        JobWorkDetailRow(
                          label: AppStrings.supplierVendor,
                          valueWidget: _LinkedSupplierValue(
                            supplierId: expense.supplierId!,
                            fallbackName: expense.payeeName,
                          ),
                        ),
                      if (expense.billNumber != null &&
                          expense.billNumber!.trim().isNotEmpty)
                        JobWorkDetailRow(
                          label: AppStrings.billNumber,
                          value: expense.billNumber!,
                        ),
                      if (expense.employeeId != null &&
                          expense.employeeId!.isNotEmpty)
                        JobWorkDetailRow(
                          label: AppStrings.workerWageExpenseChip,
                          valueWidget: _LinkedEmployeeValue(
                            employeeId: expense.employeeId!,
                          ),
                        ),
                      if (expense.notes != null &&
                          expense.notes!.trim().isNotEmpty)
                        JobWorkDetailRow(
                          label: AppStrings.notes,
                          value: expense.notes!,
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
}

class _LinkedSupplierValue extends StatelessWidget {
  const _LinkedSupplierValue({
    required this.supplierId,
    this.fallbackName,
  });

  final String supplierId;
  final String? fallbackName;

  @override
  Widget build(BuildContext context) {
    final canOpen = context.userCanView(AppModule.suppliers);

    return FutureBuilder(
      future: getIt<SupplierRepository>().getSupplier(supplierId),
      builder: (context, snapshot) {
        final name = snapshot.data?.name.trim();
        final label = (name != null && name.isNotEmpty)
            ? name
            : (fallbackName != null && fallbackName!.trim().isNotEmpty)
                ? fallbackName!
                : AppStrings.supplierVendor;

        if (!canOpen) {
          return Text(
            label,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
          );
        }

        return InkWell(
          onTap: () => context.push(RoutePaths.supplierDetail(supplierId)),
          child: Text(
            label,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.primary,
                ),
          ),
        );
      },
    );
  }
}

class _LinkedEmployeeValue extends StatelessWidget {
  const _LinkedEmployeeValue({required this.employeeId});

  final String employeeId;

  @override
  Widget build(BuildContext context) {
    final canOpen = context.userCanView(AppModule.labour);

    return FutureBuilder(
      future: getIt<EmployeeRepository>().getEmployee(employeeId),
      builder: (context, snapshot) {
        final name = snapshot.data?.fullName.trim();
        final label = (name != null && name.isNotEmpty)
            ? name
            : AppStrings.workerWageExpenseChip;

        if (!canOpen) {
          return Text(
            label,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
          );
        }

        return InkWell(
          onTap: () => context.push(RoutePaths.employeeDetail(employeeId)),
          child: Text(
            label,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.primary,
                ),
          ),
        );
      },
    );
  }
}
