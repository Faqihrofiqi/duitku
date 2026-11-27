import '../database/database_helper.dart';
import '../../data/models/category_model.dart';
import '../../data/models/transaction_model.dart';
import 'excel_parser_service.dart';

class ExcelImportResult {
  final bool success;
  final String message;
  final int totalImported;
  final double totalIncome;
  final double totalExpense;

  ExcelImportResult({
    required this.success,
    required this.message,
    this.totalImported = 0,
    this.totalIncome = 0.0,
    this.totalExpense = 0.0,
  });
}

class ExcelImportService {
  static final ExcelImportService instance = ExcelImportService._init();
  ExcelImportService._init();

  Future<ExcelImportResult> importSummary({
    required ExcelParseSummary summary,
    required int walletId,
    required bool overwriteExisting,
  }) async {
    try {
      final db = await DatabaseHelper.instance.database;

      // 1. Fetch current categories & wallets
      final existingCategories = await DatabaseHelper.instance.getCategories();

      int importedCount = 0;
      double sumIncome = 0.0;
      double sumExpense = 0.0;

      await db.transaction((txn) async {
        if (overwriteExisting) {
          // Clear previous transactions and reset wallet balance
          await txn.delete('transactions');
          await txn.rawUpdate('UPDATE wallets SET current_balance = initial_balance WHERE id = ?', [walletId]);
        }

        for (var tx in summary.transactions) {
          // Find or match category
          int? categoryId = _matchCategoryId(tx.note, tx.type, existingCategories);

          final record = TransactionRecord(
            walletId: walletId,
            categoryId: categoryId,
            type: tx.type,
            amount: tx.amount,
            date: tx.date,
            note: tx.note.isNotEmpty ? tx.note : null,
          );

          await txn.insert('transactions', record.toMap());

          // Update wallet balance
          if (tx.type == 'income') {
            await txn.rawUpdate(
              'UPDATE wallets SET current_balance = current_balance + ? WHERE id = ?',
              [tx.amount, walletId],
            );
            sumIncome += tx.amount;
          } else if (tx.type == 'expense') {
            await txn.rawUpdate(
              'UPDATE wallets SET current_balance = current_balance - ? WHERE id = ?',
              [tx.amount, walletId],
            );
            sumExpense += tx.amount;
          }

          importedCount++;
        }
      });

      return ExcelImportResult(
        success: true,
        message: 'Berhasil mengimpor $importedCount transaksi!',
        totalImported: importedCount,
        totalIncome: sumIncome,
        totalExpense: sumExpense,
      );
    } catch (e) {
      return ExcelImportResult(
        success: false,
        message: 'Gagal mengimpor data: $e',
      );
    }
  }

  int? _matchCategoryId(String note, String type, List<Category> categories) {
    final lower = note.toLowerCase().trim();
    final typeCats = categories.where((c) => c.type == type).toList();

    if (typeCats.isEmpty) return null;

    if (type == 'income') {
      if (lower.contains('bisaroh') || lower.contains('gaji') || lower.contains('bulanan') || lower.contains('upah')) {
        final match = typeCats.firstWhere((c) => c.name.contains('Gaji'), orElse: () => typeCats.first);
        return match.id;
      }
      if (lower.contains('jualan') || lower.contains('dagang') || lower.contains('usaha') || lower.contains('pendapatan')) {
        final match = typeCats.firstWhere((c) => c.name.contains('Usaha'), orElse: () => typeCats.first);
        return match.id;
      }
      if (lower.contains('bonus') || lower.contains('hadiah') || lower.contains('khataman')) {
        final match = typeCats.firstWhere((c) => c.name.contains('Bonus'), orElse: () => typeCats.first);
        return match.id;
      }
      final fallback = typeCats.firstWhere((c) => c.name.contains('Lainnya'), orElse: () => typeCats.first);
      return fallback.id;
    } else {
      // Expense matching
      if (lower.contains('bensin') || lower.contains('parkir') || lower.contains('motor') || lower.contains('mobil') || lower.contains('servis')) {
        final match = typeCats.firstWhere((c) => c.name.contains('Bensin') || c.name.contains('Transportasi'), orElse: () => typeCats.first);
        return match.id;
      }
      if (lower.contains('makan') || lower.contains('nasgor') || lower.contains('lauk') || lower.contains('telur') || lower.contains('buah') || lower.contains('pisang') || lower.contains('roti')) {
        final match = typeCats.firstWhere((c) => c.name.contains('Makan'), orElse: () => typeCats.first);
        return match.id;
      }
      if (lower.contains('kopi') || lower.contains('ngopi') || lower.contains('es') || lower.contains('jus') || lower.contains('jajan') || lower.contains('minuman') || lower.contains('batagor')) {
        final match = typeCats.firstWhere((c) => c.name.contains('Jajan'), orElse: () => typeCats.first);
        return match.id;
      }
      if (lower.contains('wifi') || lower.contains('pulsa') || lower.contains('paket') || lower.contains('paketan') || lower.contains('listrik') || lower.contains('cicilan') || lower.contains('shopyy') || lower.contains('cod') || lower.contains('mandiri') || lower.contains('tiktok') || lower.contains('kta') || lower.contains('utang') || lower.contains('dukan')) {
        final match = typeCats.firstWhere((c) => c.name.contains('Tagihan'), orElse: () => typeCats.first);
        return match.id;
      }
      if (lower.contains('istri') || lower.contains('belanja') || lower.contains('galon') || lower.contains('cincin') || lower.contains('tas') || lower.contains('golok')) {
        final match = typeCats.firstWhere((c) => c.name.contains('Belanja'), orElse: () => typeCats.first);
        return match.id;
      }
      if (lower.contains('obat') || lower.contains('pijet') || lower.contains('kesehatan')) {
        final match = typeCats.firstWhere((c) => c.name.contains('Kesehatan'), orElse: () => typeCats.first);
        return match.id;
      }
      if (lower.contains('shodaqoh') || lower.contains('infak') || lower.contains('donasi') || lower.contains('takziyah') || lower.contains('sponsor')) {
        final match = typeCats.firstWhere((c) => c.name.contains('Sedekah'), orElse: () => typeCats.first);
        return match.id;
      }

      final fallback = typeCats.firstWhere((c) => c.name.contains('Lain'), orElse: () => typeCats.first);
      return fallback.id;
    }
  }
}
