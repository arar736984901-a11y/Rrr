import 'package:sqflite/sqflite.dart';
import '../core/money.dart';
import '../database/database_helper.dart';

class AccountingException implements Exception {
  final String messageAr;
  AccountingException(this.messageAr);
  @override
  String toString() => messageAr;
}

class AccountingService {
  final DatabaseHelper _dbHelper;
  AccountingService({DatabaseHelper? dbHelper}) : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  static int multiplierForDigits(int digits) {
    return digits == 7 ? 10 : 1;
  }

  static int meterQuantity({
    required int startReading,
    required int endReading,
    int digits = 8,
    int? multiplier,
  }) {
    if (startReading < 0 || endReading < 0) {
      throw AccountingException('رفض العملية: قراءة العداد لا يمكن أن تكون سالبة');
    }
    if (digits < 1 || digits > 12) {
      throw AccountingException('عدد خانات العداد غير صالح');
    }

    final int effectiveMultiplier = multiplier ?? multiplierForDigits(digits);
    if (effectiveMultiplier != 1 && effectiveMultiplier != 10) {
      throw AccountingException('معامل الضرب للعداد يجب أن يكون 1 أو 10');
    }

    int rawDiff;
    if (endReading >= startReading) {
      rawDiff = endReading - startReading;
    } else {
      int maxScale = 1;
      for (int i = 0; i < digits; i++) {
        maxScale *= 10;
      }
      final int rolledDiff = (maxScale - startReading) + endReading;
      if (rolledDiff > (maxScale ~/ 2)) {
        throw AccountingException(
          'رفض العملية: القراءة الأخيرة ($endReading) أقل من القراءة الأولى ($startReading) دون تدوير منطقي',
        );
      }
      rawDiff = rolledDiff;
    }

    return rawDiff * effectiveMultiplier;
  }

  Future<String> nextAutoNo(
    Transaction txn, {
    required String docType,
    required String yearCode,
    required String prefix,
  }) async {
    final rows = await txn.query(
      'sequences',
      where: 'doc_type = ? AND year_code = ?',
      whereArgs: [docType, yearCode],
    );

    int nextNum = 1;
    if (rows.isEmpty) {
      await txn.insert('sequences', {
        'doc_type': docType,
        'year_code': yearCode,
        'prefix': prefix,
        'last_no': 1,
      });
    } else {
      nextNum = ((rows.first['last_no'] as int?) ?? 0) + 1;
      await txn.update(
        'sequences',
        {'last_no': nextNum},
        where: 'doc_type = ? AND year_code = ?',
        whereArgs: [docType, yearCode],
      );
    }

    return '$prefix-${nextNum.toString().padLeft(4, '0')}';
  }

  Future<void> ensureMonthNotLocked(
    DatabaseExecutor exec, {
    required String fiscalYear,
    required int timestampMs,
    required int branchId,
  }) async {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final month = dt.month;

    final lockedRows = await exec.query(
      'monthly_closures',
      where:
          'fiscal_year = ? AND month_no = ? AND is_locked = 1 AND (branch_id IS NULL OR branch_id = ?)',
      whereArgs: [fiscalYear, month, branchId],
    );

    if (lockedRows.isNotEmpty) {
      throw AccountingException(
          'الشهر رقم ($month) للسنة ($fiscalYear) مقفل محاسبياً ولا يقبل الترحيل أو التعديل');
    }
  }

  Future<void> requirePermission(
    DatabaseExecutor exec, {
    required String role,
    required String screenKey,
    required String actionColumn,
  }) async {
    if (role.toUpperCase() == 'ADMIN') return;

    final rows = await exec.query(
      'permissions',
      where: 'role = ? AND screen_key = ?',
      whereArgs: [role.toUpperCase(), screenKey],
    );

    if (rows.isEmpty || ((rows.first[actionColumn] as int?) ?? 0) != 1) {
      throw AccountingException('لا تملك صلاحية تنفيذ هذا الإجراء على شاشة ($screenKey)');
    }
  }

  Future<void> checkLicenseAndClock(DatabaseExecutor exec, {bool incrementUsage = false}) async {
    final rows = await exec.query('license_state', where: 'id = 1');
    if (rows.isEmpty) {
      throw AccountingException('حالة الترخيص غير مهيأة');
    }

    final lic = rows.first;
    final now = DateTime.now().millisecondsSinceEpoch;
    final lastSeen = (lic['last_seen_ts'] as int?) ?? now;
    final isBlocked = ((lic['is_blocked'] as int?) ?? 0) == 1;

    if (isBlocked) {
      throw AccountingException('النسخة موقوفة، يرجى مراجعة مزود النظام');
    }

    if (now + 300000 < lastSeen) {
      await exec.update('license_state', {'is_blocked': 1}, where: 'id = 1');
      throw AccountingException('تم رصد تلاعب في تاريخ الساعة وتم إيقاف النظام مؤقتاً');
    }

    final type = (lic['license_type'] as String?) ?? 'TRIAL';
    if (type == 'TRIAL') {
      final expiresAt = lic['expires_at'] as int?;
      final maxOps = lic['max_ops'] as int?;
      final usedOps = (lic['used_ops'] as int?) ?? 0;

      if (expiresAt != null && now > expiresAt) {
        throw AccountingException('انتهت فترة النسخة التجريبية، يرجى تفعيل الترخيص');
      }
      if (maxOps != null && usedOps >= maxOps) {
        throw AccountingException('تم استنفاد الحد الأقصى لعمليات النسخة التجريبية ($maxOps عملية)');
      }
      if (incrementUsage) {
        await exec.update(
          'license_state',
          {'used_ops': usedOps + 1, 'last_seen_ts': now},
          where: 'id = 1',
        );
      } else {
        await exec.update('license_state', {'last_seen_ts': now}, where: 'id = 1');
      }
    } else if (type == 'ANNUAL') {
      final expiresAt = lic['expires_at'] as int?;
      if (expiresAt != null && now > expiresAt) {
        throw AccountingException('انتهى الاشتراك السنوي، يرجى تجديد الترخيص');
      }
      await exec.update('license_state', {'last_seen_ts': now}, where: 'id = 1');
    } else {
      await exec.update('license_state', {'last_seen_ts': now}, where: 'id = 1');
    }
  }

  Future<int> _insertBalancedJournal(
    Transaction txn, {
    required String entryNo,
    required int entryDate,
    required String fiscalYear,
    required String sourceDocType,
    required int sourceDocId,
    required String description,
    required String currencyCode,
    required int exchangeRateMicros,
    required String username,
    required List<Map<String, dynamic>> lines,
  }) async {
    int sumDebitBase = 0;
    int sumCreditBase = 0;

    final preparedLines = <Map<String, dynamic>>[];

    for (final l in lines) {
      final acc = l['account_code'] as String;
      final debitMinor = (l['debit_minor'] as int?) ?? 0;
      final creditMinor = (l['credit_minor'] as int?) ?? 0;

      if (debitMinor < 0 || creditMinor < 0) {
        throw AccountingException('لا يُسمح بقيم سالبة في سطور القيد');
      }
      if (debitMinor == 0 && creditMinor == 0) continue;

      final debitBase = Money.convertByMicroRate(
        amountMinor: debitMinor,
        fromRateMicros: exchangeRateMicros,
        toRateMicros: 1000000,
      );
      final creditBase = Money.convertByMicroRate(
        amountMinor: creditMinor,
        fromRateMicros: exchangeRateMicros,
        toRateMicros: 1000000,
      );

      sumDebitBase += debitBase;
      sumCreditBase += creditBase;

      preparedLines.add({
        'account_code': acc,
        'debit_minor': debitMinor,
        'credit_minor': creditMinor,
        'currency_code': currencyCode,
        'amount_base_minor': debitBase > 0 ? debitBase : creditBase,
        'memo': l['memo'] ?? description,
      });
    }

    if (preparedLines.isEmpty || sumDebitBase != sumCreditBase) {
      throw AccountingException(
        'رفض حفظ القيد: القيد غير متوازن بعملة الأساس (مدين: $sumDebitBase، دائن: $sumCreditBase)',
      );
    }

    final journalId = await txn.insert('journal_entries', {
      'entry_no': entryNo,
      'entry_date': entryDate,
      'fiscal_year': fiscalYear,
      'source_doc_type': sourceDocType,
      'source_doc_id': sourceDocId,
      'description': description,
      'is_posted': 1,
      'created_by': username,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });

    for (final pl in preparedLines) {
      await txn.insert('journal_lines', {
        'journal_id': journalId,
        'account_code': pl['account_code'],
        'debit_minor': pl['debit_minor'],
        'credit_minor': pl['credit_minor'],
        'currency_code': pl['currency_code'],
        'amount_base_minor': pl['amount_base_minor'],
        'memo': pl['memo'],
      });

      final debitMinor = pl['debit_minor'] as int;
      final creditMinor = pl['credit_minor'] as int;
      final netDelta = debitMinor - creditMinor;

      await txn.rawUpdate(
        'UPDATE chart_of_accounts SET balance_minor = balance_minor + ? WHERE code = ?',
        [netDelta, pl['account_code']],
      );
    }

    return journalId;
  }

  Future<int> saveAndPostDocument({
    required String docType,
    required String fiscalYear,
    required int docDate,
    required int branchId,
    required String currencyCode,
    required int exchangeRateMicros,
    required String username,
    required String role,
    String? referenceNo,
    int? cashboxId,
    int? partyId,
    String? partyAccountCode,
    String? receiverSig,
    String? cashierSig,
    String? accountantSig,
    required List<Map<String, dynamic>> lines,
  }) async {
    final db = await _dbHelper.database;

    return db.transaction<int>((txn) async {
      await requirePermission(txn, role: role, screenKey: 'documents', actionColumn: 'can_post');
      await checkLicenseAndClock(txn, incrementUsage: true);
      await ensureMonthNotLocked(txn, fiscalYear: fiscalYear, timestampMs: docDate, branchId: branchId);

      if (lines.isEmpty) {
        throw AccountingException('لا يمكن حفظ مستند بدون سطور');
      }

      int docTotalMinor = 0;
      final computedLines = <Map<String, dynamic>>[];

      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];
        int qtyMilli = (line['qty_milli'] as int?) ?? 1000;

        if (line['meter_start'] != null && line['meter_end'] != null) {
          final mStart = line['meter_start'] as int;
          final mEnd = line['meter_end'] as int;
          final digits = (line['meter_digits'] as int?) ?? 8;
          final mult = line['meter_multiplier'] as int?;
          final units = meterQuantity(
            startReading: mStart,
            endReading: mEnd,
            digits: digits,
            multiplier: mult,
          );
          qtyMilli = units * 1000;
        }

        final unitPriceMinor = (line['unit_price_minor'] as int?) ?? 0;
        if (unitPriceMinor < 0 || qtyMilli <= 0) {
          throw AccountingException('الكمية أو السعر غير صالح في السطر رقم (${i + 1})');
        }

        final lineTotalMinor =
            ((BigInt.from(qtyMilli) * BigInt.from(unitPriceMinor)) ~/ BigInt.from(1000)).toInt();
        docTotalMinor += lineTotalMinor;

        computedLines.add({
          'line_no': i + 1,
          'item_id': line['item_id'],
          'description': line['description'] ?? 'بند محاسبي',
          'meter_start': line['meter_start'],
          'meter_end': line['meter_end'],
          'meter_digits': (line['meter_digits'] as int?) ?? 8,
          'meter_multiplier': (line['meter_multiplier'] as int?) ??
              multiplierForDigits((line['meter_digits'] as int?) ?? 8),
          'qty_milli': qtyMilli,
          'unit_price_minor': unitPriceMinor,
          'line_total_minor': lineTotalMinor,
        });
      }

      final prefixMap = {
        'SALE_CASH': 'INV-C',
        'SALE_CREDIT': 'INV-R',
        'PURCHASE': 'PUR',
        'RECEIPT': 'RCV',
        'PAYMENT': 'PAY',
        'STOCK_IN': 'STI',
        'STOCK_OUT': 'STO',
      };
      final docNo = await nextAutoNo(
        txn,
        docType: docType,
        yearCode: fiscalYear,
        prefix: prefixMap[docType] ?? 'DOC',
      );

      final now = DateTime.now().millisecondsSinceEpoch;
      final docId = await txn.insert('documents_header', {
        'doc_type': docType,
        'doc_no': docNo,
        'reference_no': referenceNo,
        'doc_date': docDate,
        'fiscal_year': fiscalYear,
        'branch_id': branchId,
        'currency_code': currencyCode,
        'exchange_rate_micros': exchangeRateMicros,
        'cashbox_id': cashboxId,
        'party_id': partyId,
        'party_account_code': partyAccountCode,
        'total_minor': docTotalMinor,
        'is_posted': 1,
        'print_count': 0,
        'receiver_sig': receiverSig,
        'cashier_sig': cashierSig,
        'accountant_sig': accountantSig,
        'created_by': username,
        'created_at': now,
      });

      for (final cl in computedLines) {
        await txn.insert('document_lines', {
          'document_id': docId,
          ...cl,
        });

        final itemId = cl['item_id'] as int?;
        final qtyMilli = cl['qty_milli'] as int;
        if (itemId != null) {
          int stockDelta = 0;
          if (docType == 'PURCHASE' || docType == 'STOCK_IN') stockDelta = qtyMilli;
          if (docType == 'SALE_CASH' || docType == 'SALE_CREDIT' || docType == 'STOCK_OUT') {
            stockDelta = -qtyMilli;
          }

          if (stockDelta != 0) {
            final existingStock = await txn.query(
              'stock_balances',
              where: 'branch_id = ? AND item_id = ?',
              whereArgs: [branchId, itemId],
            );
            if (existingStock.isEmpty) {
              await txn.insert('stock_balances', {
                'branch_id': branchId,
                'item_id': itemId,
                'qty_milli': stockDelta,
              });
            } else {
              await txn.rawUpdate(
                'UPDATE stock_balances SET qty_milli = qty_milli + ? WHERE branch_id = ? AND item_id = ?',
                [stockDelta, branchId, itemId],
              );
            }
          }
        }
      }

      String cashboxAcc = '110101';
      if (cashboxId != null) {
        final cbRows = await txn.query('cashboxes', where: 'id = ?', whereArgs: [cashboxId]);
        if (cbRows.isNotEmpty) {
          cashboxAcc = (cbRows.first['account_code'] as String?) ?? '110101';
        }
      }

      final journalLines = <Map<String, dynamic>>[];
      if (docType == 'SALE_CASH') {
        journalLines.add({'account_code': cashboxAcc, 'debit_minor': docTotalMinor, 'credit_minor': 0});
        journalLines.add({'account_code': '410101', 'debit_minor': 0, 'credit_minor': docTotalMinor});
      } else if (docType == 'SALE_CREDIT') {
        final custAcc = partyAccountCode ?? '110301';
        journalLines.add({'account_code': custAcc, 'debit_minor': docTotalMinor, 'credit_minor': 0});
        journalLines.add({'account_code': '410101', 'debit_minor': 0, 'credit_minor': docTotalMinor});
      } else if (docType == 'PURCHASE') {
        final supAcc = partyAccountCode ?? '210101';
        journalLines.add({'account_code': '110401', 'debit_minor': docTotalMinor, 'credit_minor': 0});
        journalLines.add({'account_code': supAcc, 'debit_minor': 0, 'credit_minor': docTotalMinor});
      } else if (docType == 'RECEIPT') {
        final fromAcc = partyAccountCode ?? '110301';
        journalLines.add({'account_code': cashboxAcc, 'debit_minor': docTotalMinor, 'credit_minor': 0});
        journalLines.add({'account_code': fromAcc, 'debit_minor': 0, 'credit_minor': docTotalMinor});
      } else if (docType == 'PAYMENT') {
        final toAcc = partyAccountCode ?? '210101';
        journalLines.add({'account_code': toAcc, 'debit_minor': docTotalMinor, 'credit_minor': 0});
        journalLines.add({'account_code': cashboxAcc, 'debit_minor': 0, 'credit_minor': docTotalMinor});
      } else if (docType == 'STOCK_IN') {
        final offAcc = partyAccountCode ?? '310101';
        journalLines.add({'account_code': '110401', 'debit_minor': docTotalMinor, 'credit_minor': 0});
        journalLines.add({'account_code': offAcc, 'debit_minor': 0, 'credit_minor': docTotalMinor});
      } else if (docType == 'STOCK_OUT') {
        final offAcc = partyAccountCode ?? '510101';
        journalLines.add({'account_code': offAcc, 'debit_minor': docTotalMinor, 'credit_minor': 0});
        journalLines.add({'account_code': '110401', 'debit_minor': 0, 'credit_minor': docTotalMinor});
      } else {
        throw AccountingException('نوع المستند غير مدعوم للترحيل');
      }

      final jNo = await nextAutoNo(txn, docType: 'JV', yearCode: fiscalYear, prefix: 'JV');
      await _insertBalancedJournal(
        txn,
        entryNo: jNo,
        entryDate: docDate,
        fiscalYear: fiscalYear,
        sourceDocType: docType,
        sourceDocId: docId,
        description: 'ترحيل المستند رقم $docNo',
        currencyCode: currencyCode,
        exchangeRateMicros: exchangeRateMicros,
        username: username,
        lines: journalLines,
      );

      await txn.insert('audit_logs', {
        'action_type': 'SAVE_AND_POST',
        'entity_type': 'DOCUMENT',
        'entity_id': docNo,
        'details': 'ترحيل المستند $docType بقيمة $docTotalMinor',
        'username': username,
        'created_at': now,
      });

      return docId;
    });
  }

  Future<void> unpostDocument({
    required int documentId,
    required String username,
    required String role,
  }) async {
    final db = await _dbHelper.database;

    await db.transaction((txn) async {
      await requirePermission(txn, role: role, screenKey: 'documents', actionColumn: 'can_unpost');
      await checkLicenseAndClock(txn);

      final docRows = await txn.query('documents_header', where: 'id = ?', whereArgs: [documentId]);
      if (docRows.isEmpty) {
        throw AccountingException('المستند غير موجود');
      }

      final doc = docRows.first;
      if (((doc['is_posted'] as int?) ?? 0) == 0) {
        throw AccountingException('المستند غير مرحل بالفعل');
      }

      final fiscalYear = doc['fiscal_year'] as String;
      final docDate = doc['doc_date'] as int;
      final branchId = doc['branch_id'] as int;
      final docType = doc['doc_type'] as String;
      final docNo = doc['doc_no'] as String;

      await ensureMonthNotLocked(txn, fiscalYear: fiscalYear, timestampMs: docDate, branchId: branchId);

      final lines = await txn.query('document_lines', where: 'document_id = ?', whereArgs: [documentId]);
      for (final l in lines) {
        final itemId = l['item_id'] as int?;
        final qtyMilli = (l['qty_milli'] as int?) ?? 0;
        if (itemId != null && qtyMilli > 0) {
          int reverseDelta = 0;
          if (docType == 'PURCHASE' || docType == 'STOCK_IN') reverseDelta = -qtyMilli;
          if (docType == 'SALE_CASH' || docType == 'SALE_CREDIT' || docType == 'STOCK_OUT') {
            reverseDelta = qtyMilli;
          }

          if (reverseDelta != 0) {
            await txn.rawUpdate(
              'UPDATE stock_balances SET qty_milli = qty_milli + ? WHERE branch_id = ? AND item_id = ?',
              [reverseDelta, branchId, itemId],
            );
          }
        }
      }

      final journals = await txn.query(
        'journal_entries',
        where: 'source_doc_type = ? AND source_doc_id = ?',
        whereArgs: [docType, documentId],
      );

      for (final j in journals) {
        final jId = j['id'] as int;
        final jLines = await txn.query('journal_lines', where: 'journal_id = ?', whereArgs: [jId]);
        for (final jl in jLines) {
          final accCode = jl['account_code'] as String;
          final debitMinor = (jl['debit_minor'] as int?) ?? 0;
          final creditMinor = (jl['credit_minor'] as int?) ?? 0;
          final netDelta = debitMinor - creditMinor;
          await txn.rawUpdate(
            'UPDATE chart_of_accounts SET balance_minor = balance_minor - ? WHERE code = ?',
            [netDelta, accCode],
          );
        }
        await txn.delete('journal_entries', where: 'id = ?', whereArgs: [jId]);
      }

      await txn.update('documents_header', {'is_posted': 0}, where: 'id = ?', whereArgs: [documentId]);

      await txn.insert('audit_logs', {
        'action_type': 'UNPOST',
        'entity_type': 'DOCUMENT',
        'entity_id': docNo,
        'details': 'إلغاء ترحيل المستند $docNo وعكس القيود والمخزون',
        'username': username,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  Future<int> saveManualJournal({
    required String fiscalYear,
    required int entryDate,
    required int branchId,
    required String currencyCode,
    required int exchangeRateMicros,
    required String description,
    required String username,
    required String role,
    required List<Map<String, dynamic>> lines,
  }) async {
    final db = await _dbHelper.database;
    return db.transaction<int>((txn) async {
      await requirePermission(txn, role: role, screenKey: 'journal', actionColumn: 'can_post');
      await checkLicenseAndClock(txn, incrementUsage: true);
      await ensureMonthNotLocked(txn, fiscalYear: fiscalYear, timestampMs: entryDate, branchId: branchId);

      final jNo = await nextAutoNo(txn, docType: 'JV', yearCode: fiscalYear, prefix: 'JV');
      return _insertBalancedJournal(
        txn,
        entryNo: jNo,
        entryDate: entryDate,
        fiscalYear: fiscalYear,
        sourceDocType: 'MANUAL_JV',
        sourceDocId: 0,
        description: description,
        currencyCode: currencyCode,
        exchangeRateMicros: exchangeRateMicros,
        username: username,
        lines: lines,
      );
    });
  }

  Future<String> registerPrint({
    required int documentId,
    required String username,
    required String role,
  }) async {
    final db = await _dbHelper.database;

    return db.transaction<String>((txn) async {
      await requirePermission(txn, role: role, screenKey: 'documents', actionColumn: 'can_print');

      final rows = await txn.query('documents_header', where: 'id = ?', whereArgs: [documentId]);
      if (rows.isEmpty) {
        throw AccountingException('المستند غير موجود');
      }

      final currentCount = ((rows.first['print_count'] as int?) ?? 0) + 1;
      final docNo = rows.first['doc_no'] as String;

      await txn.update(
        'documents_header',
        {'print_count': currentCount},
        where: 'id = ?',
        whereArgs: [documentId],
      );

      await txn.insert('audit_logs', {
        'action_type': 'PRINT',
        'entity_type': 'DOCUMENT',
        'entity_id': docNo,
        'details': 'طباعة المستند رقم $docNo (محاولة رقم $currentCount)',
        'username': username,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });

      if (currentCount == 1) {
        return 'نسخة أصلية';
      }
      return 'صورة طبق الأصل — نسخة رقم ${currentCount - 1}';
    });
  }
}
