import 'dart:typed_data';
import 'package:excel/excel.dart' as xl;

class ParsedExcelTransaction {
  final DateTime date;
  final String note;
  final double amount;
  final String type; // 'income' or 'expense'

  ParsedExcelTransaction({
    required this.date,
    required this.note,
    required this.amount,
    required this.type,
  });
}

class ExcelParseSummary {
  final String fileName;
  final List<ParsedExcelTransaction> transactions;
  final double totalIncome;
  final double totalExpense;
  final DateTime? startDate;
  final DateTime? endDate;
  final int totalRawRows;

  ExcelParseSummary({
    required this.fileName,
    required this.transactions,
    required this.totalIncome,
    required this.totalExpense,
    this.startDate,
    this.endDate,
    required this.totalRawRows,
  });
}

class ExcelParserService {
  static final ExcelParserService instance = ExcelParserService._init();
  ExcelParserService._init();

  ExcelParseSummary parseBytes(Uint8List bytes, String fileName) {
    List<List<dynamic>> rows = [];

    // Check header bytes to detect .xls (OLE2 BIFF8) vs .xlsx (ZIP)
    if (bytes.length > 4 && bytes[0] == 0xD0 && bytes[1] == 0xCF && bytes[2] == 0x11 && bytes[3] == 0xE0) {
      // Legacy Excel (.xls)
      rows = _parseBiffXls(bytes);
    } else {
      // Modern Excel (.xlsx) using package:excel
      try {
        final excel = xl.Excel.decodeBytes(bytes);
        if (excel.tables.isNotEmpty) {
          final firstTable = excel.tables[excel.tables.keys.first];
          if (firstTable != null) {
            for (var row in firstTable.rows) {
              rows.add(row.map((cell) => cell?.value?.toString() ?? '').toList());
            }
          }
        }
      } catch (_) {
        // Fallback to BIFF if decode failed
        rows = _parseBiffXls(bytes);
      }
    }

    return _processRows(rows, fileName);
  }

  ExcelParseSummary _processRows(List<List<dynamic>> rows, String fileName) {
    final parsedTxs = <ParsedExcelTransaction>[];
    int headerRowIndex = -1;

    int colDate = 0;
    int colNote = 1;
    int colIncome = 2;
    int colExpense = 3;

    for (int i = 0; i < rows.length; i++) {
      final row = rows[i].map((e) => e.toString().trim()).toList();

      // Find header row dynamically
      if (headerRowIndex == -1) {
        final joined = row.join(' ').toLowerCase();
        if (joined.contains('tanggal') ||
            joined.contains('catatan') ||
            joined.contains('menerima') ||
            joined.contains('membayar') ||
            joined.contains('pemasukan') ||
            joined.contains('pengeluaran')) {
          headerRowIndex = i;
          for (int c = 0; c < row.length; c++) {
            final h = row[c].toLowerCase();
            if (h.contains('tanggal') || h.contains('tgl') || h.contains('date')) {
              colDate = c;
            } else if (h.contains('catatan') || h.contains('keterangan') || h.contains('deskripsi') || h.contains('note')) {
              colNote = c;
            } else if (h.contains('menerima') || h.contains('pemasukan') || h.contains('masuk') || h.contains('income')) {
              colIncome = c;
            } else if (h.contains('membayar') || h.contains('pengeluaran') || h.contains('keluar') || h.contains('expense')) {
              colExpense = c;
            }
          }
          continue;
        }
      }

      if (headerRowIndex != -1 && i > headerRowIndex) {
        if (row.isEmpty) continue;

        final rawDate = colDate < row.length ? row[colDate] : '';
        final rawNote = colNote < row.length ? row[colNote] : '';
        final rawIncome = colIncome < row.length ? row[colIncome] : '';
        final rawExpense = colExpense < row.length ? row[colExpense] : '';

        final lowerNote = rawNote.toLowerCase();
        if (rawDate.isEmpty) {
          if (lowerNote.contains('saldo') || lowerNote.contains('total')) continue;
        }

        if (lowerNote.contains('total menerima') ||
            lowerNote.contains('total membayar') ||
            lowerNote.contains('total pengeluaran') ||
            lowerNote.contains('total pemasukan')) {
          continue;
        }

        final date = _parseDate(rawDate);
        if (date == null) continue;

        final incomeAmt = _parseAmount(rawIncome);
        final expenseAmt = _parseAmount(rawExpense);

        if (incomeAmt > 0) {
          parsedTxs.add(ParsedExcelTransaction(
            date: date,
            note: rawNote,
            amount: incomeAmt,
            type: 'income',
          ));
        } else if (expenseAmt > 0) {
          parsedTxs.add(ParsedExcelTransaction(
            date: date,
            note: rawNote,
            amount: expenseAmt,
            type: 'expense',
          ));
        }
      }
    }

    double totalInc = 0;
    double totalExp = 0;
    DateTime? minDate;
    DateTime? maxDate;

    for (var tx in parsedTxs) {
      if (tx.type == 'income') totalInc += tx.amount;
      if (tx.type == 'expense') totalExp += tx.amount;

      if (minDate == null || tx.date.isBefore(minDate)) minDate = tx.date;
      if (maxDate == null || tx.date.isAfter(maxDate)) maxDate = tx.date;
    }

    return ExcelParseSummary(
      fileName: fileName,
      transactions: parsedTxs,
      totalIncome: totalInc,
      totalExpense: totalExp,
      startDate: minDate,
      endDate: maxDate,
      totalRawRows: rows.length,
    );
  }

  double _parseAmount(String str) {
    if (str.isEmpty) return 0.0;
    String cleaned = str.replaceAll('Rp', '').replaceAll('rp', '').replaceAll(' ', '').trim();
    if (cleaned.contains('.') && cleaned.contains(',')) {
      cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
    } else if (cleaned.contains('.')) {
      cleaned = cleaned.replaceAll('.', '');
    } else if (cleaned.contains(',')) {
      cleaned = cleaned.replaceAll(',', '.');
    }
    return double.tryParse(cleaned) ?? 0.0;
  }

  DateTime? _parseDate(String str) {
    if (str.trim().isEmpty) return null;
    final s = str.trim();

    // Support 28-Jul-2026, 01-Agu-2026, 12/09/2026, 2026-08-01
    final parts = s.split(RegExp(r'[-/ ]'));
    if (parts.length == 3) {
      int? day = int.tryParse(parts[0]);
      int? year = int.tryParse(parts[2]);
      int? month = _parseMonth(parts[1]);

      if (day != null && month != null && year != null) {
        if (year < 100) year += 2000;
        return DateTime(year, month, day);
      }
    }

    return DateTime.tryParse(str);
  }

  int? _parseMonth(String str) {
    final m = str.toLowerCase();
    int? num = int.tryParse(m);
    if (num != null && num >= 1 && num <= 12) return num;

    if (m.startsWith('jan')) return 1;
    if (m.startsWith('feb')) return 2;
    if (m.startsWith('mar')) return 3;
    if (m.startsWith('apr')) return 4;
    if (m.startsWith('mei') || m.startsWith('may')) return 5;
    if (m.startsWith('jun')) return 6;
    if (m.startsWith('jul')) return 7;
    if (m.startsWith('agu') || m.startsWith('aug') || m.startsWith('agt')) return 8;
    if (m.startsWith('sep')) return 9;
    if (m.startsWith('okt') || m.startsWith('oct')) return 10;
    if (m.startsWith('nov')) return 11;
    if (m.startsWith('des') || m.startsWith('dec')) return 12;
    return null;
  }

  // ================= BIFF8 (.xls) DECODER =================
  List<List<dynamic>> _parseBiffXls(Uint8List bytes) {
    try {
      final ole2 = _Ole2Reader();
      ole2.openBytes(bytes);
      final wbEntry = ole2.findEntry('Workbook') ?? ole2.findEntry('Book');
      if (wbEntry == null) return [];
      final wbData = ole2.readEntry(wbEntry);

      final sst = _parseSst(wbData);

      int pos = 0;
      final view = ByteData.sublistView(wbData);
      final rowsMap = <int, Map<int, dynamic>>{};

      while (pos + 4 <= wbData.length) {
        final type = view.getUint16(pos, Endian.little);
        final len = view.getUint16(pos + 2, Endian.little);
        pos += 4;

        if (pos + len > wbData.length) break;
        final rData = wbData.sublist(pos, pos + len);
        final rView = ByteData.sublistView(rData);

        switch (type) {
          case 0x00FD: // LABELSST
            if (rData.length >= 10) {
              final row = rView.getUint16(0, Endian.little);
              final col = rView.getUint16(2, Endian.little);
              final sstIdx = rView.getUint32(6, Endian.little);
              if (sstIdx < sst.length) {
                rowsMap.putIfAbsent(row, () => {})[col] = sst[sstIdx];
              }
            }
            break;
          case 0x0203: // NUMBER
            if (rData.length >= 14) {
              final row = rView.getUint16(0, Endian.little);
              final col = rView.getUint16(2, Endian.little);
              final numVal = rView.getFloat64(6, Endian.little);
              rowsMap.putIfAbsent(row, () => {})[col] = numVal;
            }
            break;
          case 0x027E: // RK
            if (rData.length >= 10) {
              final row = rView.getUint16(0, Endian.little);
              final col = rView.getUint16(2, Endian.little);
              final rkVal = _parseRkValue(rView.getUint32(6, Endian.little));
              rowsMap.putIfAbsent(row, () => {})[col] = rkVal;
            }
            break;
          case 0x00BD: // MULRK
            if (rData.length >= 6) {
              final row = rView.getUint16(0, Endian.little);
              final firstCol = rView.getUint16(2, Endian.little);
              final numRks = (len - 6) ~/ 6;
              for (int i = 0; i < numRks; i++) {
                final col = firstCol + i;
                final rkVal = _parseRkValue(rView.getUint32(4 + i * 6 + 2, Endian.little));
                rowsMap.putIfAbsent(row, () => {})[col] = rkVal;
              }
            }
            break;
          case 0x0004: // LABEL
            if (rData.length >= 8) {
              final row = rView.getUint16(0, Endian.little);
              final col = rView.getUint16(2, Endian.little);
              final strLen = rView.getUint16(6, Endian.little);
              if (rData.length >= 8 + strLen) {
                final strVal = String.fromCharCodes(rData.sublist(8, 8 + strLen));
                rowsMap.putIfAbsent(row, () => {})[col] = strVal;
              }
            }
            break;
        }
        pos += len;
      }

      if (rowsMap.isEmpty) return [];

      final maxRowIndex = rowsMap.keys.reduce((a, b) => a > b ? a : b);
      final result = <List<dynamic>>[];

      for (int r = 0; r <= maxRowIndex; r++) {
        final rowCells = rowsMap[r];
        if (rowCells == null) {
          result.add([]);
          continue;
        }
        final maxColIndex = rowCells.keys.reduce((a, b) => a > b ? a : b);
        final rowList = List<dynamic>.filled(maxColIndex + 1, '');
        rowCells.forEach((c, val) {
          rowList[c] = val;
        });
        result.add(rowList);
      }

      return result;
    } catch (_) {
      return [];
    }
  }

  double _parseRkValue(int rk) {
    bool isInt = (rk & 0x02) != 0;
    bool is100 = (rk & 0x01) != 0;
    int val = rk >> 2;

    double numVal;
    if (isInt) {
      numVal = val.toDouble();
    } else {
      final rawBits = BigInt.from(val) << 32;
      numVal = Float64List.view(Int64List.fromList([rawBits.toInt()]).buffer)[0];
    }

    if (is100) {
      numVal /= 100.0;
    }
    return numVal;
  }

  List<String> _parseSst(Uint8List stream) {
    int pos = 0;
    final view = ByteData.sublistView(stream);
    final sstChunks = <Uint8List>[];

    while (pos + 4 <= stream.length) {
      final type = view.getUint16(pos, Endian.little);
      final len = view.getUint16(pos + 2, Endian.little);
      pos += 4;

      if (type == 0x00FC) {
        sstChunks.add(stream.sublist(pos, pos + len));
        pos += len;
        while (pos + 4 <= stream.length) {
          final nextType = view.getUint16(pos, Endian.little);
          final nextLen = view.getUint16(pos + 2, Endian.little);
          if (nextType == 0x003C) {
            pos += 4;
            sstChunks.add(stream.sublist(pos, pos + nextLen));
            pos += nextLen;
          } else {
            break;
          }
        }
        break;
      } else {
        pos += len;
      }
    }

    if (sstChunks.isEmpty) return [];

    final strings = <String>[];
    int chunkIdx = 0;
    Uint8List chunk = sstChunks[0];
    int cPos = 0;
    final cData = ByteData.sublistView(chunk);

    if (chunk.length < 8) return [];
    final uniqueStrings = cData.getUint32(4, Endian.little);
    cPos = 8;

    for (int s = 0; s < uniqueStrings; s++) {
      if (cPos >= chunk.length) {
        chunkIdx++;
        if (chunkIdx >= sstChunks.length) break;
        chunk = sstChunks[chunkIdx];
        cPos = 0;
      }

      if (cPos + 2 > chunk.length) {
        chunkIdx++;
        if (chunkIdx >= sstChunks.length) break;
        chunk = sstChunks[chunkIdx];
        cPos = 0;
      }
      final charCount = chunk[cPos] | (chunk[cPos + 1] << 8);
      cPos += 2;

      if (cPos >= chunk.length) {
        chunkIdx++;
        if (chunkIdx >= sstChunks.length) break;
        chunk = sstChunks[chunkIdx];
        cPos = 0;
      }
      int optionFlags = chunk[cPos];
      cPos++;

      bool isUnicode = (optionFlags & 0x01) != 0;
      bool hasExtString = (optionFlags & 0x04) != 0;
      bool hasRichText = (optionFlags & 0x08) != 0;

      int richTextRuns = 0;
      if (hasRichText) {
        richTextRuns = chunk[cPos] | (chunk[cPos + 1] << 8);
        cPos += 2;
      }

      int extStringSize = 0;
      if (hasExtString) {
        extStringSize = ByteData.sublistView(chunk).getUint32(cPos, Endian.little);
        cPos += 4;
      }

      final charCodes = <int>[];
      for (int c = 0; c < charCount; c++) {
        if (cPos >= chunk.length) {
          chunkIdx++;
          if (chunkIdx >= sstChunks.length) break;
          chunk = sstChunks[chunkIdx];
          cPos = 0;
          if (cPos < chunk.length) {
            isUnicode = (chunk[cPos] & 0x01) != 0;
            cPos++;
          }
        }

        if (isUnicode) {
          if (cPos + 2 > chunk.length) {
            chunkIdx++;
            if (chunkIdx >= sstChunks.length) break;
            chunk = sstChunks[chunkIdx];
            cPos = 0;
            if (cPos < chunk.length) {
              isUnicode = (chunk[cPos] & 0x01) != 0;
              cPos++;
            }
          }
          charCodes.add(chunk[cPos] | (chunk[cPos + 1] << 8));
          cPos += 2;
        } else {
          charCodes.add(chunk[cPos]);
          cPos++;
        }
      }

      cPos += richTextRuns * 4;
      cPos += extStringSize;

      strings.add(String.fromCharCodes(charCodes));
    }

    return strings;
  }
}

class _Ole2Reader {
  late Uint8List _data;
  int _sectorSize = 512;
  int _miniSectorSize = 64;
  late Uint8List _fat;
  late Uint8List _miniFat;
  late Uint8List _miniStream;
  List<_DirectoryEntry> _dirEntries = [];

  void openBytes(Uint8List bytes) {
    _data = bytes;
    final bdata = ByteData.sublistView(_data);

    if (bdata.getUint32(0) != 0xD0CF11E0 || bdata.getUint32(4) != 0xA1B11AE1) {
      throw FormatException('Invalid OLE2 header');
    }

    final sectorShift = bdata.getUint16(30, Endian.little);
    _sectorSize = 1 << sectorShift;
    final miniSectorShift = bdata.getUint16(32, Endian.little);
    _miniSectorSize = 1 << miniSectorShift;

    final numFatSectors = bdata.getUint32(44, Endian.little);
    final firstDirSector = bdata.getUint32(48, Endian.little);
    final firstMiniFatSector = bdata.getUint32(60, Endian.little);
    final numMiniFatSectors = bdata.getUint32(64, Endian.little);

    final fatSectors = <int>[];
    for (int i = 0; i < 109 && i < numFatSectors; i++) {
      fatSectors.add(bdata.getUint32(76 + i * 4, Endian.little));
    }

    final fatBytes = BytesBuilder();
    for (final sec in fatSectors) {
      fatBytes.add(_getSector(sec));
    }
    _fat = fatBytes.takeBytes();

    final dirBytes = _readChain(firstDirSector, _fat, _sectorSize);
    _dirEntries = _parseDirectoryEntries(dirBytes);

    if (numMiniFatSectors > 0 && firstMiniFatSector != 0xFFFFFFFE) {
      _miniFat = _readChain(firstMiniFatSector, _fat, _sectorSize);
    } else {
      _miniFat = Uint8List(0);
    }

    if (_dirEntries.isNotEmpty && _dirEntries[0].startSector != 0xFFFFFFFE) {
      _miniStream = _readChain(_dirEntries[0].startSector, _fat, _sectorSize);
    } else {
      _miniStream = Uint8List(0);
    }
  }

  _DirectoryEntry? findEntry(String name) {
    for (final entry in _dirEntries) {
      if (entry.name.toLowerCase() == name.toLowerCase()) {
        return entry;
      }
    }
    return null;
  }

  Uint8List readEntry(_DirectoryEntry entry) {
    if (entry.streamSize < 4096) {
      return _readMiniChain(entry.startSector, entry.streamSize);
    } else {
      final data = _readChain(entry.startSector, _fat, _sectorSize);
      return data.sublist(0, entry.streamSize);
    }
  }

  Uint8List _getSector(int sectorIndex) {
    final offset = (sectorIndex + 1) * _sectorSize;
    return _data.sublist(offset, offset + _sectorSize);
  }

  Uint8List _readChain(int startSector, Uint8List fat, int secSize) {
    final result = BytesBuilder();
    int current = startSector;
    final fatView = ByteData.sublistView(fat);
    final maxSectors = fat.length ~/ 4;

    while (current != 0xFFFFFFFE && current != 0xFFFFFFFF && current < maxSectors) {
      result.add(_getSector(current));
      current = fatView.getUint32(current * 4, Endian.little);
    }
    return result.takeBytes();
  }

  Uint8List _readMiniChain(int startSector, int streamSize) {
    final result = BytesBuilder();
    int current = startSector;
    final miniFatView = ByteData.sublistView(_miniFat);
    final maxSectors = _miniFat.length ~/ 4;

    while (current != 0xFFFFFFFE && current != 0xFFFFFFFF && current < maxSectors) {
      final offset = current * _miniSectorSize;
      final end = (offset + _miniSectorSize > _miniStream.length) ? _miniStream.length : offset + _miniSectorSize;
      result.add(_miniStream.sublist(offset, end));
      current = miniFatView.getUint32(current * 4, Endian.little);
    }
    final bytes = result.takeBytes();
    return bytes.length > streamSize ? bytes.sublist(0, streamSize) : bytes;
  }

  List<_DirectoryEntry> _parseDirectoryEntries(Uint8List data) {
    final list = <_DirectoryEntry>[];
    final view = ByteData.sublistView(data);
    for (int offset = 0; offset + 128 <= data.length; offset += 128) {
      final nameLen = view.getUint16(offset + 64, Endian.little);
      if (nameLen == 0) continue;
      final nameBytes = data.sublist(offset, offset + nameLen - 2);
      final chars = <int>[];
      for (int i = 0; i < nameBytes.length; i += 2) {
        chars.add(nameBytes[i] | (nameBytes[i + 1] << 8));
      }
      final name = String.fromCharCodes(chars);
      final startSector = view.getUint32(offset + 116, Endian.little);
      final streamSize = view.getUint32(offset + 120, Endian.little);
      list.add(_DirectoryEntry(name, startSector, streamSize));
    }
    return list;
  }
}

class _DirectoryEntry {
  final String name;
  final int startSector;
  final int streamSize;
  _DirectoryEntry(this.name, this.startSector, this.streamSize);
}
