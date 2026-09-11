import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../../core/observability/tracked_firestore.dart';
import '../../core/utils/firestore_query_constraints.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_payment.dart';
import '../../domain/enums/document_sequence.dart';
import '../../domain/enums/expense_enums.dart';
import '../../domain/enums/invoice_enums.dart';
import '../models/expense_model.dart';
import '../models/expense_payment_model.dart';
import '../services/dashboard_rollup_service.dart';
import '../services/sequence_number_service.dart';

class ExpenseRepository {
  ExpenseRepository({
    FirebaseFirestore? firestore,
    SequenceNumberService? sequenceNumberService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _sequenceNumberService =
            sequenceNumberService ?? SequenceNumberService(firestore: firestore);

  final FirebaseFirestore _firestore;
  final SequenceNumberService _sequenceNumberService;
  final _uuid = const Uuid();

  CollectionReference<Map<String, dynamic>> get collection =>
      trackedCollection(_firestore, 'expenses');

  CollectionReference<Map<String, dynamic>> get paymentsCollection =>
      trackedCollection(_firestore, 'expense_payments');

  Stream<List<Expense>> watchExpenses(
    String factoryId, {
    DateTime? from,
    int? limit,
  }) {
    return _expenseQuery(factoryId, from: from, limit: limit).snapshots().map(
      (snapshot) {
        final expenses = snapshot.docs
            .map((doc) => ExpenseModel.fromFirestore(doc.id, doc.data()))
            .map((model) => model.toEntity())
            .toList();
        expenses.sort((a, b) => b.expenseDate.compareTo(a.expenseDate));
        return expenses;
      },
    );
  }

  Future<List<Expense>> getExpenses(
    String factoryId, {
    DateTime? from,
    int? limit,
  }) async {
    final snapshot =
        await _expenseQuery(factoryId, from: from, limit: limit).get();
    final expenses = snapshot.docs
        .map((doc) => ExpenseModel.fromFirestore(doc.id, doc.data()))
        .map((model) => model.toEntity())
        .toList();
    expenses.sort((a, b) => b.expenseDate.compareTo(a.expenseDate));
    return expenses;
  }

  Query<Map<String, dynamic>> _expenseQuery(
    String factoryId, {
    DateTime? from,
    int? limit,
  }) {
    return constrainFactoryQuery(
      collection.where('factoryId', isEqualTo: factoryId),
      dateField: from == null ? null : 'expenseDate',
      from: from,
      limit: limit,
    );
  }

  Future<Expense?> getExpense(String id) async {
    final doc = await collection.doc(id).get();
    if (!doc.exists || doc.data() == null) return null;
    return ExpenseModel.fromFirestore(doc.id, doc.data()!).toEntity();
  }

  Stream<Expense?> watchExpense(String id) {
    return collection.doc(id).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return ExpenseModel.fromFirestore(doc.id, doc.data()!).toEntity();
    });
  }

  Future<Expense> createExpense(
    Expense expense, {
    bool isPaidNow = false,
    double? initialPaidAmount,
    PaymentMethod? paymentMethod,
    DateTime? paymentDate,
    String? paymentReference,
    String? paymentNotes,
  }) async {
    final id = expense.id.isEmpty ? _uuid.v4() : expense.id;
    final expenseNumber = expense.expenseNumber.isEmpty
        ? await _generateExpenseNumber(expense.factoryId)
        : expense.expenseNumber;

    final method = paymentMethod ?? expense.paymentMethod;

    if (!isPaidNow) {
      // Unpaid bill / liability: 0 cash out
      final model = ExpenseModel.fromEntity(
        expense.copyWith(
          id: id,
          expenseNumber: expenseNumber,
          paymentMethod: method,
          paidAmount: 0.0,
          dueAmount: expense.amount,
          paymentStatus: ExpensePaymentStatus.unpaid,
        ),
      );

      await collection.doc(id).set(model.toFirestore(isCreate: true));
      final createdEntity = model.toEntity();
      await applyDashboardRollup(
        (service) => service.applyExpense(expense: createdEntity),
      );
      try {
        final created = await getExpense(id);
        return created ?? createdEntity;
      } catch (_) {
        return createdEntity;
      }
    }

    // Instant payment on creation:
    final appliedPaid = (initialPaidAmount ?? expense.amount)
        .clamp(0.0, expense.amount);
    final due = (expense.amount - appliedPaid).clamp(0.0, double.infinity);
    final status = ExpensePaymentStatus.fromAmounts(
      totalAmount: expense.amount,
      paidAmount: appliedPaid,
    );

    final expenseModel = ExpenseModel.fromEntity(
      expense.copyWith(
        id: id,
        expenseNumber: expenseNumber,
        paymentMethod: method,
        paidAmount: appliedPaid,
        dueAmount: due,
        paymentStatus: status,
      ),
    );

    final batch = _firestore.batch();
    batch.set(collection.doc(id), expenseModel.toFirestore(isCreate: true));

    if (appliedPaid > 0) {
      final paymentId = _uuid.v4();
      final paymentModel = ExpensePaymentModel(
        id: paymentId,
        factoryId: expense.factoryId,
        expenseId: id,
        expenseNumber: expenseNumber,
        amount: appliedPaid,
        method: method,
        paymentDate: paymentDate ?? expense.expenseDate,
        createdAt: DateTime.now(),
        supplierId: expense.supplierId,
        payeeName: expense.payeeName,
        reference: paymentReference,
        notes: paymentNotes,
      );
      batch.set(
        paymentsCollection.doc(paymentId),
        paymentModel.toFirestore(isCreate: true),
      );
    }

    await batch.commit();
    final createdEntity = expenseModel.toEntity();
    await applyDashboardRollup(
      (service) => service.applyExpense(expense: createdEntity),
    );
    try {
      final created = await getExpense(id);
      return created ?? createdEntity;
    } catch (_) {
      return createdEntity;
    }
  }

  Future<void> updateExpense(Expense expense) async {
    final previous = await getExpense(expense.id);
    if (previous == null) {
      throw StateError('Expense not found.');
    }

    if (expense.amount + 0.005 < previous.paidAmount) {
      throw StateError(
        'Total amount cannot be less than the amount already paid '
        '(${previous.paidAmount.toStringAsFixed(0)} PKR).',
      );
    }

    final settled = expense.withPaidAmount(previous.paidAmount);
    final model = ExpenseModel.fromEntity(settled);
    await collection.doc(expense.id).update(model.toFirestore());
    await applyDashboardRollup(
      (service) => service.applyExpense(expense: settled, previous: previous),
    );
  }

  Future<void> deleteExpense(String id) async {
    final previous = await getExpense(id);
    final batch = _firestore.batch();
    batch.delete(collection.doc(id));

    // Delete linked expense payments. Factory scope is required so the
    // list query satisfies same-factory security rules.
    Query<Map<String, dynamic>> paymentsQuery =
        paymentsCollection.where('expenseId', isEqualTo: id);
    if (previous != null) {
      paymentsQuery = paymentsCollection
          .where('factoryId', isEqualTo: previous.factoryId)
          .where('expenseId', isEqualTo: id);
    }
    final payments = await paymentsQuery.get();
    for (final doc in payments.docs) {
      batch.delete(doc.reference);
    }

    await batch.commit();
    if (previous != null) {
      await applyDashboardRollup(
        (service) => service.applyExpense(expense: previous, deleted: true),
      );
    }
  }

  Future<ExpensePayment> recordExpensePayment({
    required String expenseId,
    required double amount,
    required PaymentMethod method,
    required DateTime paymentDate,
    String? reference,
    String? notes,
  }) async {
    if (amount <= 0) {
      throw StateError('Payment amount must be greater than zero.');
    }

    final paymentId = _uuid.v4();
    final paymentDocRef = paymentsCollection.doc(paymentId);
    final expenseDocRef = collection.doc(expenseId);

    final payment = await _firestore.runTransaction<ExpensePayment>((
      transaction,
    ) async {
      final expenseSnapshot = await transaction.get(expenseDocRef);
      if (!expenseSnapshot.exists || expenseSnapshot.data() == null) {
        throw StateError('Purchase record not found.');
      }

      final expense = ExpenseModel.fromFirestore(
        expenseSnapshot.id,
        expenseSnapshot.data()!,
      ).toEntity();

      if (expense.effectiveDueAmount <= 0.005) {
        throw StateError('This purchase is already fully paid.');
      }

      if (amount > expense.effectiveDueAmount + 0.005) {
        throw StateError(
          'Payment amount cannot exceed the remaining balance due '
          '(${expense.effectiveDueAmount.toStringAsFixed(0)} PKR).',
        );
      }

      final newPaidAmount = expense.paidAmount + amount;
      final newDueAmount =
          (expense.amount - newPaidAmount).clamp(0.0, double.infinity);
      final newStatus = ExpensePaymentStatus.fromAmounts(
        totalAmount: expense.amount,
        paidAmount: newPaidAmount,
      );

      transaction.update(expenseDocRef, {
        'paidAmount': newPaidAmount,
        'dueAmount': newDueAmount,
        'paymentStatus': newStatus.firestoreValue,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final paymentModel = ExpensePaymentModel(
        id: paymentId,
        factoryId: expense.factoryId,
        expenseId: expense.id,
        expenseNumber: expense.expenseNumber,
        amount: amount,
        method: method,
        paymentDate: paymentDate,
        createdAt: DateTime.now(),
        supplierId: expense.supplierId,
        payeeName: expense.payeeName,
        reference: reference,
        notes: notes,
      );

      transaction.set(
        paymentDocRef,
        paymentModel.toFirestore(isCreate: true),
      );

      return paymentModel.toEntity();
    });

    return payment;
  }

  Future<ExpensePayment?> getExpensePayment(String id) async {
    final doc = await paymentsCollection.doc(id).get();
    if (!doc.exists || doc.data() == null) return null;
    return ExpensePaymentModel.fromFirestore(doc.id, doc.data()!).toEntity();
  }

  Future<ExpensePayment> updateExpensePayment({
    required String paymentId,
    required double amount,
    required PaymentMethod method,
    required DateTime paymentDate,
    String? reference,
    String? notes,
  }) async {
    if (amount <= 0) {
      throw StateError('Payment amount must be greater than zero.');
    }

    return _firestore.runTransaction<ExpensePayment>((transaction) async {
      final paymentDocRef = paymentsCollection.doc(paymentId);
      final paymentSnapshot = await transaction.get(paymentDocRef);
      if (!paymentSnapshot.exists || paymentSnapshot.data() == null) {
        throw StateError('Payment not found.');
      }

      final existing = ExpensePaymentModel.fromFirestore(
        paymentSnapshot.id,
        paymentSnapshot.data()!,
      ).toEntity();

      if (existing.isPostedFromWorkerWage) {
        throw StateError(
          'This payment was posted from a worker wage installment '
          'and cannot be edited here.',
        );
      }

      final expenseDocRef = collection.doc(existing.expenseId);
      final expenseSnapshot = await transaction.get(expenseDocRef);
      if (!expenseSnapshot.exists || expenseSnapshot.data() == null) {
        throw StateError('Purchase record not found.');
      }

      final expense = ExpenseModel.fromFirestore(
        expenseSnapshot.id,
        expenseSnapshot.data()!,
      ).toEntity();

      final newPaidAmount = expense.paidAmount - existing.amount + amount;
      final maxPayable = expense.effectiveDueAmount + existing.amount;
      if (newPaidAmount > expense.amount + 0.005) {
        throw StateError(
          'Payment amount cannot exceed the remaining balance due '
          '(${maxPayable.toStringAsFixed(0)} PKR).',
        );
      }

      final trimmedReference = reference?.trim();
      final trimmedNotes = notes?.trim();
      final hasReference =
          trimmedReference != null && trimmedReference.isNotEmpty;
      final hasNotes = trimmedNotes != null && trimmedNotes.isNotEmpty;

      transaction.update(paymentDocRef, {
        'amount': amount,
        'method': method.firestoreValue,
        'paymentDate': Timestamp.fromDate(paymentDate),
        'reference': hasReference ? trimmedReference : FieldValue.delete(),
        'notes': hasNotes ? trimmedNotes : FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final settled = expense.withPaidAmount(
        newPaidAmount,
        paymentMethod: method,
      );
      transaction.update(expenseDocRef, {
        'paidAmount': settled.paidAmount,
        'dueAmount': settled.effectiveDueAmount,
        'paymentStatus': settled.paymentStatus.firestoreValue,
        'paymentMethod': settled.paymentMethod.firestoreValue,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return ExpensePayment(
        id: existing.id,
        factoryId: existing.factoryId,
        expenseId: existing.expenseId,
        expenseNumber: existing.expenseNumber,
        amount: amount,
        method: method,
        paymentDate: paymentDate,
        createdAt: existing.createdAt,
        supplierId: existing.supplierId,
        payeeName: existing.payeeName,
        reference: hasReference ? trimmedReference : null,
        notes: hasNotes ? trimmedNotes : null,
        source: existing.source,
      );
    });
  }

  Future<void> deleteExpensePayment(String paymentId) async {
    await _firestore.runTransaction((transaction) async {
      final paymentDocRef = paymentsCollection.doc(paymentId);
      final paymentSnapshot = await transaction.get(paymentDocRef);
      if (!paymentSnapshot.exists || paymentSnapshot.data() == null) {
        throw StateError('Payment not found.');
      }

      final existing = ExpensePaymentModel.fromFirestore(
        paymentSnapshot.id,
        paymentSnapshot.data()!,
      ).toEntity();

      if (existing.isPostedFromWorkerWage) {
        throw StateError(
          'This payment was posted from a worker wage installment '
          'and cannot be deleted here.',
        );
      }

      final expenseDocRef = collection.doc(existing.expenseId);
      final expenseSnapshot = await transaction.get(expenseDocRef);
      if (!expenseSnapshot.exists || expenseSnapshot.data() == null) {
        throw StateError('Purchase record not found.');
      }

      final expense = ExpenseModel.fromFirestore(
        expenseSnapshot.id,
        expenseSnapshot.data()!,
      ).toEntity();

      final newPaidAmount =
          (expense.paidAmount - existing.amount).clamp(0.0, double.infinity);

      transaction.delete(paymentDocRef);

      final settled = expense.withPaidAmount(newPaidAmount);
      transaction.update(expenseDocRef, {
        'paidAmount': settled.paidAmount,
        'dueAmount': settled.effectiveDueAmount,
        'paymentStatus': settled.paymentStatus.firestoreValue,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<List<ExpensePayment>> watchExpensePayments({
    required String factoryId,
    required String expenseId,
  }) {
    return _expensePaymentsQuery(
      factoryId: factoryId,
      expenseId: expenseId,
    ).snapshots().map(_paymentsFromSnapshot);
  }

  Future<List<ExpensePayment>> getExpensePayments({
    required String factoryId,
    required String expenseId,
  }) async {
    final snapshot = await _expensePaymentsQuery(
      factoryId: factoryId,
      expenseId: expenseId,
    ).get();
    return _paymentsFromSnapshot(snapshot);
  }

  Query<Map<String, dynamic>> _expensePaymentsQuery({
    required String factoryId,
    required String expenseId,
  }) {
    return paymentsCollection
        .where('factoryId', isEqualTo: factoryId)
        .where('expenseId', isEqualTo: expenseId);
  }

  List<ExpensePayment> _paymentsFromSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final payments = snapshot.docs
        .map(
          (doc) =>
              ExpensePaymentModel.fromFirestore(doc.id, doc.data()).toEntity(),
        )
        .toList();
    payments.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
    return payments;
  }

  Stream<List<ExpensePayment>> watchExpensePaymentsForFactory(String factoryId) {
    return paymentsCollection
        .where('factoryId', isEqualTo: factoryId)
        .snapshots()
        .map((snapshot) {
          final payments = snapshot.docs
              .map((doc) =>
                  ExpensePaymentModel.fromFirestore(doc.id, doc.data())
                      .toEntity())
              .toList();
          payments.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
          return payments;
        });
  }

  Future<List<ExpensePayment>> getExpensePaymentsForFactory(
      String factoryId) async {
    final snapshot = await paymentsCollection
        .where('factoryId', isEqualTo: factoryId)
        .get();
    final payments = snapshot.docs
        .map((doc) =>
            ExpensePaymentModel.fromFirestore(doc.id, doc.data()).toEntity())
        .toList();
    payments.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
    return payments;
  }

  Future<String> allocateExpenseNumber(String factoryId) {
    return _generateExpenseNumber(factoryId);
  }

  static String monthlyWageExpenseId(String employeeId, String monthKey) {
    return 'wage_${employeeId}_$monthKey';
  }

  static String wageExpensePaymentId(String wagePaymentId) {
    return 'wagepay_$wagePaymentId';
  }

  void upsertExpenseInTransaction({
    required Transaction transaction,
    required Expense expense,
    required bool isCreate,
  }) {
    final data = ExpenseModel.fromEntity(expense).toFirestore(isCreate: isCreate);
    if (isCreate) {
      transaction.set(collection.doc(expense.id), data);
      return;
    }
    transaction.set(
      collection.doc(expense.id),
      data,
      SetOptions(merge: true),
    );
  }

  void upsertExpensePaymentInTransaction({
    required Transaction transaction,
    required ExpensePayment payment,
  }) {
    transaction.set(
      paymentsCollection.doc(payment.id),
      ExpensePaymentModel.fromEntity(payment).toFirestore(isCreate: true),
      SetOptions(merge: true),
    );
  }

  /// Writes a fully paid expense + cash payment inside an outer transaction.
  /// The caller must allocate [expense.id] and [expense.expenseNumber] first,
  /// and apply the dashboard rollup after the transaction commits.
  void writePaidExpense({
    required Transaction transaction,
    required Expense expense,
    required String expensePaymentId,
    DateTime? paymentDate,
    String? paymentNotes,
  }) {
    final paid = expense.copyWith(
      paidAmount: expense.amount,
      dueAmount: 0,
      paymentStatus: ExpensePaymentStatus.paid,
    );
    transaction.set(
      collection.doc(expense.id),
      ExpenseModel.fromEntity(paid).toFirestore(isCreate: true),
    );

    if (expense.amount <= 0) return;

    final paymentModel = ExpensePaymentModel(
      id: expensePaymentId,
      factoryId: expense.factoryId,
      expenseId: expense.id,
      expenseNumber: expense.expenseNumber,
      amount: expense.amount,
      method: expense.paymentMethod,
      paymentDate: paymentDate ?? expense.expenseDate,
      createdAt: DateTime.now(),
      supplierId: expense.supplierId,
      payeeName: expense.payeeName,
      notes: paymentNotes,
      source: expense.source,
    );
    transaction.set(
      paymentsCollection.doc(expensePaymentId),
      paymentModel.toFirestore(isCreate: true),
    );
  }

  /// Failures propagate on purpose. The previous timestamp-based fallback hid
  /// outages by minting `EXP-<year>-<millis>`, which collides with the real
  /// series and produces duplicate expense numbers.
  Future<String> _generateExpenseNumber(String factoryId) {
    return _sequenceNumberService.allocate(
      factoryId: factoryId,
      sequence: DocumentSequence.expense,
    );
  }
}
