import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../blocs/labour/employee_list_bloc.dart';
import '../../../blocs/labour/employee_salary_bloc.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/di/injection.dart';
import '../../../domain/entities/employee.dart';
import '../../../domain/enums/app_module_enums.dart';
import '../../../domain/enums/labour_enums.dart';
import '../../routes/route_paths.dart';
import '../../utils/auth_context.dart';
import '../../utils/user_permissions_context.dart';
import '../../widgets/app_extended_fab.dart';
import '../../widgets/dialogs/app_confirm_dialog.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/job_work/job_work_search_bar.dart';
import '../../widgets/labour/employee_filter_bar.dart';
import '../../widgets/labour/employee_list_tile.dart';
import '../../widgets/labour/employee_summary_card.dart';
import '../../widgets/labour/record_wage_payment_sheet.dart';
import '../../widgets/tile_options_menu.dart';

class EmployeesScreen extends StatefulWidget {
  const EmployeesScreen({super.key});

  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  final _searchController = TextEditingController();
  EmployeeSalaryBloc? _paymentBloc;
  EmployeeSalaryState? _paymentState;

  @override
  void dispose() {
    _searchController.dispose();
    _paymentBloc?.close();
    super.dispose();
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

  Future<void> _copyPhoneNumber(Employee employee) async {
    await Clipboard.setData(ClipboardData(text: employee.phone.trim()));
    if (!mounted) return;
    _showSnack(AppStrings.phoneNumberCopied);
  }

  Future<void> _closePaymentBloc() async {
    final bloc = _paymentBloc;
    _paymentBloc = null;
    _paymentState = null;
    await bloc?.close();
  }

  Future<bool> _prepareRecordPayment(Employee employee) async {
    final factoryId = readFactoryId(context);
    await _closePaymentBloc();

    if (!mounted) return false;
    if (factoryId == null) {
      _showSnack(AppStrings.wagePaymentLoadError, isError: true);
      return false;
    }

    final bloc = getIt<EmployeeSalaryBloc>();
    _paymentBloc = bloc;
    bloc.add(
      EmployeeSalaryWatchStarted(factoryId: factoryId, employeeId: employee.id),
    );

    try {
      var salaryState = bloc.state;
      if (salaryState.status != EmployeeSalaryStatus.loaded &&
          salaryState.status != EmployeeSalaryStatus.failure) {
        salaryState = await bloc.stream
            .firstWhere(
              (next) =>
                  next.status == EmployeeSalaryStatus.loaded ||
                  next.status == EmployeeSalaryStatus.failure,
            )
            .timeout(const Duration(seconds: 15));
      }

      if (!mounted) {
        await _closePaymentBloc();
        return false;
      }
      if (salaryState.status == EmployeeSalaryStatus.failure) {
        _showSnack(
          salaryState.errorMessage ?? AppStrings.wagePaymentLoadError,
          isError: true,
        );
        await _closePaymentBloc();
        return false;
      }
      if (!salaryState.canRecordPayment) {
        _showSnack(AppStrings.wageCycleClosedForPayment, isError: true);
        await _closePaymentBloc();
        return false;
      }

      _paymentState = salaryState;
      return true;
    } catch (_) {
      if (mounted) {
        _showSnack(AppStrings.wagePaymentLoadError, isError: true);
      }
      await _closePaymentBloc();
      return false;
    }
  }

  Future<void> _recordPayment(Employee employee) async {
    final bloc = _paymentBloc;
    final salaryState = _paymentState;
    if (bloc == null || salaryState == null) {
      _showSnack(AppStrings.wagePaymentLoadError, isError: true);
      return;
    }

    try {
      await RecordWagePaymentSheet.show(
        context,
        employee: salaryState.employee ?? employee,
        ledger: salaryState.ledger,
        salaryBloc: bloc,
      );

      if (!mounted) return;
      var resultState = bloc.state;
      if (resultState.actionStatus == EmployeeSalaryActionStatus.saving) {
        resultState = await bloc.stream
            .firstWhere(
              (next) =>
                  next.actionStatus == EmployeeSalaryActionStatus.success ||
                  next.actionStatus == EmployeeSalaryActionStatus.failure,
            )
            .timeout(const Duration(seconds: 20));
      }

      final message = resultState.snackbarMessage;
      if (message != null && mounted) {
        _showSnack(
          message,
          isError:
              resultState.actionStatus == EmployeeSalaryActionStatus.failure,
        );
      }
    } catch (_) {
      if (mounted) {
        _showSnack(AppStrings.wagePaymentLoadError, isError: true);
      }
    } finally {
      await _closePaymentBloc();
    }
  }

  List<TileMenuAction> _menuActionsFor(Employee employee) {
    final canEdit = context.userCanEdit(AppModule.labour);
    final canCreate = context.userCanCreate(AppModule.labour);
    final canDelete = context.userCanDelete(AppModule.labour);
    final actions = <TileMenuAction>[
      TileMenuAction(
        label: AppStrings.viewEmployee,
        icon: Icons.badge_outlined,
        onSelected: () => context.push(RoutePaths.employeeDetail(employee.id)),
      ),
    ];

    if (canEdit) {
      actions.add(
        TileMenuAction(
          label: AppStrings.editEmployee,
          icon: Icons.edit_outlined,
          onSelected: () => context.push(RoutePaths.employeeEdit(employee.id)),
        ),
      );
    }

    if (canCreate) {
      actions.add(
        TileMenuAction(
          label: AppStrings.recordWagePayment,
          icon: Icons.payments_outlined,
          prepare: () => _prepareRecordPayment(employee),
          onSelected: () => _recordPayment(employee),
        ),
      );
    }

    if (employee.isActive && canCreate) {
      actions.add(
        TileMenuAction(
          label: AppStrings.markAttendance,
          icon: Icons.fact_check_outlined,
          onSelected: () => context.push(RoutePaths.attendance),
        ),
      );
    }

    actions.add(
      TileMenuAction(
        label: AppStrings.monthlyLedgerHistory,
        icon: Icons.receipt_long_outlined,
        onSelected: () => context.push(RoutePaths.employeeLedgers(employee.id)),
      ),
    );

    if (employee.phone.trim().isNotEmpty) {
      actions.add(
        TileMenuAction(
          label: AppStrings.copyPhoneNumber,
          icon: Icons.copy_rounded,
          onSelected: () => _copyPhoneNumber(employee),
        ),
      );
    }

    if (canDelete) {
      actions.add(
        TileMenuAction(
          label: AppStrings.delete,
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onSelected: () => _confirmDelete(context, employee.id),
        ),
      );
    }

    return actions;
  }

  void _onSearchClear() {
    _searchController.clear();
    context.read<EmployeeListBloc>().add(const EmployeeListSearchChanged(''));
  }

  Future<void> _confirmDelete(BuildContext context, String employeeId) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: AppStrings.deleteEmployeeTitle,
      message: AppStrings.deleteEmployeeMessage,
      confirmLabel: AppStrings.delete,
      destructive: true,
    );
    if (confirmed == true && context.mounted) {
      context.read<EmployeeListBloc>().add(
        EmployeeListDeleteRequested(employeeId),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<EmployeeListBloc, EmployeeListState>(
      listenWhen: (prev, curr) =>
          prev.snackbarMessage != curr.snackbarMessage &&
          curr.snackbarMessage != null,
      listener: (context, state) {
        final message = state.snackbarMessage;
        if (message == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
        context.read<EmployeeListBloc>().add(
          const EmployeeListSnackbarCleared(),
        );
      },
      child: Scaffold(
        appBar: AppBar(
          title: BlocBuilder<EmployeeListBloc, EmployeeListState>(
            buildWhen: (prev, curr) =>
                prev.visibleEmployees.length != curr.visibleEmployees.length ||
                prev.filter != curr.filter,
            builder: (context, state) {
              final appBarForeground =
                  Theme.of(context).appBarTheme.foregroundColor ??
                  Theme.of(context).colorScheme.onSurface;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(AppStrings.factoryWorkers),
                  Text(
                    '${state.visibleEmployees.length} workers'
                    '${state.filter != EmployeeListFilter.active ? ' · ${state.filter.label}' : ''}',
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
          actions: [
            if (context.userCanView(AppModule.labour))
              IconButton(
                onPressed: () => context.push(RoutePaths.attendance),
                icon: const Icon(Icons.fact_check_outlined),
                tooltip: AppStrings.dailyAttendance,
              ),
          ],
        ),
        floatingActionButton: context.userCanCreate(AppModule.labour)
            ? AppExtendedFab(
                heroTag: 'fab-employees',
                onPressed: () => context.push(RoutePaths.employeesAdd),
                icon: Icons.person_add_alt_1_outlined,
                label: AppStrings.addEmployee,
              )
            : null,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BlocBuilder<EmployeeListBloc, EmployeeListState>(
              buildWhen: (prev, curr) =>
                  prev.employees != curr.employees ||
                  prev.status != curr.status,
              builder: (context, state) {
                if (state.status != EmployeeListStatus.loaded ||
                    state.employees.isEmpty) {
                  return const SizedBox.shrink();
                }

                return EmployeeSummaryCard(
                  totalCount: state.employees.length,
                  activeCount: state.activeCount,
                );
              },
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: JobWorkSearchBar(
                controller: _searchController,
                hintText: AppStrings.searchEmployees,
                onChanged: (value) => context.read<EmployeeListBloc>().add(
                  EmployeeListSearchChanged(value),
                ),
                onClear: _onSearchClear,
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: BlocBuilder<EmployeeListBloc, EmployeeListState>(
                buildWhen: (prev, curr) => prev.filter != curr.filter,
                builder: (context, state) {
                  return EmployeeFilterBar(
                    selected: state.filter,
                    onChanged: (filter) => context.read<EmployeeListBloc>().add(
                      EmployeeListFilterChanged(filter),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: BlocBuilder<EmployeeListBloc, EmployeeListState>(
                builder: (context, state) {
                  if (state.status == EmployeeListStatus.loading &&
                      state.employees.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (state.status == EmployeeListStatus.failure) {
                    return EmptyStateView(
                      icon: Icons.error_outline,
                      title: AppStrings.employeesLoadError,
                      subtitle: state.errorMessage,
                      action: ElevatedButton(
                        onPressed: () {
                          final factoryId = readFactoryId(context);
                          if (factoryId != null) {
                            context.read<EmployeeListBloc>().add(
                              EmployeeListWatchStarted(factoryId),
                            );
                          }
                        },
                        child: const Text(AppStrings.retry),
                      ),
                    );
                  }

                  if (state.visibleEmployees.isEmpty) {
                    final filteredOut =
                        state.employees.isNotEmpty ||
                        state.searchQuery.isNotEmpty ||
                        state.filter != EmployeeListFilter.active;

                    return EmptyStateView(
                      icon: Icons.groups_outlined,
                      title: filteredOut
                          ? AppStrings.noEmployeesFound
                          : AppStrings.noEmployeesYet,
                      subtitle: filteredOut
                          ? AppStrings.tryDifferentSearch
                          : AppStrings.noEmployeesHint,
                      action:
                          !filteredOut &&
                              context.userCanCreate(AppModule.labour)
                          ? FilledButton.icon(
                              onPressed: () =>
                                  context.push(RoutePaths.employeesAdd),
                              icon: const Icon(Icons.person_add_alt_1_outlined),
                              label: const Text(AppStrings.addEmployee),
                            )
                          : null,
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: () async {
                      final factoryId = readFactoryId(context);
                      if (factoryId == null) return;
                      context.read<EmployeeListBloc>().add(
                        EmployeeListWatchStarted(factoryId),
                      );
                    },
                    child: ListView.builder(
                      padding: const EdgeInsets.only(top: 4, bottom: 88),
                      itemCount: state.visibleEmployees.length,
                      itemBuilder: (context, index) {
                        final employee = state.visibleEmployees[index];
                        return EmployeeListTile(
                          employee: employee,
                          isBusy: state.deletingEmployeeId == employee.id,
                          menuActions: _menuActionsFor(employee),
                          onTap: () => context.push(
                            RoutePaths.employeeDetail(employee.id),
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
