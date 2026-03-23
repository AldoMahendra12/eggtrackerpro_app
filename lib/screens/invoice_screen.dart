import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../l10n/app_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import '../app_colors.dart';
import '../models/buyer.dart';
import '../models/invoice.dart';
import '../models/farm.dart';
import '../providers/invoice_provider.dart';
import '../providers/financial_report_provider.dart';
import '../providers/farm_state_provider.dart';
import '../providers/egg_stock_provider.dart';
import '../services/pdf_service.dart';

class InvoiceScreen extends ConsumerWidget {
  const InvoiceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final summary = ref.watch(invoiceSummaryProvider);
    final filter = ref.watch(invoiceFilterProvider);
    final invoices = ref.watch(filteredInvoicesProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 60, 24, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER
            Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, 
                    color: AppColors.limeGreen, size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 12),
                Text(
                  'Invoice',
                  style: GoogleFonts.montserrat(
                    fontSize: 32,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : AppColors.textDark,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => _showBuyerListSheet(context, ref),
                  icon: const Icon(Icons.people_outline_rounded,
                      color: AppColors.textMedium),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // SUMMARY CARD
            _buildSummaryCard(context, summary),
            const SizedBox(height: 24),

            // FILTER CHIPS
            _buildFilterChips(context, ref, filter),
            const SizedBox(height: 24),

            // INVOICE LIST
            if (invoices.isEmpty)
              _buildEmptyState(context)
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: invoices.length,
                itemBuilder: (context, index) {
                  return _buildInvoiceCard(context, ref, invoices[index]);
                },
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateInvoiceSheet(context, ref),
        backgroundColor: AppColors.limeGreen,
        icon: const Icon(Icons.add_rounded, color: AppColors.textDark),
        label: Text(
          'Buat Invoice',
          style: GoogleFonts.montserrat(
            color: AppColors.textDark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
      BuildContext context,
      ({int totalCount, int unpaidCount, int overdueCount, double totalUnpaidAmount})
          summary) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFmt = NumberFormat.currency(
        symbol: 'Rp ', decimalDigits: 0, locale: 'id_ID');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStatTile(
              "Total Tagihan", "${summary.unpaidCount} invoices", null),
          _buildStatTile("Belum Dibayar",
              currencyFmt.format(summary.totalUnpaidAmount), AppColors.eggOrange),
          _buildStatTile("Terlambat", summary.overdueCount.toString(),
              AppColors.error),
        ],
      ),
    );
  }

  Widget _buildStatTile(String label, String value, Color? valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.montserrat(
              fontSize: 10, color: AppColors.textMedium, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.montserrat(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: valueColor ?? AppColors.textMedium,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChips(
      BuildContext context, WidgetRef ref, InvoiceFilter currentFilter) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildChip(ref, "Semua", InvoiceFilter.all, currentFilter, isDark),
          const SizedBox(width: 8),
          _buildChip(
              ref, "Belum Bayar", InvoiceFilter.unpaid, currentFilter, isDark),
          const SizedBox(width: 8),
          _buildChip(ref, "Lunas", InvoiceFilter.paid, currentFilter, isDark),
          const SizedBox(width: 8),
          _buildChip(
              ref, "Terlambat", InvoiceFilter.overdue, currentFilter, isDark),
        ],
      ),
    );
  }

  Widget _buildChip(WidgetRef ref, String label, InvoiceFilter filter,
      InvoiceFilter currentFilter, bool isDark) {
    final isSelected = filter == currentFilter;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) {
        if (val) ref.read(invoiceFilterProvider.notifier).state = filter;
      },
      selectedColor: AppColors.limeGreen,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      labelStyle: GoogleFonts.montserrat(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
        color: isSelected ? Colors.black : (isDark ? Colors.white70 : Colors.black87),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      showCheckmark: false,
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Column(
          children: [
            Icon(Icons.receipt_long_outlined,
                size: 56, color: AppColors.limeGreen.withOpacity(0.4)),
            const SizedBox(height: 16),
            Text(
              "Belum ada invoice",
              style: GoogleFonts.montserrat(
                  fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textMedium),
            ),
            const SizedBox(height: 4),
            Text(
              "Ketuk + untuk membuat invoice pertama",
              style: GoogleFonts.montserrat(
                  fontSize: 13, color: AppColors.textMedium.withOpacity(0.6)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoiceCard(BuildContext context, WidgetRef ref, Invoice invoice) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currencyFmt = NumberFormat.currency(
        symbol: 'Rp ', decimalDigits: 0, locale: 'id_ID');
    final effectiveStatus = invoice.effectiveStatus;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 12,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    invoice.invoiceNumber,
                    style: GoogleFonts.montserrat(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.limeGreen),
                  ),
                  Text(
                    invoice.buyerName,
                    style: GoogleFonts.montserrat(
                        fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              _buildStatusBadge(effectiveStatus),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.calendar_today_rounded,
                          size: 12, color: AppColors.textMedium.withOpacity(0.4)),
                      const SizedBox(width: 4),
                      Text(
                        DateFormat('dd MMM yyyy').format(invoice.date),
                        style: GoogleFonts.montserrat(fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.schedule_rounded,
                          size: 12, color: AppColors.textMedium.withOpacity(0.4)),
                      const SizedBox(width: 4),
                      Text(
                        "Jatuh tempo: ${DateFormat('dd MMM yyyy').format(invoice.dueDate)}",
                        style: GoogleFonts.montserrat(
                            fontSize: 11, color: AppColors.textMedium.withOpacity(0.5)),
                      ),
                    ],
                  ),
                ],
              ),
              Text(
                currencyFmt.format(invoice.total),
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _getStatusColor(effectiveStatus),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
          const SizedBox(height: 8),
          Row(
            children: [
              if (effectiveStatus != InvoiceStatus.paid)
                TextButton(
                  onPressed: () => _confirmMarkPaid(context, ref, invoice),
                  child: Text(
                    "Tandai Lunas",
                    style: GoogleFonts.montserrat(
                        color: AppColors.limeGreen, fontWeight: FontWeight.w600),
                  ),
                ),
              const Spacer(),
              IconButton(
                onPressed: () => _exportInvoicePdf(context, ref, invoice),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 20),
                color: AppColors.textMedium,
              ),
              IconButton(
                onPressed: () => _confirmDeleteInvoice(context, ref, invoice),
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 20, color: AppColors.error),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(InvoiceStatus status) {
    Color color = _getStatusColor(status);
    String label = "";
    switch (status) {
      case InvoiceStatus.paid:
        label = "LUNAS";
        break;
      case InvoiceStatus.unpaid:
        label = "BELUM BAYAR";
        break;
      case InvoiceStatus.overdue:
        label = "TERLAMBAT";
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.montserrat(
            fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  Color _getStatusColor(InvoiceStatus status) {
    switch (status) {
      case InvoiceStatus.paid:
        return AppColors.limeGreen;
      case InvoiceStatus.unpaid:
        return AppColors.eggOrange;
      case InvoiceStatus.overdue:
        return AppColors.error;
    }
  }

  void _confirmMarkPaid(BuildContext context, WidgetRef ref, Invoice invoice) {
    _showGlassDialog(
      context,
      Icon(Icons.check_circle_outline_rounded,
          color: AppColors.limeGreen, size: 32),
      "Tandai Lunas?",
      "Invoice ${invoice.invoiceNumber} akan ditandai sebagai lunas.",
      "Batal",
      "Konfirmasi",
      AppColors.limeGreen,
      () async {
        await ref.read(invoiceRepositoryProvider).markAsPaid(invoice.id);
        if (!context.mounted) return;
        Navigator.pop(context);
      },
    );
  }

  void _confirmDeleteInvoice(BuildContext context, WidgetRef ref, Invoice invoice) {
    _showGlassDialog(
      context,
      const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 32),
      "Hapus Invoice?",
      "Invoice ${invoice.invoiceNumber} akan dihapus permanen.",
      "Batal",
      "Hapus",
      AppColors.error,
      () async {
        await ref.read(invoiceRepositoryProvider).deleteInvoice(invoice.id);
        if (!context.mounted) return;
        Navigator.pop(context);
      },
    );
  }

  void _showGlassDialog(
      BuildContext context,
      Widget icon,
      String title,
      String body,
      String cancelLabel,
      String confirmLabel,
      Color confirmColor,
      VoidCallback onConfirm) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.black.withOpacity(0.70)
                  : Colors.white.withOpacity(0.85),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white.withOpacity(0.10)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                const SizedBox(height: 16),
                Text(
                  title,
                  style: GoogleFonts.montserrat(
                      fontSize: 18, fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black),
                ),
                const SizedBox(height: 8),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.montserrat(
                      fontSize: 14, color: isDark ? Colors.white70 : AppColors.textMedium),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          cancelLabel,
                          style: GoogleFonts.montserrat(
                              color: AppColors.textMedium,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: onConfirm,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: confirmColor,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        child: Text(
                          confirmLabel,
                          style: GoogleFonts.montserrat(
                              color: confirmColor == AppColors.limeGreen
                                  ? Colors.black
                                  : Colors.white,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showBuyerListSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (context, scrollController) => _GlassSheetContainer(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Daftar Pembeli",
                      style: GoogleFonts.montserrat(
                          fontSize: 18, fontWeight: FontWeight.w600),
                    ),
                    TextButton(
                      onPressed: () => _showAddBuyerSheet(context, ref),
                      child: Text("Tambah",
                          style: GoogleFonts.montserrat(
                              color: AppColors.limeGreen,
                              fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ref.watch(buyersProvider).when(
                      data: (buyers) {
                        if (buyers.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.person_off_outlined,
                                    size: 48,
                                    color: AppColors.limeGreen.withOpacity(0.4)),
                                const SizedBox(height: 16),
                                Text("Belum ada pembeli",
                                    style: GoogleFonts.montserrat(
                                        color: AppColors.textMedium)),
                                Text("Tambah pembeli pertama Anda",
                                    style: GoogleFonts.montserrat(
                                        fontSize: 12,
                                        color:
                                            AppColors.textMedium.withOpacity(0.6))),
                              ],
                            ),
                          );
                        }
                        return ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: buyers.length,
                          itemBuilder: (context, index) {
                            final b = buyers[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16)),
                              color: Colors.white.withOpacity(0.05),
                              elevation: 0,
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.limeGreen,
                                  child: Text(b.name[0].toUpperCase(),
                                      style: GoogleFonts.montserrat(
                                          color: Colors.black,
                                          fontWeight: FontWeight.w700)),
                                ),
                                title: Text(b.name,
                                    style: GoogleFonts.montserrat(
                                        fontWeight: FontWeight.w600)),
                                subtitle: b.phone != null
                                    ? Text(b.phone!,
                                        style: GoogleFonts.montserrat(
                                            fontSize: 12,
                                            color: AppColors.textMedium
                                                .withOpacity(0.7)))
                                    : null,
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined,
                                          size: 20),
                                      onPressed: () => _showAddBuyerSheet(
                                          context, ref,
                                          existing: b),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 20,
                                          color: AppColors.error),
                                      onPressed: () =>
                                          _confirmDeleteBuyer(context, ref, b),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => Center(child: Text("Error: $e")),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteBuyer(BuildContext context, WidgetRef ref, Buyer buyer) {
    _showGlassDialog(
      context,
      const Icon(Icons.person_remove_outlined, color: AppColors.error, size: 32),
      "Hapus Pembeli?",
      "Data pembeli ${buyer.name} akan dihapus permanen.",
      "Batal",
      "Hapus",
      AppColors.error,
      () async {
        await ref.read(buyerRepositoryProvider).deleteBuyer(buyer.id);
        if (!context.mounted) return;
        Navigator.pop(context);
      },
    );
  }

  void _showAddBuyerSheet(BuildContext context, WidgetRef ref, {Buyer? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _AddBuyerSheet(existing: existing),
    );
  }

  void _showCreateInvoiceSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _CreateInvoiceSheet(),
    );
  }

  Future<void> _exportInvoicePdf(
      BuildContext context, WidgetRef ref, Invoice invoice) async {
    try {
      final farmsAsync = ref.read(farmsProvider);
      final farm = farmsAsync.value?.firstWhere(
        (f) => f.id.toString() == invoice.farmId,
        orElse: () => Farm(
          id: int.tryParse(invoice.farmId) ?? 0,
          name: invoice.farmName,
          animalType: 'Chicken',
          eggGrades: [],
          createdDate: DateTime.now(),
        ),
      );

      if (farm == null) return;

      final bytes = await PdfService.generateInvoicePdf(
        invoice: invoice,
        farm: farm,
        languageCode: AppLocalizations.of(context).languageCode,
      );
      await Printing.sharePdf(bytes: bytes, filename: '${invoice.invoiceNumber}.pdf');
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(" Gagal mengekspor PDF: $e")));
    }
  }
}

class _GlassSheetContainer extends StatelessWidget {
  final Widget child;
  const _GlassSheetContainer({required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Container(
        decoration: BoxDecoration(
          color: isDark
              ? Colors.black.withOpacity(0.65)
              : Colors.white.withOpacity(0.85),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(color: Colors.white.withOpacity(0.10)),
        ),
        child: child,
      ),
    );
  }
}

class _AddBuyerSheet extends ConsumerStatefulWidget {
  final Buyer? existing;
  const _AddBuyerSheet({this.existing});

  @override
  ConsumerState<_AddBuyerSheet> createState() => _AddBuyerSheetState();
}

class _AddBuyerSheetState extends ConsumerState<_AddBuyerSheet> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name);
    _phoneController = TextEditingController(
        text: widget.existing?.phone?.replaceFirst("+62", "") ?? "");
    _addressController = TextEditingController(text: widget.existing?.address);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameController.text.isEmpty) return;

    setState(() => _isSaving = true);
    final repo = ref.read(buyerRepositoryProvider);
    final phone =
        _phoneController.text.isNotEmpty ? "+62${_phoneController.text}" : null;

    if (widget.existing != null) {
      await repo.updateBuyer(widget.existing!.copyWith(
        name: _nameController.text,
        phone: phone,
        address: _addressController.text,
      ));
    } else {
      final buyer = Buyer(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: _nameController.text,
        phone: phone,
        address: _addressController.text,
        createdAt: DateTime.now(),
      );
      await repo.addBuyer(buyer);
    }
    if (!context.mounted) return;
    Navigator.pop(context);
    ref.invalidate(buyersProvider);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _GlassSheetContainer(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.existing != null ? "Ubah Pembeli" : "Tambah Pembeli",
                style:
                    GoogleFonts.montserrat(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 24),
              _buildTextField(
                controller: _nameController,
                hint: "Nama Pembeli*",
                icon: Icons.person_outline_rounded,
                required: true,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _phoneController,
                hint: "Nomor Telepon",
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                prefix: const Text("+62 ", style: TextStyle(color: Colors.grey)),
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _addressController,
                hint: "Alamat",
                icon: Icons.location_on_outlined,
                maxLines: 2,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.limeGreen,
                    foregroundColor: AppColors.textDark,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.textDark))
                      : Text(
                          "Simpan",
                          style: GoogleFonts.montserrat(fontWeight: FontWeight.w600),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool required = false,
    TextInputType? keyboardType,
    Widget? prefix,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: GoogleFonts.montserrat(fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, size: 20),
        prefix: prefix,
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _CreateInvoiceSheet extends ConsumerStatefulWidget {
  const _CreateInvoiceSheet();

  @override
  ConsumerState<_CreateInvoiceSheet> createState() => _CreateInvoiceSheetState();
}

class _CreateInvoiceSheetState extends ConsumerState<_CreateInvoiceSheet> {
  Buyer? _selectedBuyer;
  final List<_ItemRow> _items = [_ItemRow()];
  DateTime _dueDate = DateTime.now().add(const Duration(days: 7));
  final _notesController = TextEditingController();
  bool _isSaving = false;
  bool _showNotes = false;

  double get _total => _items.fold(0, (sum, i) => sum + i.subtotal);

  Future<void> _saveInvoice() async {
    if (_selectedBuyer == null || _items.any((i) => !i.isValid)) return;

    setState(() => _isSaving = true);
    try {
      final repo = ref.read(invoiceRepositoryProvider);
      final farmAsync = ref.read(farmsProvider);
      final selectedId = ref.read(selectedFarmIdProvider);
      
      final farm = farmAsync.value?.firstWhere(
        (f) => f.id == selectedId,
        orElse: () => farmAsync.value!.first,
      );

      if (farm == null) throw Exception("Farm not found");

      final invoiceNum = await repo.generateInvoiceNumber();
      final invoice = Invoice(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        invoiceNumber: invoiceNum,
        buyerId: _selectedBuyer!.id,
        buyerName: _selectedBuyer!.name,
        buyerPhone: _selectedBuyer!.phone,
        buyerAddress: _selectedBuyer!.address,
        farmId: farm.id.toString(),
        farmName: farm.name,
        items: _items.map((i) => i.toInvoiceItem()).toList(),
        date: DateTime.now(),
        dueDate: _dueDate,
        notes: _notesController.text.isNotEmpty ? _notesController.text : null,
        createdAt: DateTime.now(),
      );

      await repo.addInvoice(invoice);

      // Update Egg Stock
      final totalQty = invoice.items.fold<double>(0, (sum, item) => sum + item.quantity).toInt();
      if (totalQty > 0) {
        await ref.read(eggStockRepositoryProvider).updateStock(
              -totalQty,
              'Penjualan: ${invoice.invoiceNumber}',
              'sale',
              metadata: {'invoice_id': invoice.id},
            );
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Invoice $invoiceNum berhasil dibuat"),
          backgroundColor: AppColors.limeGreen,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _isSaving = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFmt = NumberFormat.currency(
        symbol: 'Rp ', decimalDigits: 0, locale: 'id_ID');

    final priceCardsAsync = ref.watch(eggPriceCardsProvider);
    final farmsAsync = ref.watch(farmsProvider);
    final selectedFarmId = ref.watch(selectedFarmIdProvider);
    final currentFarm = farmsAsync.value?.firstWhere(
      (f) => f.id == selectedFarmId,
      orElse: () => farmsAsync.value!.first,
    );
    final animalType = currentFarm?.animalType ?? 'Chicken';

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _GlassSheetContainer(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Buat Invoice",
                      style: GoogleFonts.montserrat(
                          fontSize: 18, fontWeight: FontWeight.w600)),
                  IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded))
                ],
              ),
              const SizedBox(height: 24),

              // STEP 1: BUYER
              _buildSectionLabel("Pembeli"),
              const SizedBox(height: 8),
              _buildBuyerSelector(),

              const SizedBox(height: 24),

              // STEP 2: DUE DATE
              _buildSectionLabel("Jatuh Tempo"),
              const SizedBox(height: 8),
              _buildDatePicker(),

              const SizedBox(height: 24),

              // STEP 3: ITEMS (Redesigned & Connected)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildSectionLabel("Item"),
                  TextButton(
                    onPressed: () {
                      final newRow = _ItemRow();
                      if (animalType.toLowerCase().contains('duck')) {
                        newRow.unit = 'butir';
                      } else {
                        newRow.unit = 'kg';
                      }
                      setState(() => _items.add(newRow));
                    },
                    child: Text("+ Tambah Item",
                        style: GoogleFonts.montserrat(
                            color: AppColors.limeGreen,
                            fontWeight: FontWeight.w600,
                            fontSize: 12)),
                  ),
                ],
              ),
              priceCardsAsync.when(
                data: (cards) => ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _items.length,
                  itemBuilder: (context, index) => _buildItemRowWidget(index, cards),
                ),
                loading: () => const Center(
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.limeGreen)),
                error: (e, _) => Text("Error loading grades: $e",
                    style: const TextStyle(color: AppColors.error, fontSize: 12)),
              ),

              const SizedBox(height: 16),

              // SUBTOTAL
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.limeGreen.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Total",
                        style: GoogleFonts.montserrat(fontWeight: FontWeight.w600)),
                    Text(currencyFmt.format(_total),
                        style: GoogleFonts.montserrat(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),

              const SizedBox(height: 8),
              // Buyer moved down if needed, but keeping it at top and moving items under due date

              // NOTES
              if (!_showNotes)
                TextButton(
                  onPressed: () => setState(() => _showNotes = true),
                  child: Text("+ Tambah Catatan",
                      style: GoogleFonts.montserrat(
                          color: AppColors.textMedium.withOpacity(0.7),
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                )
              else ...[
                _buildSectionLabel("Catatan"),
                const SizedBox(height: 8),
                TextField(
                  controller: _notesController,
                  maxLines: 2,
                  style: GoogleFonts.montserrat(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: "Tambahkan catatan...",
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 32),

              // SAVE BUTTON
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveInvoice,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.limeGreen,
                    foregroundColor: AppColors.textDark,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.textDark))
                      : Text(
                          "Buat Invoice",
                          style: GoogleFonts.montserrat(fontWeight: FontWeight.w600),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(
      label.toUpperCase(),
      style: GoogleFonts.montserrat(
          fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMedium),
    );
  }

  Widget _buildBuyerSelector() {
    return GestureDetector(
      onTap: () => _showBuyerPickerDialog(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white.withOpacity(0.1), width: 0.5),
          borderRadius: BorderRadius.circular(14),
          color: Colors.white.withOpacity(0.02),
        ),
        child: Row(
          children: [
            if (_selectedBuyer == null) ...[
              const Icon(Icons.person_add_outlined,
                  color: AppColors.limeGreen, size: 20),
              const SizedBox(width: 12),
              Text("Pilih pembeli...",
                  style: GoogleFonts.montserrat(
                      color: AppColors.textMedium.withOpacity(0.5))),
            ] else ...[
              CircleAvatar(
                radius: 14,
                backgroundColor: AppColors.limeGreen,
                child: Text(_selectedBuyer!.name[0].toUpperCase(),
                    style: const TextStyle(
                        fontSize: 10,
                        color: Colors.black,
                        fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_selectedBuyer!.name,
                      style: GoogleFonts.montserrat(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  if (_selectedBuyer!.phone != null)
                    Text(_selectedBuyer!.phone!,
                        style: GoogleFonts.montserrat(
                            fontSize: 11,
                            color: AppColors.textMedium.withOpacity(0.6))),
                ],
              ),
            ],
            const Spacer(),
            Icon(Icons.chevron_right_rounded,
                color: AppColors.textMedium.withOpacity(0.5)),
          ],
        ),
      ),
    );
  }

  Widget _buildItemRowWidget(int index, List<EggPriceCard> cards) {
    final row = _items[index];
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // GRADE DROPDOWN
              Expanded(
                flex: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: row.selectedGradeId,
                      hint: Text("Pilih Grade",
                          style: GoogleFonts.montserrat(
                              fontSize: 12, color: Colors.white54)),
                      isExpanded: true,
                      dropdownColor: Colors.grey[900],
                      icon: const Icon(Icons.arrow_drop_down,
                          color: AppColors.limeGreen),
                      items: cards.map((c) {
                        return DropdownMenuItem<String>(
                          value: c.id,
                          child: Text(c.label.toUpperCase(),
                              style: GoogleFonts.montserrat(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            row.selectedGradeId = val;
                            final card = cards.firstWhere((c) => c.id == val);
                            row.priceCtrl.text = card.pricePerKg.toInt().toString();
                          });
                        }
                      },
                    ),
                  ),
                ),
              ),
              if (_items.length > 1)
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline,
                      color: AppColors.error, size: 20),
                  onPressed: () => setState(() => _items.removeAt(index)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              // QTY
              Expanded(
                child: TextField(
                  controller: row.qtyCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  style: GoogleFonts.montserrat(fontSize: 13, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    labelText: "Jumlah (${row.unit})",
                    labelStyle: GoogleFonts.montserrat(fontSize: 10, color: Colors.white54),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.05),
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // PRICE
              Expanded(
                child: TextField(
                  controller: row.priceCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  style: GoogleFonts.montserrat(fontSize: 13, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    labelText: "Harga per ${row.unit}",
                    labelStyle: GoogleFonts.montserrat(fontSize: 10, color: Colors.white54),
                    prefixText: "Rp ",
                    prefixStyle: const TextStyle(color: AppColors.limeGreen, fontWeight: FontWeight.bold),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.05),
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDatePicker() {
    return GestureDetector(
      onTap: () async {
        final date = await showDatePicker(
          context: context,
          initialDate: _dueDate,
          firstDate: DateTime.now().subtract(const Duration(days: 30)),
          lastDate: DateTime.now().add(const Duration(days: 365)),
        );
        if (date != null) setState(() => _dueDate = date);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white.withOpacity(0.1), width: 0.5),
          borderRadius: BorderRadius.circular(14),
          color: Colors.white.withOpacity(0.02),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_month_rounded,
                color: AppColors.limeGreen, size: 20),
            const SizedBox(width: 12),
            Text(DateFormat('dd MMMM yyyy').format(_dueDate),
                style: GoogleFonts.montserrat(fontSize: 14)),
            const Spacer(),
            Icon(Icons.chevron_right_rounded,
                color: AppColors.textMedium.withOpacity(0.5)),
          ],
        ),
      ),
    );
  }

  void _showBuyerPickerDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
          child: _BuyerPickerDialog(
            onSelected: (buyer) => setState(() => _selectedBuyer = buyer),
          ),
        ),
      ),
    );
  }
}

class _BuyerPickerDialog extends ConsumerStatefulWidget {
  final Function(Buyer) onSelected;
  const _BuyerPickerDialog({required this.onSelected});

  @override
  ConsumerState<_BuyerPickerDialog> createState() => _BuyerPickerDialogState();
}

class _BuyerPickerDialogState extends ConsumerState<_BuyerPickerDialog> {
  String _search = "";

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final buyersAsync = ref.watch(buyersProvider);

    return Container(
      constraints: const BoxConstraints(maxHeight: 500),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withOpacity(0.80)
            : Colors.white.withOpacity(0.90),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Pilih Pembeli",
                  style: GoogleFonts.montserrat(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded))
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (val) => setState(() => _search = val),
            style: GoogleFonts.montserrat(fontSize: 14),
            decoration: InputDecoration(
              hintText: "Cari pembeli...",
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: buyersAsync.when(
              data: (buyers) {
                final filtered = buyers
                    .where((b) =>
                        b.name.toLowerCase().contains(_search.toLowerCase()))
                    .toList();
                return ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final b = filtered[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: AppColors.limeGreen,
                        child: Text(b.name[0].toUpperCase(),
                            style: const TextStyle(
                                fontSize: 13,
                                color: Colors.black,
                                fontWeight: FontWeight.bold)),
                      ),
                      title: Text(b.name,
                          style: GoogleFonts.montserrat(
                              fontSize: 14, fontWeight: FontWeight.w600)),
                      subtitle: b.phone != null
                          ? Text(b.phone!,
                              style: GoogleFonts.montserrat(fontSize: 11))
                          : null,
                      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                      onTap: () {
                        widget.onSelected(b);
                        Navigator.pop(context);
                      },
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text("Error: $e"),
            ),
          ),
          const Divider(height: 32),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (context) => const _AddBuyerSheet(),
              );
            },
            icon: const Icon(Icons.person_add_rounded, size: 18),
            label: Text("Tambah Pembeli Baru",
                style: GoogleFonts.montserrat(fontWeight: FontWeight.w600)),
            style: TextButton.styleFrom(foregroundColor: AppColors.limeGreen),
          ),
        ],
      ),
    );
  }
}

class _ItemRow {
  String? selectedGradeId;
  final qtyCtrl = TextEditingController();
  final priceCtrl = TextEditingController();
  String unit = 'butir';

  double get subtotal {
    final qty = double.tryParse(qtyCtrl.text) ?? 0;
    final price = double.tryParse(priceCtrl.text) ?? 0;
    return qty * price;
  }

  bool get isValid =>
      selectedGradeId != null &&
      double.tryParse(qtyCtrl.text) != null &&
      double.tryParse(priceCtrl.text) != null;

  InvoiceItem toInvoiceItem() => InvoiceItem(
        description: selectedGradeId ?? '',
        quantity: double.tryParse(qtyCtrl.text) ?? 0,
        unit: unit,
        pricePerUnit: double.tryParse(priceCtrl.text) ?? 0,
      );
}

const transparent = Colors.transparent;
