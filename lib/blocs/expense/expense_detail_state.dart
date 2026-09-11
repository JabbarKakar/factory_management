part of 'expense_detail_bloc.dart';

enum ExpenseDetailStatus {
  initial,
  loading,
  loaded,
  deleting,
  deleted,
  failure,
}

class ExpenseDetailState extends Equatable {
  const ExpenseDetailState({
    this.status = ExpenseDetailStatus.initial,
    this.expenseId,
    this.expense,
    this.payments = const [],
    this.paymentsError,
    this.errorMessage,
  });

  final ExpenseDetailStatus status;
  final String? expenseId;
  final Expense? expense;
  final List<ExpensePayment> payments;
  final String? paymentsError;
  final String? errorMessage;

  ExpenseDetailState copyWith({
    ExpenseDetailStatus? status,
    String? expenseId,
    Expense? expense,
    List<ExpensePayment>? payments,
    String? paymentsError,
    String? errorMessage,
  }) {
    return ExpenseDetailState(
      status: status ?? this.status,
      expenseId: expenseId ?? this.expenseId,
      expense: expense ?? this.expense,
      payments: payments ?? this.payments,
      paymentsError: paymentsError,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        expenseId,
        expense,
        payments,
        paymentsError,
        errorMessage,
      ];
}
