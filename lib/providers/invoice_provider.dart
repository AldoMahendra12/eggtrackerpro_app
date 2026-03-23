import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/buyer.dart';
import '../models/invoice.dart';
import '../repositories/buyer_repository.dart';
import '../repositories/invoice_repository.dart';

final buyerRepositoryProvider =
    Provider<BuyerRepository>((ref) => BuyerRepository());

final invoiceRepositoryProvider =
    Provider<InvoiceRepository>((ref) => InvoiceRepository());

final buyersProvider = StreamProvider<List<Buyer>>((ref) =>
    ref.watch(buyerRepositoryProvider).watchBuyers());

final invoicesProvider = StreamProvider<List<Invoice>>((ref) =>
    ref.watch(invoiceRepositoryProvider).watchInvoices());

// Filter state for the invoice list
enum InvoiceFilter { all, unpaid, paid, overdue }

final invoiceFilterProvider =
    StateProvider<InvoiceFilter>((ref) => InvoiceFilter.all);

// Filtered invoice list
final filteredInvoicesProvider = Provider<List<Invoice>>((ref) {
  final invoices = ref.watch(invoicesProvider).value ?? [];
  final filter = ref.watch(invoiceFilterProvider);
  return switch (filter) {
    InvoiceFilter.all => invoices,
    InvoiceFilter.unpaid => invoices
        .where((i) => i.effectiveStatus == InvoiceStatus.unpaid)
        .toList(),
    InvoiceFilter.paid => invoices
        .where((i) => i.effectiveStatus == InvoiceStatus.paid)
        .toList(),
    InvoiceFilter.overdue => invoices
        .where((i) => i.effectiveStatus == InvoiceStatus.overdue)
        .toList(),
  };
});

// Summary for header stats
final invoiceSummaryProvider = Provider<({
  int totalCount,
  int unpaidCount,
  int overdueCount,
  double totalUnpaidAmount,
})>((ref) {
  final invoices = ref.watch(invoicesProvider).value ?? [];
  final unpaid = invoices.where((i) => i.effectiveStatus == InvoiceStatus.unpaid);
  final overdue =
      invoices.where((i) => i.effectiveStatus == InvoiceStatus.overdue);
  return (
    totalCount: invoices.length,
    unpaidCount: unpaid.length + overdue.length,
    overdueCount: overdue.length,
    totalUnpaidAmount: unpaid.fold(0.0, (s, i) => s + i.total) +
        overdue.fold(0.0, (s, i) => s + i.total),
  );
});
