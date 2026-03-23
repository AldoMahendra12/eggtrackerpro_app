import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart';
import '../models/farm.dart';
import '../models/cage.dart';
import '../models/egg_log.dart';
import '../models/stock_log.dart';
import '../models/invoice.dart';
import '../providers/financial_report_provider.dart';
import 'package:printing/printing.dart';

class PdfService {
  static Future<Uint8List> generatePdfBytes({
    required PdfPageFormat format,
    required Farm farm,
    required List<EggLog> logs,
    required List<Cage> cages,
    required DateTime start,
    required DateTime end,
    String languageCode = 'en',
    FinancialReportData? financialData,
    List<EggPriceCard>? eggPrices,
    List<StockLog>? stockLogs,
  }) async {
    final pdf = pw.Document();
    final bool isId = languageCode == 'id';
    final pdfLocale = isId ? 'id' : 'en';

    // Localized strings for PDF
    final Map<String, String> s = isId ? {
      'confidential': 'Rahasia · Hanya untuk Internal',
      'page': 'Halaman',
      'of': 'dari',
      'generated': 'Dibuat pada',
      'productionReport': 'Laporan Produksi',
      'totalEggs': 'TOTAL TELUR',
      'goodEggs': 'TELUR BAIK',
      'avgYield': 'HASIL %',
      'fcr': 'FCR',
      'butir': 'butir',
      'summary': 'RINGKASAN PRODUKSI',
      'barnOverview': 'RINGKASAN KANDANG',
      'dailyLog': 'LOG PRODUKSI HARIAN',
      'financialSummary': 'RINGKASAN KEUANGAN',
      'totalRevenue': 'TOTAL PENDAPATAN',
      'totalExpenses': 'TOTAL PENGELUARAN',
      'netProfit': 'LABA BERSIH',
      'netLoss': 'RUGI BERSIH',
      'expenseBreakdown': 'RINCIAN PENGELUARAN',
      'category': 'Kategori',
      'amount': 'Jumlah',
      'percentOfTotal': '% dari Total',
      'perEgg': 'Per Butir (Rp)',
      'feedCost': 'Biaya Pakan',
      'otherCosts': 'Biaya Lainnya',
      'priceTrend': 'TREN HARGA TELUR (30 HARI)',
      'eggPriceCards': 'HARGA TELUR (KARTU)',
      'feedStockHistory': 'RIWAYAT STOK PAKAN',
      'type': 'Tipe',
      'notes': 'Catatan',
      'balance': 'Saldo (kg)',
    } : {
      'confidential': 'Confidential · Internal Use Only',
      'page': 'Page',
      'of': 'of',
      'generated': 'Generated',
      'productionReport': 'Production Report',
      'totalEggs': 'TOTAL EGGS',
      'goodEggs': 'GOOD EGGS',
      'avgYield': 'AVG YIELD %',
      'fcr': 'FCR',
      'butir': 'eggs',
      'summary': 'PRODUCTION SUMMARY',
      'barnOverview': 'BARN OVERVIEW',
      'dailyLog': 'DAILY PRODUCTION LOG',
      'financialSummary': 'FINANCIAL SUMMARY',
      'totalRevenue': 'TOTAL REVENUE',
      'totalExpenses': 'TOTAL EXPENSES',
      'netProfit': 'NET PROFIT',
      'netLoss': 'NET LOSS',
      'expenseBreakdown': 'EXPENSE BREAKDOWN',
      'category': 'Category',
      'amount': 'Amount',
      'percentOfTotal': '% of Total',
      'perEgg': 'Per Egg (Rp)',
      'feedCost': 'Feed Cost',
      'otherCosts': 'Other Costs',
      'priceTrend': 'EGG PRICE MONTHLY TREND',
      'eggPriceCards': 'EGG PRICES CARDS',
      'feedStockHistory': 'FEED STOCK HISTORY',
      'type': 'Type',
      'notes': 'Notes',
      'balance': 'Balance (kg)',
    };

    // ─────────────────────────────────────────────────────────
    // DESIGN SYSTEM — COLORS & FONTS
    // ─────────────────────────────────────────────────────────
    final darkGreen = PdfColor.fromHex('#1A2E00');
    final midGreen = PdfColor.fromHex('#2D4A00');
    final limeGreen = PdfColor.fromHex('#C5F135');
    final lightGreenBg = PdfColor.fromHex('#F0F4EB');
    final offWhite = PdfColor.fromHex('#F7F9F4');
    final warmOrange = PdfColor.fromHex('#FFF8F0');
    final textDark = PdfColor.fromHex('#1A1A1A');
    final textMid = PdfColor.fromHex('#444444');
    final textLight = PdfColor.fromHex('#888888');
    final textFaint = PdfColor.fromHex('#BBBBBB');
    final goodGreen = PdfColor.fromHex('#3B6D11');
    final badRed = PdfColor.fromHex('#C0392B');
    final dividerGray = PdfColor.fromHex('#F0F0F0');
    final expenseText = PdfColor.fromHex('#633806');

    final baseFont = pw.Font.helvetica();
    final boldFont = pw.Font.helveticaBold();

    final currencyFmt = NumberFormat.currency(
      symbol: 'Rp ',
      decimalDigits: 0,
      locale: 'id_ID',
    );

    // ─────────────────────────────────────────────────────────
    // 1. Calculations & Grouping
    // ─────────────────────────────────────────────────────────
    final totalEggs = logs.fold<int>(0, (sum, l) => sum + l.totalEggs);
    final goodEggs = logs.fold<int>(0, (sum, l) => sum + l.goodEggs);
    final yieldPctVal = totalEggs > 0 ? (goodEggs / totalEggs * 100) : 0.0;
    final yieldPct = yieldPctVal.toStringAsFixed(1);

    // Group logs by date
    final Map<String, List<EggLog>> groupedLogs = {};
    for (var log in logs) {
      final dateKey = DateFormat('yyyy-MM-dd').format(log.date);
      if (!groupedLogs.containsKey(dateKey)) {
        groupedLogs[dateKey] = [];
      }
      groupedLogs[dateKey]!.add(log);
    }

    // Sort dates (ASCENDING)
    final sortedDateKeys = groupedLogs.keys.toList()
      ..sort((a, b) => a.compareTo(b));

    // Unique barns in logs
    final Set<int> cageIds = logs.map((l) => l.cageId).toSet();
    final List<Cage> involvedCages =
        cages.where((c) => cageIds.contains(c.id)).toList();

    // FCR Calculation
    double totalFeedUsed = 0;
    double totalProducedWeight = 0;
    for (var log in logs) {
      if (log.feedKg != null && log.feedKg! > 0) {
        totalFeedUsed += log.feedKg!;
        String birdType = 'chicken';
        final cage = involvedCages.cast<Cage?>().firstWhere(
            (c) => c?.id == log.cageId,
            orElse: () =>
                involvedCages.isNotEmpty ? involvedCages.first : null);
        if (cage != null) birdType = cage.birdType;

        final avgWt = birdType.toLowerCase().contains('duck') ? 0.07 : 0.062;
        totalProducedWeight += (log.eggWeightKg != null && log.eggWeightKg! > 0)
            ? log.eggWeightKg!
            : (log.totalEggs * avgWt);
      }
    }
    final fcrValue =
        totalProducedWeight > 0 ? totalFeedUsed / totalProducedWeight : 0.0;

    // ─────────────────────────────────────────────────────────
    // 2. Build the Document
    // ─────────────────────────────────────────────────────────
    pdf.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(base: baseFont, bold: boldFont),
        footer: (context) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 12),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(s['confidential']!,
                  style: pw.TextStyle(fontSize: 8, color: textFaint)),
              pw.Text('EGG TRACKER PRO',
                  style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                      color: textFaint)),
              pw.Text('${s['page']} ${context.pageNumber} ${s['of']} ${context.pagesCount}',
                  style: pw.TextStyle(fontSize: 8, color: textFaint)),
            ],
          ),
        ),
        build: (context) => [
          // SECTION 1 — HEADER
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(24),
            decoration: pw.BoxDecoration(
                color: darkGreen, borderRadius: pw.BorderRadius.circular(14)),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Left — App label + Report title + Generated date
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('EGG TRACKER PRO',
                        style: pw.TextStyle(
                            color: limeGreen,
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 1.5)),
                    pw.SizedBox(height: 8),
                    pw.Text(s['productionReport']!,
                        style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 22,
                            fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 6),
                    pw.Text(
                        '${s['generated']} ${DateFormat('dd MMM yyyy HH:mm', pdfLocale).format(DateTime.now())}',
                        style: pw.TextStyle(
                            color: PdfColor.fromHex('#7DA320'), fontSize: 9)),
                  ],
                ),
                // Right — Farm info + Date pill
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(farm.name,
                        style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold)),
                    pw.Text(farm.location ?? farm.address ?? '',
                        style: pw.TextStyle(color: textFaint, fontSize: 9)),
                    if (farm.ownerName != null) ...[
                      pw.SizedBox(height: 2),
                      pw.Text(farm.ownerName!,
                          style: pw.TextStyle(color: textFaint, fontSize: 9)),
                    ],
                    pw.SizedBox(height: 12),
                    pw.Text(
                      '${DateFormat('dd MMM', pdfLocale).format(start)} - ${DateFormat('dd MMM yyyy', pdfLocale).format(end)}',
                      style: pw.TextStyle(
                          color: limeGreen,
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),



          // SECTION 2 — PRODUCTION SUMMARY
          _sectionLabel(s['summary']!, textLight),
          pw.Row(
            children: [
              pw.Expanded(
                  child: _buildSummaryTile(
                      s['totalEggs']!,
                      totalEggs.toString(),
                      s['butir']!,
                      darkGreen,
                      limeGreen,
                      limeGreen,
                      textLight)),
              pw.SizedBox(width: 10),
              pw.Expanded(
                  child: _buildSummaryTile(
                      s['goodEggs']!,
                      goodEggs.toString(),
                      '',
                      lightGreenBg,
                      textLight,
                      midGreen,
                      textLight)),
              pw.SizedBox(width: 10),
              pw.Expanded(
                  child: _buildSummaryTile(s['avgYield']!,
                      yieldPct, '%', offWhite, textLight, textDark, textLight)),
              pw.SizedBox(width: 10),
              pw.Expanded(
                  child: _buildSummaryTile(s['fcr']!, fcrValue.toStringAsFixed(2),
                      'kg/kg', offWhite, textLight, textDark, textLight)),
            ],
          ),

          // SECTION 3 — BARN OVERVIEW
          _sectionLabel(s['barnOverview']!, textLight),
          pw.Wrap(
            spacing: 10,
            runSpacing: 10,
            children: involvedCages.asMap().entries.map((e) {
              final idx = e.key;
              final cage = e.value;
              final dotColor = idx == 0
                  ? limeGreen
                  : idx == 1
                      ? PdfColor.fromHex('#9C7DFC')
                      : idx == 2
                          ? PdfColor.fromHex('#FF9800')
                          : limeGreen;
              final cageTotal = logs
                  .where((l) => l.cageId == cage.id)
                  .fold(0, (s, l) => s + l.totalEggs);
              return pw.Container(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: pw.BoxDecoration(
                    borderRadius: pw.BorderRadius.circular(10),
                    border: pw.Border.all(color: dividerGray, width: 0.5)),
                child: pw.Row(
                  mainAxisSize: pw.MainAxisSize.min,
                  children: [
                    pw.Container(
                        width: 8,
                        height: 8,
                        decoration: pw.BoxDecoration(
                            color: dotColor, shape: pw.BoxShape.circle)),
                    pw.SizedBox(width: 8),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(cage.name,
                            style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: textDark)),
                        pw.Text('${cage.totalBirds} ${cage.birdType}',
                            style: pw.TextStyle(fontSize: 9, color: textLight)),
                      ],
                    ),
                    pw.SizedBox(width: 16),
                    pw.Text(cageTotal.toString(),
                        style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: goodGreen)),
                  ],
                ),
              );
            }).toList(),
          ),

          // SECTION 4 — DAILY LOG
          _sectionLabel(s['dailyLog']!, textLight),
          pw.Table(
            border: pw.TableBorder(
                horizontalInside:
                    pw.BorderSide(color: dividerGray, width: 0.5)),
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: lightGreenBg),
                children: [
                  _buildTableCell(isId ? 'Tanggal' : 'Date',
                      isHeader: true,
                      involvedCagesCount: involvedCages.length,
                      align: pw.Alignment.centerLeft,
                      textMid: textMid),
                  ...involvedCages.map((c) => _buildTableCell(c.name,
                      isHeader: true,
                      involvedCagesCount: involvedCages.length,
                      textMid: textMid)),
                  _buildTableCell('Total',
                      isHeader: true,
                      involvedCagesCount: involvedCages.length,
                      textMid: textMid),
                  _buildTableCell(isId ? 'Pecah' : 'Broken',
                      isHeader: true,
                      involvedCagesCount: involvedCages.length,
                      textMid: textMid),
                  _buildTableCell('Mortal.',
                      isHeader: true,
                      involvedCagesCount: involvedCages.length,
                      textMid: textMid),
                  _buildTableCell(isId ? 'Pakan' : 'Feed',
                      isHeader: true,
                      involvedCagesCount: involvedCages.length,
                      textMid: textMid),
                  _buildTableCell(isId ? 'Hasil%' : 'Yield%',
                      isHeader: true,
                      involvedCagesCount: involvedCages.length,
                      textMid: textMid),
                  _buildTableCell(isId ? 'Catatan' : 'Notes',
                      isHeader: true,
                      involvedCagesCount: involvedCages.length,
                      align: pw.Alignment.centerLeft,
                      textMid: textMid),
                ],
              ),
              ...sortedDateKeys.asMap().entries.map((entry) {
                final idx = entry.key;
                final dateK = entry.value;
                final dLogs = groupedLogs[dateK]!;
                final dTotal = dLogs.fold<int>(0, (s, l) => s + l.totalEggs);
                final dBroken = dLogs.fold<int>(0, (s, l) => s + l.brokenEggs);
                final dGood = dLogs.fold<int>(0, (s, l) => s + l.goodEggs);
                final dMort =
                    dLogs.fold<int>(0, (s, l) => s + l.mortalityCount);
                final dFeed =
                    dLogs.fold<double>(0.0, (s, l) => s + (l.feedKg ?? 0.0));
                final dYield = dTotal > 0 ? (dGood / dTotal * 100) : 0.0;
                String dNotes = '-';
                for (var l in dLogs) {
                  if (l.notes != null && l.notes!.isNotEmpty) {
                    dNotes = l.notes!;
                    break;
                  }
                }
                if (dNotes.length > 20) {
                  dNotes = '${dNotes.substring(0, 18)}...';
                }

                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                      color: idx % 2 == 0 ? PdfColors.white : offWhite),
                  children: [
                    _buildTableCell(
                        DateFormat('dd MMM', pdfLocale).format(DateTime.parse(dateK)),
                        align: pw.Alignment.centerLeft,
                        involvedCagesCount: involvedCages.length,
                        textDark: textDark),
                    ...involvedCages.map((c) {
                      final cLog = dLogs.cast<EggLog?>().firstWhere(
                          (l) => l?.cageId == c.id,
                          orElse: () => null);
                      return _buildTableCell(
                          cLog != null ? cLog.totalEggs.toString() : '-',
                          involvedCagesCount: involvedCages.length,
                          textDark: textDark);
                    }),
                    _buildTableCell(dTotal.toString(),
                        style: pw.TextStyle(
                            color: goodGreen,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: involvedCages.length > 3 ? 7 : 8),
                        involvedCagesCount: involvedCages.length),
                    _buildTableCell(dBroken.toString(),
                        style: pw.TextStyle(
                            color: dBroken > 0 ? badRed : textLight,
                            fontSize: involvedCages.length > 3 ? 7 : 8),
                        involvedCagesCount: involvedCages.length),
                    _buildTableCell(dMort.toString(),
                        style: pw.TextStyle(
                            color: dMort > 0 ? badRed : textLight,
                            fontSize: involvedCages.length > 3 ? 7 : 8),
                        involvedCagesCount: involvedCages.length),
                    _buildTableCell(dFeed > 0 ? dFeed.toStringAsFixed(1) : '-',
                        involvedCagesCount: involvedCages.length,
                        textDark: textDark),
                    _buildTableCell('${dYield.toStringAsFixed(1)}%',
                        style: pw.TextStyle(
                            color: dYield >= 95 ? goodGreen : textDark,
                            fontSize: involvedCages.length > 3 ? 7 : 8),
                        involvedCagesCount: involvedCages.length),
                    _buildTableCell(dNotes,
                        align: pw.Alignment.centerLeft,
                        style: pw.TextStyle(
                            color: textLight,
                            fontSize: 7,
                            fontStyle: pw.FontStyle.italic),
                        involvedCagesCount: involvedCages.length),
                  ],
                );
              }),
              // TOTAL ROW
              pw.TableRow(
                decoration: pw.BoxDecoration(color: darkGreen),
                children: [
                  _buildTableCell('TOTAL',
                      style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8),
                      align: pw.Alignment.centerLeft,
                      involvedCagesCount: involvedCages.length),
                  ...involvedCages.map((c) => _buildTableCell(
                      logs
                          .where((l) => l.cageId == c.id)
                          .fold(0, (s, l) => s + l.totalEggs)
                          .toString(),
                      style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8),
                      involvedCagesCount: involvedCages.length)),
                  _buildTableCell(totalEggs.toString(),
                      style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8),
                      involvedCagesCount: involvedCages.length),
                  _buildTableCell(
                      logs
                          .fold<int>(0, (s, l) => s + l.brokenEggs)
                          .toString(),
                      style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8),
                      involvedCagesCount: involvedCages.length),
                  _buildTableCell(
                      logs
                          .fold<int>(0, (s, l) => s + l.mortalityCount)
                          .toString(),
                      style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8),
                      involvedCagesCount: involvedCages.length),
                  _buildTableCell(totalFeedUsed.toStringAsFixed(1),
                      style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8),
                      involvedCagesCount: involvedCages.length),
                  _buildTableCell('$yieldPct%',
                      style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8),
                      involvedCagesCount: involvedCages.length),
                  _buildTableCell('-',
                      style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8),
                      involvedCagesCount: involvedCages.length),
                ],
              ),
            ],
          ),

          // SECTION 5 — FINANCIAL
          if (financialData != null) ...[
            pw.NewPage(),
            _sectionLabel(s['financialSummary']!, textLight),
            pw.Row(
              children: [
                pw.Expanded(
                    child: _buildFinancialCard(
                        s['totalRevenue']!,
                        currencyFmt.format(financialData.totalRevenue),
                        totalEggs > 0
                            ? 'Rp ${(financialData.totalRevenue / totalEggs).toStringAsFixed(0)}/${isId ? 'butir' : 'egg'}'
                            : 'Rp 0/${isId ? 'butir' : 'egg'}',
                        lightGreenBg,
                        goodGreen,
                        darkGreen,
                        goodGreen)),
                pw.SizedBox(width: 10),
                pw.Expanded(
                    child: _buildFinancialCard(
                        s['totalExpenses']!,
                        currencyFmt.format(financialData.totalFeedCost +
                            financialData.totalOtherCost),
                        isId ? 'Pakan + pengeluaran lain' : 'Feed + other costs',
                        warmOrange,
                        expenseText,
                        expenseText,
                        PdfColor.fromHex('#854F0B'))),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: financialData.netProfit >= 0
                      ? _buildFinancialCard(
                          s['netProfit']!,
                          currencyFmt.format(financialData.netProfit),
                          'Margin: ${financialData.profitMargin.toStringAsFixed(1)}%',
                          darkGreen,
                          limeGreen,
                          limeGreen,
                          limeGreen)
                      : _buildFinancialCard(
                          s['netLoss']!,
                          currencyFmt.format(financialData.netProfit.abs()),
                          'Margin: ${financialData.profitMargin.toStringAsFixed(1)}%',
                          PdfColor.fromHex('#3C1010'),
                          PdfColor.fromHex('#F09595'),
                          PdfColor.fromHex('#FF8080'),
                          PdfColor.fromHex('#F09595')),
                ),
              ],
            ),

            // SECTION 6 — EXPENSES
            _sectionLabel(s['expenseBreakdown']!, textLight),
            pw.Table(
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: lightGreenBg),
                  children: [
                    _buildTableCell(s['category']!,
                        isHeader: true,
                        align: pw.Alignment.centerLeft,
                        textMid: textMid),
                    _buildTableCell(s['amount']!, isHeader: true, textMid: textMid),
                    _buildTableCell(s['percentOfTotal']!,
                        isHeader: true, textMid: textMid),
                    _buildTableCell(s['perEgg']!,
                        isHeader: true, textMid: textMid),
                  ],
                ),
                  if (financialData.totalFeedCost > 0)
                    _buildFinancialRow(
                        s['feedCost']!,
                        financialData.totalFeedCost,
                        financialData.totalFeedCost +
                            financialData.totalOtherCost,
                        totalEggs,
                        currencyFmt,
                        textDark),
                  ...() {
                    final days = end.difference(start).inDays + 1;
                    final factor = days / 30.0;
                    final rows = <pw.TableRow>[];

                    double customProRatedTotal = 0;
                    for (var cost in financialData.customCosts) {
                      final proRated = cost.amount * factor;
                      customProRatedTotal += proRated;
                      rows.add(_buildFinancialRow(
                          cost.label,
                          proRated,
                          financialData.totalFeedCost +
                              financialData.totalOtherCost,
                          totalEggs,
                          currencyFmt,
                          textDark));
                    }

                    // Show generic other costs if there's a significant remainder
                    final remainder =
                        financialData.totalOtherCost - customProRatedTotal;
                    if (remainder > 10) {
                      rows.add(_buildFinancialRow(
                          isId ? 'Biaya operasional lain' : 'Other operational costs',
                          remainder,
                          financialData.totalFeedCost +
                              financialData.totalOtherCost,
                          totalEggs,
                          currencyFmt,
                          textDark));
                    }
                    return rows;
                  }(),
                // Only show generic 'Other Costs' if there was a base amount not covered by custom entries
                // though in the new UI plan, otherCostsPerMonth might be removed.
                // For safety, if there's a discrepancy, we could show it, but typically they should match now.
                // Let's just use the customCosts breakdown as requested.
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: darkGreen),
                  children: [
                    _buildTableCell('TOTAL',
                        style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8),
                        align: pw.Alignment.centerLeft),
                    _buildTableCell(
                        currencyFmt.format(financialData.totalFeedCost +
                            financialData.totalOtherCost),
                        style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8)),
                    _buildTableCell('100%',
                        style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8)),
                    _buildTableCell(
                        totalEggs > 0
                            ? currencyFmt
                                .format((financialData.totalFeedCost +
                                        financialData.totalOtherCost) /
                                    totalEggs)
                                .replaceAll('Rp ', '')
                            : '0',
                        style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8)),
                  ],
                ),
              ],
            ),

            if (logs.where((l) => l.eggPrice != null && l.eggPrice! > 0).isNotEmpty) ...[
              pw.SizedBox(height: 20),
              _sectionLabel(s['priceTrend']!, textLight),
              pw.SizedBox(height: 10),
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: offWhite,
                  borderRadius: pw.BorderRadius.circular(10),
                  border: pw.Border.all(color: dividerGray, width: 0.5),
                ),
                child: _buildEggPriceChart(logs, limeGreen, darkGreen, goodGreen, currencyFmt, textMid),
              ),
            ],

            if (eggPrices != null && eggPrices.isNotEmpty) ...[
              pw.SizedBox(height: 20),
              _sectionLabel(s['eggPriceCards']!, textLight),
              pw.Wrap(
                spacing: 12,
                runSpacing: 12,
                children: eggPrices.map((card) {
                  return pw.Container(
                    width: 140,
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      color: offWhite,
                      borderRadius: pw.BorderRadius.circular(10),
                      border: pw.Border.all(color: dividerGray, width: 0.5),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          card.label.isNotEmpty
                              ? card.label.toUpperCase()
                              : 'GRADE',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            color: textMid,
                            letterSpacing: 0.5,
                          ),
                        ),
                        pw.SizedBox(height: 6),
                        pw.Text(
                          currencyFmt.format(card.pricePerKg),
                          style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                            color: goodGreen,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          '/kg',
                          style: pw.TextStyle(
                            fontSize: 7,
                            color: textLight,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],

            // SECTION 7 — FEED STOCK HISTORY
            if (stockLogs != null && stockLogs.isNotEmpty) ...[
              pw.SizedBox(height: 20),
              _sectionLabel(s['feedStockHistory']!, textLight),
              pw.Table(
                border: pw.TableBorder(
                    horizontalInside: pw.BorderSide(color: dividerGray, width: 0.5)),
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: lightGreenBg),
                    children: [
                      _buildTableCell(isId ? 'Tanggal' : 'Date',
                          isHeader: true, align: pw.Alignment.centerLeft, textMid: textMid),
                      _buildTableCell(s['type']!, isHeader: true, align: pw.Alignment.centerLeft, textMid: textMid),
                      _buildTableCell(s['notes']!, isHeader: true, align: pw.Alignment.centerLeft, textMid: textMid),
                      _buildTableCell(s['amount']!, isHeader: true, textMid: textMid),
                    ],
                  ),
                  ...stockLogs.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final log = entry.value;
                    
                    String typeStr = log.type;
                    if (log.type == 'AUTO_DECAY') typeStr = isId ? 'Pengurangan Otomatis' : 'Auto Decay';
                    if (log.type == 'MANUAL_ADJ') typeStr = isId ? 'Ajustmen Manual' : 'Manual Adj';
                    
                    final isPositive = log.amountKg > 0;
                    final sign = isPositive ? '+' : '';
                    final valColor = isPositive ? goodGreen : (log.amountKg < 0 ? badRed : textDark);

                    return pw.TableRow(
                      decoration: pw.BoxDecoration(color: idx % 2 == 0 ? PdfColors.white : offWhite),
                      children: [
                        _buildTableCell(DateFormat('dd MMM HH:mm', pdfLocale).format(log.timestamp),
                            align: pw.Alignment.centerLeft, textDark: textDark),
                        _buildTableCell(typeStr, align: pw.Alignment.centerLeft, textDark: textDark),
                        _buildTableCell(log.notes ?? log.reason ?? '-', align: pw.Alignment.centerLeft, textDark: textLight),
                        _buildTableCell('$sign${log.amountKg.toStringAsFixed(1)} kg',
                            style: pw.TextStyle(color: valColor, fontSize: 8, fontWeight: pw.FontWeight.bold)),
                      ],
                    );
                  }),
                ],
              ),
            ],
          ],
        ],
      ),
    );

    return pdf.save();
  }

  static Future<Uint8List> generateInvoicePdf({
    required Invoice invoice,
    required Farm farm,
    String languageCode = 'id',
  }) async {
    final pdf = pw.Document();
    final bool isId = languageCode == 'id';
    
    // Localized strings
    final Map<String, String> s = isId ? {
      'invoice': 'INVOICE',
      'created': 'Dibuat',
      'summary': 'RINGKASAN INVOICE',
      'totalBill': 'TOTAL TAGIHAN',
      'itemCount': 'JUMLAH ITEM',
      'status': 'STATUS',
      'dueDate': 'JATUH TEMPO',
      'info': 'INFORMASI INVOICE',
      'from': 'DARI',
      'to': 'KEPADA',
      'details': 'RINCIAN ITEM',
      'no': 'NO.',
      'desc': 'DESKRIPSI',
      'qty': 'QTY',
      'unit': 'SATUAN',
      'price': 'HARGA/UNIT',
      'subtotal': 'SUBTOTAL',
      'notes': 'CATATAN',
      'gratitude': 'Terima kasih atas kepercayaan Anda.',
      'remindPayment': 'Silakan lakukan pembayaran sebelum tanggal jatuh tempo.',
      'owner': 'Pemilik / Owner',
      'transferNote': 'Harap transfer ke rekening',
      'daysAgo': 'hari yang lalu',
      'today': 'Hari ini',
      'daysLeft': 'hari lagi',
      'items': 'item',
    } : {
      'invoice': 'INVOICE',
      'created': 'Created',
      'summary': 'INVOICE SUMMARY',
      'totalBill': 'TOTAL BILL',
      'itemCount': 'ITEM COUNT',
      'status': 'STATUS',
      'dueDate': 'DUE DATE',
      'info': 'INVOICE INFORMATION',
      'from': 'FROM',
      'to': 'TO',
      'details': 'ITEM DETAILS',
      'no': 'NO.',
      'desc': 'DESCRIPTION',
      'qty': 'QTY',
      'unit': 'UNIT',
      'price': 'PRICE/UNIT',
      'subtotal': 'SUBTOTAL',
      'notes': 'NOTES',
      'gratitude': 'Thank you for your business.',
      'remindPayment': 'Please settle the payment before the due date.',
      'owner': 'Owner',
      'transferNote': 'Please transfer to account',
      'daysAgo': 'days ago',
      'today': 'Today',
      'daysLeft': 'days left',
      'items': 'items',
    };

    // Load Fonts
    final regular = await PdfGoogleFonts.montserratRegular();
    final bold = await PdfGoogleFonts.montserratBold();
    final italic = await PdfGoogleFonts.montserratItalic();

    // Colors
    final darkGreen = PdfColor.fromHex('#1A2E00');
    final limeGreen = PdfColor.fromHex('#C5F135');
    final offWhite = PdfColor.fromHex('#F7F9F4');
    final textDark = PdfColor.fromHex('#1A1A1A');
    final textMid = PdfColor.fromHex('#444444');
    final textLight = PdfColor.fromHex('#888888');

    final currencyFmt = NumberFormat.currency(
      symbol: 'Rp',
      decimalDigits: 0,
      locale: 'id_ID',
    );

    // Calculations
    final int totalItems = invoice.items.length;
    final int daysToDue = invoice.dueDate.difference(DateTime.now()).inDays;
    final String dueLabel = daysToDue < 0 
        ? '${daysToDue.abs()} ${s['daysAgo']!}' 
        : (daysToDue == 0 ? s['today']! : '$daysToDue ${s['daysLeft']!}');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        theme: pw.ThemeData.withFont(
          base: regular,
          bold: bold,
          italic: italic,
        ),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 12),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(isId ? 'Rahasia · Hanya untuk Internal' : 'Confidential · Internal Use Only',
                  style: pw.TextStyle(fontSize: 7, color: textLight)),
              pw.Text('EGG TRACKER PRO',
                  style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: textLight)),
              pw.Text('${isId ? 'Halaman' : 'Page'} ${context.pageNumber} ${isId ? 'dari' : 'of'} ${context.pagesCount}',
                  style: pw.TextStyle(fontSize: 7, color: textLight)),
            ],
          ),
        ),
        build: (context) => [
          // 1. HEADER
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: darkGreen,
              borderRadius: pw.BorderRadius.circular(16),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('EGG TRACKER PRO',
                        style: pw.TextStyle(color: limeGreen, fontSize: 8, fontWeight: pw.FontWeight.bold, letterSpacing: 1.2)),
                    pw.SizedBox(height: 8),
                    pw.Text(s['invoice']!,
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 32, fontWeight: pw.FontWeight.bold, letterSpacing: -0.5)),
                    pw.SizedBox(height: 4),
                    pw.Text(invoice.invoiceNumber,
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 14)),
                    pw.SizedBox(height: 4),
                    pw.Text('${s['created']!}: ${DateFormat('dd MMM yyyy HH:mm', languageCode).format(invoice.date)}',
                        style: pw.TextStyle(color: PdfColor.fromHex('#7DA320'), fontSize: 8)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(farm.name,
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 14, fontWeight: pw.FontWeight.bold)),
                    if (farm.location != null || farm.address != null)
                      pw.Text(farm.location ?? farm.address ?? '',
                        style: pw.TextStyle(color: const PdfColor(1, 1, 1, 0.7), fontSize: 9)),
                    if (farm.ownerName != null)
                      pw.Text(farm.ownerName!,
                          style: pw.TextStyle(color: const PdfColor(1, 1, 1, 0.5), fontSize: 9)),
                    pw.SizedBox(height: 12),
                    _buildStatusBadge(invoice.effectiveStatus, isId),
                    pw.SizedBox(height: 8),
                    pw.Text('${isId ? 'Tgl' : 'Date'}: ${DateFormat('dd MMM yyyy', languageCode).format(invoice.date)}',
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 9)),
                    pw.Text('${isId ? 'Jatuh Tempo' : 'Due Date'}: ${DateFormat('dd MMM yyyy', languageCode).format(invoice.dueDate)}',
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 14),

          // 2. CONSOLIDATED SUMMARY
          _sectionLabel(s['summary']!, textLight),
          pw.Row(
            children: [
              pw.Expanded(
                flex: 2,
                child: _buildSummaryBox(
                  label: s['totalBill']!,
                  value: currencyFmt.format(invoice.total),
                  bg: darkGreen,
                  labelColor: limeGreen,
                  valueColor: limeGreen,
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Expanded(
                child: _buildSummaryBox(
                  label: s['itemCount']!,
                  value: '$totalItems ${s['items']!}',
                  bg: offWhite,
                  labelColor: textLight,
                  valueColor: textDark,
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Expanded(
                child: _buildSummaryBox(
                  label: s['status']!,
                  value: _getStatusLabel(invoice.effectiveStatus, isId),
                  bg: offWhite,
                  labelColor: textLight,
                  valueColor: _getStatusPdfColor(invoice.effectiveStatus),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Expanded(
                flex: 2,
                child: _buildPaymentSummaryBox(
                  label: s['dueDate']!,
                  value: DateFormat('dd MMM yyyy', languageCode).format(invoice.dueDate),
                  subValue: dueLabel,
                  bg: PdfColor.fromHex('#FFF8F0'),
                  valueColor: textDark,
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 14),

          // 3. INFORMASI INVOICE
          _sectionLabel(s['info']!, textLight),
          pw.Row(
            children: [
              pw.Expanded(
                child: _buildInfoBox(
                  title: s['from']!,
                  name: farm.name,
                  sub1: farm.ownerName,
                  sub2: farm.location ?? farm.address,
                  accentColor: limeGreen,
                  bg: offWhite,
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: _buildInfoBox(
                  title: s['to']!,
                  name: invoice.buyerName,
                  sub1: invoice.buyerPhone,
                  sub2: invoice.buyerAddress,
                  accentColor: limeGreen,
                  bg: offWhite,
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 14),

          // 4. RINCIAN ITEM
          _sectionLabel(s['details']!, textLight),
          pw.Table(
            columnWidths: {
              0: const pw.FixedColumnWidth(30),
              1: const pw.FlexColumnWidth(),
              2: const pw.FixedColumnWidth(60),
              3: const pw.FixedColumnWidth(60),
              4: const pw.FixedColumnWidth(80),
              5: const pw.FixedColumnWidth(100),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: offWhite),
                children: [
                  _buildInvoiceTableCell(s['no']!, isHeader: true, align: pw.Alignment.centerLeft),
                  _buildInvoiceTableCell(s['desc']!, isHeader: true, align: pw.Alignment.centerLeft),
                  _buildInvoiceTableCell(s['qty']!, isHeader: true, align: pw.Alignment.center),
                  _buildInvoiceTableCell(s['unit']!, isHeader: true, align: pw.Alignment.center),
                  _buildInvoiceTableCell(s['price']!, isHeader: true, align: pw.Alignment.centerRight),
                  _buildInvoiceTableCell(s['subtotal']!, isHeader: true, align: pw.Alignment.centerRight),
                ],
              ),
              ...invoice.items.asMap().entries.map((e) {
                final i = e.value;
                final isEven = e.key % 2 == 1;
                return pw.TableRow(
                  decoration: isEven ? pw.BoxDecoration(color: const PdfColor(0.97, 0.98, 0.95, 0.5)) : null,
                  children: [
                    _buildInvoiceTableCell((e.key + 1).toString(), align: pw.Alignment.centerLeft),
                    _buildInvoiceTableCell(i.description, align: pw.Alignment.centerLeft),
                    _buildInvoiceTableCell(i.quantity.toStringAsFixed(0), align: pw.Alignment.center),
                    _buildInvoiceTableCell(i.unit, align: pw.Alignment.center),
                    _buildInvoiceTableCell(currencyFmt.format(i.pricePerUnit).replaceAll('Rp', ''), align: pw.Alignment.centerRight),
                    _buildInvoiceTableCell(currencyFmt.format(i.subtotal).replaceAll('Rp', ''), align: pw.Alignment.centerRight),
                  ],
                );
              }),
              // Total Row
              pw.TableRow(
                decoration: pw.BoxDecoration(color: darkGreen),
                children: [
                  pw.Container(),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(10),
                    child: pw.Text('TOTAL', style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10)),
                  ),
                  pw.Container(),
                  pw.Container(),
                  pw.Container(),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(10),
                    child: pw.Text(currencyFmt.format(invoice.total),
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(color: limeGreen, fontWeight: pw.FontWeight.bold, fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 14),

          // 5. CATATAN
          if (invoice.notes != null && invoice.notes!.isNotEmpty || s['transferNote'] != null) ...[
            _sectionLabel(s['notes']!, textLight),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: offWhite,
                borderRadius: pw.BorderRadius.circular(12),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (invoice.notes != null && invoice.notes!.isNotEmpty || s['transferNote'] != null)
                    pw.Text(
                      invoice.notes ?? s['transferNote']!,
                      style: pw.TextStyle(fontSize: 9, color: textMid, fontStyle: pw.FontStyle.italic),
                    ),
                ],
              ),
            ),
          ],

          pw.SizedBox(height: 24),

          // 6. SIGNATURE AREA
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(s['gratitude']!,
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: textDark)),
                  pw.Text(s['remindPayment']!,
                      style: pw.TextStyle(fontSize: 8, color: textLight)),
                  pw.Text(farm.name, style: pw.TextStyle(fontSize: 8, color: limeGreen, fontWeight: pw.FontWeight.bold)),
                ],
              ),
              pw.Column(
                children: [
                  pw.Container(width: 140, height: 1, color: textDark),
                  pw.SizedBox(height: 6),
                  pw.Text(farm.ownerName ?? s['owner']!,
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: textDark)),
                  pw.Text(s['owner']!, style: pw.TextStyle(fontSize: 8, color: textLight)),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // --- PRIVATE BUILDER HELPERS ---

  static pw.Widget _buildSummaryBox({
    required String label,
    required String value,
    required PdfColor bg,
    required PdfColor labelColor,
    required PdfColor valueColor,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: labelColor, letterSpacing: 0.5)),
          pw.SizedBox(height: 6),
          pw.Text(value, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: valueColor)),
        ],
      ),
    );
  }

  static pw.Widget _buildInfoBox({
    required String title,
    required String name,
    String? sub1,
    String? sub2,
    required PdfColor accentColor,
    required PdfColor bg,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(title, style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700, letterSpacing: 1.0)),
          pw.SizedBox(height: 10),
          pw.Text(name, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
          if (sub1 != null) pw.Text(sub1, style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
          if (sub2 != null) pw.Text(sub2, style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
          pw.SizedBox(height: 8),
          pw.Container(width: 24, height: 2, color: accentColor),
        ],
      ),
    );
  }

  static pw.Widget _buildPaymentSummaryBox({
    required String label,
    required String value,
    required String subValue,
    required PdfColor bg,
    PdfColor? labelColor,
    required PdfColor valueColor,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: labelColor ?? PdfColors.grey600, letterSpacing: 0.5)),
          pw.SizedBox(height: 6),
          pw.Text(value, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: valueColor)),
          pw.SizedBox(height: 2),
          pw.Text(subValue, style: pw.TextStyle(fontSize: 7, color: labelColor ?? PdfColors.grey500)),
        ],
      ),
    );
  }

  static String _getStatusLabel(InvoiceStatus status, bool isId) {
    if (isId) {
      switch (status) {
        case InvoiceStatus.paid: return 'Lunas';
        case InvoiceStatus.overdue: return 'Terlambat';
        case InvoiceStatus.unpaid: return 'Belum Bayar';
      }
    } else {
      switch (status) {
        case InvoiceStatus.paid: return 'Paid';
        case InvoiceStatus.overdue: return 'Overdue';
        case InvoiceStatus.unpaid: return 'Unpaid';
      }
    }
  }

  static PdfColor _getStatusPdfColor(InvoiceStatus status) {
    switch (status) {
      case InvoiceStatus.paid: return PdfColor.fromHex('#3B6D11');
      case InvoiceStatus.overdue: return PdfColor.fromHex('#C0392B');
      case InvoiceStatus.unpaid: return PdfColor.fromHex('#E67E22');
    }
  }

  static pw.Widget _buildStatusBadge(InvoiceStatus status, bool isId) {
    PdfColor bgColor;
    PdfColor textColor;
    String label;

    if (isId) {
      switch (status) {
        case InvoiceStatus.paid:
          bgColor = PdfColor.fromHex('#C5F135');
          textColor = PdfColors.black;
          label = 'LUNAS';
          break;
        case InvoiceStatus.overdue:
          bgColor = PdfColor.fromHex('#FFCDD2');
          textColor = PdfColor.fromHex('#B71C1C');
          label = 'TERLAMBAT';
          break;
        case InvoiceStatus.unpaid:
          bgColor = PdfColor.fromHex('#FFF9C4');
          textColor = PdfColor.fromHex('#F57F17');
          label = 'BELUM DIBAYAR';
      }
    } else {
      switch (status) {
        case InvoiceStatus.paid:
          bgColor = PdfColor.fromHex('#C5F135');
          textColor = PdfColors.black;
          label = 'PAID';
          break;
        case InvoiceStatus.overdue:
          bgColor = PdfColor.fromHex('#FFCDD2');
          textColor = PdfColor.fromHex('#B71C1C');
          label = 'OVERDUE';
          break;
        case InvoiceStatus.unpaid:
          bgColor = PdfColor.fromHex('#FFF9C4');
          textColor = PdfColor.fromHex('#F57F17');
          label = 'UNPAID';
      }
    }

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: pw.BoxDecoration(
        color: bgColor,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Text(label,
          style: pw.TextStyle(color: textColor, fontSize: 8, fontWeight: pw.FontWeight.bold)),
    );
  }

  static pw.Widget _buildInvoiceTableCell(String text, {bool isHeader = false, pw.Alignment align = pw.Alignment.center}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      alignment: align,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: isHeader ? 7 : 8,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader ? PdfColor.fromHex('#888888') : PdfColors.black,
        ),
      ),
    );
  }


  // Helpers
  static pw.Widget _sectionLabel(String text, PdfColor color) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12, bottom: 8),
      child: pw.Text(text.toUpperCase(),
          style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: color,
              letterSpacing: 1.5)),
    );
  }

  static pw.Widget _buildTableCell(String text,
      {bool isHeader = false,
      pw.Alignment? align,
      pw.TextStyle? style,
      int involvedCagesCount = 0,
      PdfColor? textMid,
      PdfColor? textDark}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Container(
        alignment: align ?? pw.Alignment.center,
        child: pw.Text(
          text,
          style: style ??
              pw.TextStyle(
                fontSize: involvedCagesCount > 3 ? 7 : 8,
                fontWeight:
                    isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: isHeader
                    ? (textMid ?? PdfColors.black)
                    : (textDark ?? PdfColors.black),
              ),
        ),
      ),
    );
  }

  static pw.Widget _buildSummaryTile(
      String label,
      String value,
      String unit,
      PdfColor bg,
      PdfColor labelColor,
      PdfColor valueColor,
      PdfColor textLight) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
          color: bg, borderRadius: pw.BorderRadius.circular(10)),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label.toUpperCase(),
              style: pw.TextStyle(
                  fontSize: 7,
                  fontWeight: pw.FontWeight.bold,
                  color: labelColor,
                  letterSpacing: 0.5)),
          pw.SizedBox(height: 8),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(value,
                  style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: valueColor)),
              if (unit.isNotEmpty) ...[
                pw.SizedBox(width: 4),
                pw.Text(unit,
                    style: pw.TextStyle(fontSize: 8, color: textLight)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFinancialCard(
      String label,
      String value,
      String subtitle,
      PdfColor bg,
      PdfColor labelColor,
      PdfColor valueColor,
      PdfColor subtitleColor) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
          color: bg, borderRadius: pw.BorderRadius.circular(10)),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label,
              style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                  color: labelColor)),
          pw.SizedBox(height: 8),
          pw.Text(value,
              style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: valueColor)),
          pw.SizedBox(height: 4),
          pw.Text(subtitle,
              style: pw.TextStyle(fontSize: 7, color: subtitleColor)),
        ],
      ),
    );
  }

  static pw.TableRow _buildFinancialRow(String label, double amount,
      double total, int totalEggs, NumberFormat fmt, PdfColor text) {
    return pw.TableRow(
      children: [
        PdfService._buildTableCell(label,
            align: pw.Alignment.centerLeft, textDark: text),
        PdfService._buildTableCell(fmt.format(amount), textDark: text),
        PdfService._buildTableCell(
            '${total > 0 ? (amount / total * 100).toStringAsFixed(1) : 0}%',
            textDark: text),
        PdfService._buildTableCell(
            totalEggs > 0
                ? fmt.format(amount / totalEggs).replaceAll('Rp ', '')
                : '0',
            textDark: text),
      ],
    );
  }

  static pw.Widget _buildEggPriceChart(
      List<EggLog> logs,
      PdfColor limeGreen,
      PdfColor darkGreen,
      PdfColor goodGreen,
      NumberFormat fmt,
      PdfColor textMid) {
    // 1. Identify all unique grades across logs
    final Set<String> allGrades = {};
    for (var log in logs) {
      if (log.gradePrices != null) {
        allGrades.addAll(log.gradePrices!.keys);
      }
    }

    if (allGrades.isEmpty) {
      // Fallback to legacy single-price trend if no grades exist
      return _buildLegacyPriceChart(logs, limeGreen, darkGreen, goodGreen, fmt, textMid);
    }

    // 2. Group prices by date and grade
    final Map<String, Map<String, double>> dailyGradePrices = {};
    final List<String> sortedDates = [];

    for (var log in logs) {
      final dateKey = DateFormat('yyyy-MM-dd').format(log.date);
      if (!sortedDates.contains(dateKey)) sortedDates.add(dateKey);
      
      dailyGradePrices.putIfAbsent(dateKey, () => {});
      log.gradePrices?.forEach((grade, price) {
        if (price > 0) {
          dailyGradePrices[dateKey]![grade] = price;
        }
      });
    }
    sortedDates.sort();

    // 3. Prepare Chart Data
    final List<pw.Dataset> datasets = [];
    final List<PdfColor> palette = [
      limeGreen,
      PdfColor.fromHex('#4ADE80'), // Light Green
      PdfColor.fromHex('#60A5FA'), // Blue
      PdfColor.fromHex('#F472B6'), // Pink
      PdfColor.fromHex('#FB923C'), // Orange
    ];

    double minPrice = double.infinity;
    double maxPrice = 0;

    final List<String> gradeList = allGrades.toList()..sort();
    final List<pw.Widget> legendItems = [];

    for (int g = 0; g < gradeList.length; g++) {
      final grade = gradeList[g];
      final List<pw.PointChartValue> points = [];
      final color = palette[g % palette.length];

      for (int i = 0; i < sortedDates.length; i++) {
        final price = dailyGradePrices[sortedDates[i]]![grade];
        if (price != null) {
          points.add(pw.PointChartValue(i.toDouble(), price));
          if (price < minPrice) minPrice = price;
          if (price > maxPrice) maxPrice = price;
        }
      }

      if (points.isNotEmpty) {
        datasets.add(pw.LineDataSet(
          data: points,
          lineColor: color,
          lineWidth: 1.5,
          drawPoints: true,
          pointColor: color,
          pointSize: 2,
        ));

        legendItems.add(pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Container(width: 8, height: 8, decoration: pw.BoxDecoration(color: color, shape: pw.BoxShape.circle)),
            pw.SizedBox(width: 4),
            pw.Text(grade.toUpperCase(), style: pw.TextStyle(fontSize: 6, fontWeight: pw.FontWeight.bold, color: textMid)),
          ],
        ));
      }
    }

    if (datasets.isEmpty) return pw.SizedBox();

    // Scaling
    if (maxPrice == minPrice) {
      minPrice -= 500;
      maxPrice += 500;
    } else {
      final padding = (maxPrice - minPrice) * 0.2;
      minPrice -= padding;
      maxPrice += padding;
    }
    if (minPrice < 0) minPrice = 0;

    final chart = pw.Chart(
      grid: pw.CartesianGrid(
        xAxis: pw.FixedAxis(
          [0, (sortedDates.length > 1 ? sortedDates.length - 1 : 1).toDouble()],
          divisions: true,
          format: (num v) {
            final idx = v.toInt();
            if (idx >= 0 && idx < sortedDates.length) {
              return DateFormat('dd/MM').format(DateTime.parse(sortedDates[idx]));
            }
            return '';
          },
          textStyle: pw.TextStyle(fontSize: 5, color: textMid),
        ),
        yAxis: pw.FixedAxis(
          [minPrice, maxPrice],
          divisions: true,
          format: (num v) => 'Rp${v.toInt()}',
          textStyle: pw.TextStyle(fontSize: 5, color: textMid),
        ),
      ),
      datasets: datasets,
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: 120, child: chart),
        pw.SizedBox(height: 10),
        pw.Wrap(
          spacing: 12,
          runSpacing: 6,
          children: legendItems,
        ),
      ],
    );
  }

  static pw.Widget _buildLegacyPriceChart(
      List<EggLog> logs,
      PdfColor limeGreen,
      PdfColor darkGreen,
      PdfColor goodGreen,
      NumberFormat fmt,
      PdfColor textMid) {
    final Map<String, double> dailyPrices = {};
    for (var log in logs) {
      if (log.eggPrice != null && log.eggPrice! > 0) {
        final dateKey = DateFormat('yyyy-MM-dd').format(log.date);
        dailyPrices[dateKey] = (dailyPrices.containsKey(dateKey))
            ? (dailyPrices[dateKey]! + log.eggPrice!) / 2
            : log.eggPrice!;
      }
    }

    final sortedKeys = dailyPrices.keys.toList()..sort();
    if (sortedKeys.isEmpty) return pw.SizedBox();

    final List<pw.PointChartValue> points = [];
    double minPrice = double.infinity;
    double maxPrice = 0;

    for (int i = 0; i < sortedKeys.length; i++) {
      final p = dailyPrices[sortedKeys[i]]!;
      points.add(pw.PointChartValue(i.toDouble(), p));
      if (p < minPrice) minPrice = p;
      if (p > maxPrice) maxPrice = p;
    }

    minPrice -= 500;
    maxPrice += 500;

    return pw.SizedBox(
      height: 100,
      child: pw.Chart(
        grid: pw.CartesianGrid(
          xAxis: pw.FixedAxis(
            [0, (sortedKeys.length > 1 ? sortedKeys.length - 1 : 1).toDouble()],
            divisions: true,
            format: (num v) => '',
          ),
          yAxis: pw.FixedAxis([minPrice, maxPrice], divisions: true),
        ),
        datasets: [
          pw.LineDataSet(data: points, lineColor: limeGreen, lineWidth: 2),
        ],
      ),
    );
  }
}

