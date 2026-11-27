import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:duitku/core/services/excel_parser_service.dart';

void main() {
  test('Parses Buku Kas 02-Okt-2026.xls correctly', () {
    final file = File('Buku Kas 02-Okt-2026.xls');
    expect(file.existsSync(), isTrue);

    final bytes = file.readAsBytesSync();
    final summary = ExcelParserService.instance.parseBytes(bytes, 'Buku Kas 02-Okt-2026.xls');

    expect(summary.transactions.isNotEmpty, isTrue);
    expect(summary.transactions.length, equals(186));
    expect(summary.totalIncome, equals(44216000.0));
    expect(summary.totalExpense, equals(39677250.0));
    expect(summary.totalIncome - summary.totalExpense, equals(4538750.0));
  });
}
