import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../data/repositories/employee_salary_repository.dart';
import '../../data/repositories/expense_repository.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_payment.dart';

part 'expense_detail_event.dart';
part 'expense_detail_state.dart';

class ExpenseDetailBloc extends Bloc<ExpenseDetailEvent, ExpenseDetailState> {
  ExpenseDetailBloc({
    required ExpenseRepository repository,
    EmployeeSalaryRepository? salaryRepository,
  })  : _repository = repository,
        _salaryRepository = salaryRepository,
        super(const ExpenseDetailState()) {
    on<ExpenseDetailWatchStarted>(_onWatchStarted);
    on<ExpenseDetailWatchStopped>(_onWatchStopped);
    on<ExpenseDetailDeleteRequested>(_onDeleteRequested);
    on<_ExpenseDetailExpenseUpdated>(_onExpenseUpdated);
    on<_ExpenseDetailPaymentsUpdated>(_onPaymentsUpdated);
    on<_ExpenseDetailStreamFailed>(_onStreamFailed);
  }

  final ExpenseRepository _repository;
  final EmployeeSalaryRepository? _salaryRepository;
  StreamSubscription<Expense?>? _expenseSubscription;
  StreamSubscription<List<ExpensePayment>>? _paymentsSubscription;
  String? _paymentsWatchKey;
  String? _syncedWageExpenseKey;
  bool _wageExpenseSyncInFlight = false;

  Future<void> _onWatchStarted(
    ExpenseDetailWatchStarted event,
    Emitter<ExpenseDetailState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ExpenseDetailStatus.loading,
        expenseId: event.expenseId,
      ),
    );

    await _expenseSubscription?.cancel();
    await _paymentsSubscription?.cancel();
    _expenseSubscription = null;
    _paymentsSubscription = null;
    _paymentsWatchKey = null;

    _expenseSubscription = _repository.watchExpense(event.expenseId).listen(
          (expense) => add(_ExpenseDetailExpenseUpdated(expense)),
          onError: (_) => add(
            const _ExpenseDetailStreamFailed(
              'Could not load expense details.',
            ),
          ),
        );
  }

  Future<void> _onWatchStopped(
    ExpenseDetailWatchStopped event,
    Emitter<ExpenseDetailState> emit,
  ) async {
    await _expenseSubscription?.cancel();
    await _paymentsSubscription?.cancel();
    _expenseSubscription = null;
    _paymentsSubscription = null;
    _paymentsWatchKey = null;
  }

  Future<void> _onDeleteRequested(
    ExpenseDetailDeleteRequested event,
    Emitter<ExpenseDetailState> emit,
  ) async {
    emit(state.copyWith(status: ExpenseDetailStatus.deleting));
    try {
      await _repository.deleteExpense(event.expenseId);
      await _expenseSubscription?.cancel();
      await _paymentsSubscription?.cancel();
      _expenseSubscription = null;
      _paymentsSubscription = null;
      _paymentsWatchKey = null;
      emit(state.copyWith(status: ExpenseDetailStatus.deleted));
    } catch (_) {
      emit(
        state.copyWith(
          status: ExpenseDetailStatus.loaded,
          errorMessage: 'Could not delete expense.',
        ),
      );
    }
  }

  void _onExpenseUpdated(
    _ExpenseDetailExpenseUpdated event,
    Emitter<ExpenseDetailState> emit,
  ) {
    if (event.expense == null) {
      if (state.status == ExpenseDetailStatus.deleting ||
          state.status == ExpenseDetailStatus.deleted) {
        return;
      }
      if (state.expense != null) {
        emit(state.copyWith(status: ExpenseDetailStatus.deleted));
        return;
      }
      emit(
        state.copyWith(
          status: ExpenseDetailStatus.failure,
          errorMessage: 'Expense not found.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: ExpenseDetailStatus.loaded,
        expense: event.expense,
        errorMessage: null,
        paymentsError: state.paymentsError,
      ),
    );
    _watchPayments(event.expense!);
    _syncWageExpenseIfNeeded(event.expense!);
  }

  void _syncWageExpenseIfNeeded(Expense expense) {
    final salaryRepository = _salaryRepository;
    if (salaryRepository == null || !expense.isPostedFromWorkerWage) return;
    final employeeId = expense.employeeId?.trim() ?? '';
    final monthKey = expense.monthKey?.trim() ?? '';
    if (employeeId.isEmpty || monthKey.isEmpty) return;

    final key = '$employeeId:$monthKey';
    if (_syncedWageExpenseKey == key || _wageExpenseSyncInFlight) return;

    _wageExpenseSyncInFlight = true;
    salaryRepository
        .reconcileMonthlyWageExpense(
          employeeId: employeeId,
          monthKey: monthKey,
        )
        .whenComplete(() {
      _wageExpenseSyncInFlight = false;
      _syncedWageExpenseKey = key;
    });
  }

  void _watchPayments(Expense expense) {
    final key = '${expense.factoryId}:${expense.id}';
    if (_paymentsWatchKey == key) return;

    _paymentsWatchKey = key;
    _paymentsSubscription?.cancel();
    _paymentsSubscription = _repository
        .watchExpensePayments(
          factoryId: expense.factoryId,
          expenseId: expense.id,
        )
        .listen(
          (payments) => add(_ExpenseDetailPaymentsUpdated(payments)),
          onError: (_) => add(
            const _ExpenseDetailPaymentsFailed(
              'Could not load payment history.',
            ),
          ),
        );
  }

  void _onPaymentsUpdated(
    _ExpenseDetailPaymentsUpdated event,
    Emitter<ExpenseDetailState> emit,
  ) {
    emit(
      state.copyWith(
        payments: event.payments,
        paymentsError: null,
        errorMessage: state.errorMessage,
        status: state.expense != null
            ? ExpenseDetailStatus.loaded
            : state.status,
      ),
    );
  }

  void _onStreamFailed(
    _ExpenseDetailStreamFailed event,
    Emitter<ExpenseDetailState> emit,
  ) {
    if (event is _ExpenseDetailPaymentsFailed) {
      emit(state.copyWith(paymentsError: event.message));
      return;
    }

    emit(
      state.copyWith(
        status: ExpenseDetailStatus.failure,
        errorMessage: event.message,
      ),
    );
  }

  @override
  Future<void> close() {
    _expenseSubscription?.cancel();
    _paymentsSubscription?.cancel();
    return super.close();
  }
}

final class _ExpenseDetailExpenseUpdated extends ExpenseDetailEvent {
  const _ExpenseDetailExpenseUpdated(this.expense);

  final Expense? expense;

  @override
  List<Object?> get props => [expense];
}

final class _ExpenseDetailPaymentsUpdated extends ExpenseDetailEvent {
  const _ExpenseDetailPaymentsUpdated(this.payments);

  final List<ExpensePayment> payments;

  @override
  List<Object?> get props => [payments];
}

final class _ExpenseDetailStreamFailed extends ExpenseDetailEvent {
  const _ExpenseDetailStreamFailed(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

final class _ExpenseDetailPaymentsFailed extends _ExpenseDetailStreamFailed {
  const _ExpenseDetailPaymentsFailed(super.message);
}
