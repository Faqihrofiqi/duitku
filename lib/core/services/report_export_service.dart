import 'dart:io';
import 'package:excel/excel.dart' as xl;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../database/database_helper.dart';
import '../utils/currency_formatter.dart';
import '../../data/models/transaction_model.dart';

class ExportFilter {
  final DateTime? startDate;
  final DateTime? endDate;
  final int? walletId;
  final String? type; // 'income', 'expense', or null for all

  ExportFilter({
    this.startDate,
    this.endDate,
    this.walletId,
    this.type,
  });
}

class ReportExportResult {
  final bool success;
  final String message;
  final File? file;

  ReportExportResult({required this.success, required this.message, this.file});
}

class ReportExportService {
  static final ReportExportService instance = ReportExportService._init();
  ReportExportService._init();

  /// Fetch filtered transactions from database
  Future<List<TransactionRecord>> getFilteredTransactions(ExportFilter filter) async {
    final allTxs = await DatabaseHelper.instance.getTransactions();

    return allTxs.where((tx) {
      if (filter.startDate != null) {
        final start = DateTime(filter.startDate!.year, filter.startDate!.month, filter.startDate!.day);
        if (tx.date.isBefore(start)) return false;
      }
      if (filter.endDate != null) {
        final end = DateTime(filter.endDate!.year, filter.endDate!.month, filter.endDate!.day, 23, 59, 59);
        if (tx.date.isAfter(end)) return false;
      }
      if (filter.walletId != null && tx.walletId != filter.walletId && tx.destinationWalletId != filter.walletId) {
        return false;
      }
      if (filter.type != null && tx.type != filter.type) {
        return false;
      }
      return true;
    }).toList();
  }

  // ================= 1. EXPORT TO EXCEL (.xlsx) =================
  Future<ReportExportResult> exportToExcel(ExportFilter filter) async {
    try {
      final txs = await getFilteredTransactions(filter);
      final excel = xl.Excel.createExcel();
      
      // Default sheet name is Sheet1
      final String sheetName = 'Laporan Transaksi';
      excel.rename('Sheet1', sheetName);
      final sheet = excel[sheetName];

      // Title & Info Rows
      sheet.appendRow([xl.TextCellValue('LAPORAN TRANSAKSI KEUMANGA - DUITKU')]);
      sheet.appendRow([xl.TextCellValue('Tanggal Cetak: ${DateFormat('dd MMMM yyyy HH:mm', 'id_ID').format(DateTime.now())}')]);
      
      if (filter.startDate != null && filter.endDate != null) {
        sheet.appendRow([xl.TextCellValue('Periode: ${CurrencyFormatter.formatDate(filter.startDate!)} s/d ${CurrencyFormatter.formatDate(filter.endDate!)}')]);
      } else {
        sheet.appendRow([xl.TextCellValue('Periode: Semua Waktu')]);
      }
      sheet.appendRow([xl.TextCellValue('')]); // empty row

      // Summary Table Header
      double totalIncome = 0;
      double totalExpense = 0;
      for (var tx in txs) {
        if (tx.type == 'income') totalIncome += tx.amount;
        if (tx.type == 'expense') totalExpense += tx.amount;
      }

      sheet.appendRow([
        xl.TextCellValue('Total Transaksi'),
        xl.IntCellValue(txs.length),
        xl.TextCellValue('Total Pemasukan'),
        xl.DoubleCellValue(totalIncome),
        xl.TextCellValue('Total Pengeluaran'),
        xl.DoubleCellValue(totalExpense),
        xl.TextCellValue('Saldo Bersih'),
        xl.DoubleCellValue(totalIncome - totalExpense),
      ]);
      sheet.appendRow([xl.TextCellValue('')]); // empty row

      // Table Headers
      sheet.appendRow([
        xl.TextCellValue('No'),
        xl.TextCellValue('Tanggal'),
        xl.TextCellValue('Tipe'),
        xl.TextCellValue('Kategori'),
        xl.TextCellValue('Dompet'),
        xl.TextCellValue('Jumlah (Rp)'),
        xl.TextCellValue('Catatan'),
      ]);

      // Table Data
      for (int i = 0; i < txs.length; i++) {
        final tx = txs[i];
        final typeLabel = tx.type == 'income'
            ? 'Pemasukan'
            : tx.type == 'expense'
                ? 'Pengeluaran'
                : 'Transfer';

        final category = tx.categoryName ?? (tx.type == 'transfer' ? 'Transfer' : '-');
        final wallet = tx.walletName ?? '-';
        final note = tx.note ?? '';

        sheet.appendRow([
          xl.IntCellValue(i + 1),
          xl.TextCellValue(DateFormat('yyyy-MM-dd HH:mm').format(tx.date)),
          xl.TextCellValue(typeLabel),
          xl.TextCellValue(category),
          xl.TextCellValue(wallet),
          xl.DoubleCellValue(tx.amount),
          xl.TextCellValue(note),
        ]);
      }

      // Save file to temporary/documents dir
      final dateStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'laporan_duitku_$dateStr.xlsx';

      final dir = await _getExportDirectory();
      final filePath = path.join(dir.path, fileName);
      final file = File(filePath);

      final fileBytes = excel.save();
      if (fileBytes != null) {
        await file.writeAsBytes(fileBytes);
        return ReportExportResult(
          success: true,
          message: 'Berhasil membuat Laporan Excel: $fileName',
          file: file,
        );
      } else {
        return ReportExportResult(success: false, message: 'Gagal mengkodekan data Excel');
      }
    } catch (e) {
      return ReportExportResult(success: false, message: 'Gagal membuat file Excel: $e');
    }
  }

  // ================= 2. EXPORT TO PDF (.pdf) =================
  Future<ReportExportResult> exportToPdf(ExportFilter filter) async {
    try {
      final txs = await getFilteredTransactions(filter);
      final pdf = pw.Document();

      double totalIncome = 0;
      double totalExpense = 0;
      for (var tx in txs) {
        if (tx.type == 'income') totalIncome += tx.amount;
        if (tx.type == 'expense') totalExpense += tx.amount;
      }
      final netBalance = totalIncome - totalExpense;

      String periodStr = 'Semua Waktu';
      if (filter.startDate != null && filter.endDate != null) {
        periodStr = '${CurrencyFormatter.formatDate(filter.startDate!)} s/d ${CurrencyFormatter.formatDate(filter.endDate!)}';
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          header: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('DUITKU - LAPORAN KEUANGAN', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                    pw.Text('Tanggal: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  ],
                ),
                pw.SizedBox(height: 4),
                pw.Text('Periode: $periodStr', style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey800)),
                pw.Divider(thickness: 1, color: PdfColors.blue300),
                pw.SizedBox(height: 10),
              ],
            );
          },
          footer: (pw.Context context) {
            return pw.Container(
              alignment: pw.Alignment.centerRight,
              margin: const pw.EdgeInsets.only(top: 10),
              child: pw.Text(
                'Halaman ${context.pageNumber} dari ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
              ),
            );
          },
          build: (pw.Context context) {
            return [
              // Summary Cards
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                  children: [
                    pw.Column(
                      children: [
                        pw.Text('Total Pemasukan', style: pw.TextStyle(fontSize: 10, color: PdfColors.green800, fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 4),
                        pw.Text(CurrencyFormatter.format(totalIncome), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                      ],
                    ),
                    pw.Column(
                      children: [
                        pw.Text('Total Pengeluaran', style: pw.TextStyle(fontSize: 10, color: PdfColors.red800, fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 4),
                        pw.Text(CurrencyFormatter.format(totalExpense), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.red800)),
                      ],
                    ),
                    pw.Column(
                      children: [
                        pw.Text('Saldo Bersih', style: pw.TextStyle(fontSize: 10, color: PdfColors.blue800, fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          CurrencyFormatter.format(netBalance),
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: netBalance >= 0 ? PdfColors.green800 : PdfColors.red800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),

              // Transactions Table
              pw.TableHelper.fromTextArray(
                headers: ['No', 'Tanggal', 'Kategori', 'Dompet', 'Jenis', 'Jumlah', 'Catatan'],
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 9),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
                cellStyle: const pw.TextStyle(fontSize: 8),
                rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
                cellAlignment: pw.Alignment.centerLeft,
                cellAlignments: {
                  0: pw.Alignment.center,
                  1: pw.Alignment.centerLeft,
                  2: pw.Alignment.centerLeft,
                  3: pw.Alignment.centerLeft,
                  4: pw.Alignment.center,
                  5: pw.Alignment.centerRight,
                  6: pw.Alignment.centerLeft,
                },
                data: List<List<dynamic>>.generate(txs.length, (index) {
                  final tx = txs[index];
                  final typeLabel = tx.type == 'income'
                      ? 'Pemasukan'
                      : tx.type == 'expense'
                          ? 'Pengeluaran'
                          : 'Transfer';

                  final category = tx.categoryName ?? (tx.type == 'transfer' ? 'Transfer' : '-');
                  final wallet = tx.walletName ?? '-';

                  return [
                    (index + 1).toString(),
                    DateFormat('dd/MM/yy HH:mm').format(tx.date),
                    category,
                    wallet,
                    typeLabel,
                    CurrencyFormatter.format(tx.amount),
                    tx.note ?? '',
                  ];
                }),
              ),
            ];
          },
        ),
      );

      final dateStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'laporan_duitku_$dateStr.pdf';

      final dir = await _getExportDirectory();
      final filePath = path.join(dir.path, fileName);
      final file = File(filePath);
      await file.writeAsBytes(await pdf.save());

      return ReportExportResult(
        success: true,
        message: 'Berhasil membuat Laporan PDF: $fileName',
        file: file,
      );
    } catch (e) {
      return ReportExportResult(success: false, message: 'Gagal membuat file PDF: $e');
    }
  }

  Future<Directory> _getExportDirectory() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      return dir;
    } catch (_) {
      return Directory.systemTemp;
    }
  }

  /// Share file via share_plus
  Future<void> shareFile(File file, String title) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: title,
        text: 'File Laporan Keuangan Duitku (${path.basename(file.path)})',
      ),
    );
  }
}
