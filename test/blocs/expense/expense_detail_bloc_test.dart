import 'dart:async';

import 'package:factory_management/blocs/expense/expense_detail_bloc.dart';
import 'package:factory_management/data/repositories/expense_repository.dart';
import 'package:factory_management/domain/entities/expense.dart';
import 'package:factory_management/domain/entities/expense_payment.dart';
import 'package:factory_management/domain/enums/expense_enums.dart';
import 'package:factory_management/domain/enums/invoice_enums.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeExpenseRepository implements ExpenseRepository {
  final expenseController = StreamController<Expense?>.broadcast();
  final paymentsController = StreamController<List<ExpensePayment>>.broadcast();
  bool deleteShouldFail = false;
  int deleteCalls = 0;

  @override
  Stream<Expense?> watchExpense(String id) => expenseController.stream;

  @override
  Stream<List<ExpensePayment>> watchExpensePayments({
    required String factoryId,
    required String expenseId,
  }) =>
      paymentsController.stream;

  @override
  Future<void> deleteExpense(String id) async {
    deleteCalls += 1;
    if (deleteShouldFail) {
      throw StateError('Could not delete expense.');
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Expense _expense() {
  return Expense(
    id: 'exp-1',
    expenseNumber: 'EXP-2026-0001',
    factoryId: 'factory-1',
    expenseDate: DateTime(2026, 2, 1),
    category: ExpenseCategory.fuel,
    description: 'Diesel',
    amount: 10000,
    paymentMethod: PaymentMethod.cash,
    paidAmount: 4000,
    dueAmount: 6000,
    paymentStatus: ExpensePaymentStatus.partiallyPaid,
    createdAt: DateTime(2026, 2, 1),
  );
}

ExpensePayment _payment() {
  return ExpensePayment(
    id: 'pay-1',
    factoryId: 'factory-1',
    expenseId: 'exp-1',
    expenseNumber: 'EXP-2026-0001',
    amount: 4000,
    method: PaymentMethod.cash,
    paymentDate: DateTime(2026, 2, 2),
    createdAt: DateTime(2026, 2, 2),
  );
}

void main() {
  late _FakeExpenseRepository repository;
  late ExpenseDetailBloc bloc;

  setUp(() {
    repository = _FakeExpenseRepository();
    bloc = ExpenseDetailBloc(repository: repository);
  });

  tearDown(() async {
    await bloc.close();
    await repository.expenseController.close();
    await repository.paymentsController.close();
  });

  test('loads expense details and payment history from streams', () async {
    bloc.add(const ExpenseDetailWatchStarted('exp-1'));
    await Future<void>.delayed(Duration.zero);

    repository.expenseController.add(_expense());
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.status, ExpenseDetailStatus.loaded);
    expect(bloc.state.expense?.id, 'exp-1');

    repository.paymentsController.add([_payment()]);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.payments, hasLength(1));
    expect(bloc.state.payments.first.amount, 4000);
  });

  test('emits deleted when an already loaded expense disappears', () async {
    bloc.add(const ExpenseDetailWatchStarted('exp-1'));
    await Future<void>.delayed(Duration.zero);
    repository.expenseController.add(_expense());
    await Future<void>.delayed(Duration.zero);

    repository.expenseController.add(null);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.status, ExpenseDetailStatus.deleted);
  });

  test('emits failure when the expense is missing on first load', () async {
    bloc.add(const ExpenseDetailWatchStarted('missing'));
    await Future<void>.delayed(Duration.zero);
    repository.expenseController.add(null);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.status, ExpenseDetailStatus.failure);
    expect(bloc.state.errorMessage, 'Expense not found.');
  });

  test('delete success emits deleted without a second stream pop', () async {
    bloc.add(const ExpenseDetailWatchStarted('exp-1'));
    await Future<void>.delayed(Duration.zero);
    repository.expenseController.add(_expense());
    await Future<void>.delayed(Duration.zero);

    bloc.add(const ExpenseDetailDeleteRequested('exp-1'));
    await Future<void>.delayed(Duration.zero);

    expect(repository.deleteCalls, 1);
    expect(bloc.state.status, ExpenseDetailStatus.deleted);
  });

  test('delete failure keeps the expense loaded', () async {
    repository.deleteShouldFail = true;
    bloc.add(const ExpenseDetailWatchStarted('exp-1'));
    await Future<void>.delayed(Duration.zero);
    repository.expenseController.add(_expense());
    await Future<void>.delayed(Duration.zero);

    bloc.add(const ExpenseDetailDeleteRequested('exp-1'));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.status, ExpenseDetailStatus.loaded);
    expect(bloc.state.expense?.id, 'exp-1');
    expect(bloc.state.errorMessage, 'Could not delete expense.');
  });
}
