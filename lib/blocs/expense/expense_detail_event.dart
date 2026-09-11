part of 'expense_detail_bloc.dart';

sealed class ExpenseDetailEvent extends Equatable {
  const ExpenseDetailEvent();

  @override
  List<Object?> get props => [];
}

final class ExpenseDetailWatchStarted extends ExpenseDetailEvent {
  const ExpenseDetailWatchStarted(this.expenseId);

  final String expenseId;

  @override
  List<Object?> get props => [expenseId];
}

final class ExpenseDetailWatchStopped extends ExpenseDetailEvent {
  const ExpenseDetailWatchStopped();
}

final class ExpenseDetailDeleteRequested extends ExpenseDetailEvent {
  const ExpenseDetailDeleteRequested(this.expenseId);

  final String expenseId;

  @override
  List<Object?> get props => [expenseId];
}
