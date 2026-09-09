import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/expense.dart';
import '../../domain/enums/expense_enums.dart';
import '../../domain/enums/invoice_enums.dart';

class ExpenseModel {
  const ExpenseModel({
    required this.id,
    required this.expenseNumber,
    required this.factoryId,
    required this.expenseDate,
    required this.category,
    required this.description,
    required this.amount,
    required this.paymentMethod,
    required this.createdAt,
    this.paidAmount = 0.0,
    this.dueAmount,
    this.paymentStatus = ExpensePaymentStatus.paid,
    this.payeeName,
    this.supplierId,
    this.billNumber,
    this.notes,
    this.employeeId,
    this.wagePaymentId,
    this.monthKey,
    this.source,
    this.updatedAt,
  });

  final String id;
  final String expenseNumber;
  final String factoryId;
  final DateTime expenseDate;
  final ExpenseCategory category;
  final String description;
  final double amount;
  final PaymentMethod paymentMethod;
  final double paidAmount;
  final double? dueAmount;
  final ExpensePaymentStatus paymentStatus;
  final String? payeeName;
  final String? supplierId;
  final String? billNumber;
  final String? notes;
  final String? employeeId;
  final String? wagePaymentId;
  final String? monthKey;
  final String? source;
  final DateTime createdAt;
  final DateTime? updatedAt;

  factory ExpenseModel.fromFirestore(String id, Map<String, dynamic> data) {
    final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;

    // Check if new decoupled payment fields exist
    final double paidAmount;
    final double dueAmount;
    final ExpensePaymentStatus paymentStatus;

    if (data.containsKey('paidAmount') || data.containsKey('paymentStatus')) {
      paidAmount = (data['paidAmount'] as num?)?.toDouble() ?? 0.0;
      dueAmount = (data['dueAmount'] as num?)?.toDouble() ??
          (amount - paidAmount).clamp(0.0, double.infinity);
      paymentStatus = ExpensePaymentStatus.fromString(
        data['paymentStatus'] as String?,
      );
    } else {
      // Legacy document backward compatibility
      paidAmount = amount;
      dueAmount = 0.0;
      paymentStatus = ExpensePaymentStatus.paid;
    }

    return ExpenseModel(
      id: id,
      expenseNumber: data['expenseNumber'] as String? ?? '',
      factoryId: data['factoryId'] as String? ?? 'default',
      expenseDate:
          (data['expenseDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      category: ExpenseCategory.fromString(data['category'] as String?),
      description: data['description'] as String? ?? '',
      amount: amount,
      paymentMethod:
          PaymentMethod.fromString(data['paymentMethod'] as String?),
      paidAmount: paidAmount,
      dueAmount: dueAmount,
      paymentStatus: paymentStatus,
      payeeName: data['payeeName'] as String?,
      supplierId: data['supplierId'] as String?,
      billNumber: data['billNumber'] as String?,
      notes: data['notes'] as String?,
      employeeId: data['employeeId'] as String?,
      wagePaymentId: data['wagePaymentId'] as String?,
      monthKey: data['monthKey'] as String?,
      source: data['source'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore({bool isCreate = false}) {
    final effectiveDue =
        dueAmount ?? (amount - paidAmount).clamp(0.0, double.infinity);

    return {
      'expenseNumber': expenseNumber,
      'factoryId': factoryId,
      'expenseDate': Timestamp.fromDate(expenseDate),
      'category': category.firestoreValue,
      'description': description,
      'amount': amount,
      'paymentMethod': paymentMethod.firestoreValue,
      'paidAmount': paidAmount,
      'dueAmount': effectiveDue,
      'paymentStatus': paymentStatus.firestoreValue,
      if (payeeName != null && payeeName!.isNotEmpty) 'payeeName': payeeName,
      if (supplierId != null && supplierId!.isNotEmpty) 'supplierId': supplierId,
      if (billNumber != null && billNumber!.isNotEmpty) 'billNumber': billNumber,
      if (notes != null && notes!.isNotEmpty) 'notes': notes,
      if (employeeId != null && employeeId!.isNotEmpty) 'employeeId': employeeId,
      if (wagePaymentId != null && wagePaymentId!.isNotEmpty)
        'wagePaymentId': wagePaymentId,
      if (monthKey != null && monthKey!.isNotEmpty) 'monthKey': monthKey,
      if (source != null && source!.isNotEmpty) 'source': source,
      if (isCreate) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Expense toEntity() => Expense(
        id: id,
        expenseNumber: expenseNumber,
        factoryId: factoryId,
        expenseDate: expenseDate,
        category: category,
        description: description,
        amount: amount,
        paymentMethod: paymentMethod,
        paidAmount: paidAmount,
        dueAmount: dueAmount,
        paymentStatus: paymentStatus,
        payeeName: payeeName,
        supplierId: supplierId,
        billNumber: billNumber,
        notes: notes,
        employeeId: employeeId,
        wagePaymentId: wagePaymentId,
        monthKey: monthKey,
        source: source,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  factory ExpenseModel.fromEntity(Expense expense) => ExpenseModel(
        id: expense.id,
        expenseNumber: expense.expenseNumber,
        factoryId: expense.factoryId,
        expenseDate: expense.expenseDate,
        category: expense.category,
        description: expense.description,
        amount: expense.amount,
        paymentMethod: expense.paymentMethod,
        paidAmount: expense.paidAmount,
        dueAmount: expense.effectiveDueAmount,
        paymentStatus: expense.paymentStatus,
        payeeName: expense.payeeName,
        supplierId: expense.supplierId,
        billNumber: expense.billNumber,
        notes: expense.notes,
        employeeId: expense.employeeId,
        wagePaymentId: expense.wagePaymentId,
        monthKey: expense.monthKey,
        source: expense.source,
        createdAt: expense.createdAt,
        updatedAt: expense.updatedAt,
      );
}
