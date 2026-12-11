import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../core/money.dart';
import '../database/database_helper.dart';
import 'accounting_service.dart';

class PrintService {
  Future<void> printDocumentWithCopyLabel({
    required int documentId,
    required String username,
    required String role,
  }) async {
    final copyLabel = await AccountingService().registerPrint(
      documentId: documentId,
      username: username,
      role: role,
    );

    final db = await DatabaseHelper.instance.database;
    final docRows = await db.query('documents_header', where: 'id = ?', whereArgs: [documentId]);
    if (docRows.isEmpty) return;
    final doc = docRows.first;

    final compRows = await db.query('companies', limit: 1);
    final companyName =
        compRows.isNotEmpty ? (compRows.first['name_ar'] as String? ?? 'المنشأة') : 'المنشأة';

    final lines = await db.query(
      'document_lines',
      where: 'document_id = ?',
      whereArgs: [documentId],
      orderBy: 'line_no ASC',
    );

    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(companyName,
                      style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  pw.Text(copyLabel,
                      style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Text('رقم المستند: ${doc['doc_no']} | النوع: ${doc['doc_type']}'),
              pw.Text('العملة: ${doc['currency_code']} | المرجع: ${doc['reference_no'] ?? '-'}'),
              pw.Divider(),
              pw.Table.fromTextArray(
                headers: ['البيان', 'بداية العداد', 'نهاية العداد', 'الكمية', 'السعر', 'الإجمالي'],
                data: lines.map((l) {
                  final qtyUnits = ((l['qty_milli'] as int?) ?? 0) / 1000.0;
                  final priceVal = Money.toDouble((l['unit_price_minor'] as int?) ?? 0);
                  final totalVal = Money.toDouble((l['line_total_minor'] as int?) ?? 0);
                  return [
                    l['description'].toString(),
                    (l['meter_start'] ?? '-').toString(),
                    (l['meter_end'] ?? '-').toString(),
                    qtyUnits.toStringAsFixed(2),
                    priceVal.toStringAsFixed(2),
                    totalVal.toStringAsFixed(2),
                  ];
                }).toList(),
              ),
              pw.SizedBox(height: 12),
              pw.Text(
                'الإجمالي الكلي: ${Money.format((doc['total_minor'] as int?) ?? 0, currencyCode: doc['currency_code'].toString())}',
                style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
              ),
              pw.Spacer(),
              pw.Divider(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('توقيع المستلم: ${doc['receiver_sig'] ?? '________'}'),
                  pw.Text('توقيع أمين الصندوق: ${doc['cashier_sig'] ?? '________'}'),
                  pw.Text('توقيع المحاسب: ${doc['accountant_sig'] ?? '________'}'),
                ],
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }
}
