part of 'supplier_list_bloc.dart';

enum SupplierListStatus { initial, loading, loaded, failure }

class SupplierListState extends Equatable {
  const SupplierListState({
    this.status = SupplierListStatus.initial,
    this.suppliers = const [],
    this.visibleSuppliers = const [],
    this.searchQuery = '',
    this.supplierTypeFilter,
    this.errorMessage,
    this.snackbarMessage,
    this.deletingSupplierId,
  });

  final SupplierListStatus status;
  final List<Supplier> suppliers;
  final List<Supplier> visibleSuppliers;
  final String searchQuery;
  final SupplierType? supplierTypeFilter;
  final String? errorMessage;
  final String? snackbarMessage;
  final String? deletingSupplierId;

  SupplierListState copyWith({
    SupplierListStatus? status,
    List<Supplier>? suppliers,
    List<Supplier>? visibleSuppliers,
    String? searchQuery,
    SupplierType? supplierTypeFilter,
    bool clearSupplierTypeFilter = false,
    String? errorMessage,
    String? snackbarMessage,
    String? deletingSupplierId,
    bool clearSnackbar = false,
    bool clearDeletingSupplierId = false,
  }) {
    return SupplierListState(
      status: status ?? this.status,
      suppliers: suppliers ?? this.suppliers,
      visibleSuppliers: visibleSuppliers ?? this.visibleSuppliers,
      searchQuery: searchQuery ?? this.searchQuery,
      supplierTypeFilter: clearSupplierTypeFilter
          ? null
          : (supplierTypeFilter ?? this.supplierTypeFilter),
      errorMessage: errorMessage,
      snackbarMessage: clearSnackbar
          ? null
          : (snackbarMessage ?? this.snackbarMessage),
      deletingSupplierId: clearDeletingSupplierId
          ? null
          : (deletingSupplierId ?? this.deletingSupplierId),
    );
  }

  @override
  List<Object?> get props => [
    status,
    suppliers,
    visibleSuppliers,
    searchQuery,
    supplierTypeFilter,
    errorMessage,
    snackbarMessage,
    deletingSupplierId,
  ];
}
