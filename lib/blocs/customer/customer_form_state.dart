part of 'customer_form_bloc.dart';

enum CustomerFormStatus {
  initial,
  loading,
  ready,
  saving,
  saved,
  deleted,
  failure,
}

class CustomerFormState extends Equatable {
  const CustomerFormState({
    this.status = CustomerFormStatus.initial,
    this.customer,
    this.errorMessage,
    this.isEditing = false,
    this.openingBalancePaid = 0,
    this.openingBalanceRemaining = 0,
  });

  final CustomerFormStatus status;
  final Customer? customer;
  final String? errorMessage;
  final bool isEditing;
  final double openingBalancePaid;
  final double openingBalanceRemaining;

  CustomerFormState copyWith({
    CustomerFormStatus? status,
    Customer? customer,
    String? errorMessage,
    bool? isEditing,
    double? openingBalancePaid,
    double? openingBalanceRemaining,
  }) {
    return CustomerFormState(
      status: status ?? this.status,
      customer: customer ?? this.customer,
      errorMessage: errorMessage,
      isEditing: isEditing ?? this.isEditing,
      openingBalancePaid: openingBalancePaid ?? this.openingBalancePaid,
      openingBalanceRemaining:
          openingBalanceRemaining ?? this.openingBalanceRemaining,
    );
  }

  @override
  List<Object?> get props => [
    status,
    customer,
    errorMessage,
    isEditing,
    openingBalancePaid,
    openingBalanceRemaining,
  ];
}
