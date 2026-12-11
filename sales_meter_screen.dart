import 'package:flutter/material.dart';
import '../core/money.dart';
import '../services/accounting_service.dart';
import '../services/print_service.dart';

class SalesMeterScreen extends StatefulWidget {
  final String fiscalYear;
  final String username;
  final String role;

  const SalesMeterScreen({
    super.key,
    this.fiscalYear = '2026',
    this.username = 'admin',
    this.role = 'ADMIN',
  });

  @override
  State<SalesMeterScreen> createState() => _SalesMeterScreenState();
}

class _SalesMeterScreenState extends State<SalesMeterScreen> {
  final _refCtrl = TextEditingController();
  final _startCtrl = TextEditingController(text: '1000');
  final _endCtrl = TextEditingController(text: '1050');
  final _priceCtrl = TextEditingController(text: '2.50');
  final _receiverSigCtrl = TextEditingController();
  final _cashierSigCtrl = TextEditingController();
  final _accountantSigCtrl = TextEditingController();

  int _digits = 7;
  int? _customMultiplier = 10;
  String _docType = 'SALE_CASH';
  String _currency = 'SAR';
  int? _lastSavedDocId;
  String _statusMessage = '';

  int get _computedQty {
    final s = int.tryParse(_startCtrl.text.trim());
    final e = int.tryParse(_endCtrl.text.trim());
    if (s == null || e == null) return 0;
    try {
      return AccountingService.meterQuantity(
        startReading: s,
        endReading: e,
        digits: _digits,
        multiplier: _customMultiplier,
      );
    } catch (_) {
      return 0;
    }
  }

  int get _computedTotalMinor {
    final priceDouble = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    return _computedQty * Money.fromDouble(priceDouble);
  }

  Future<void> _saveAndPost() async {
    try {
      final s = int.parse(_startCtrl.text.trim());
      final e = int.parse(_endCtrl.text.trim());
      final priceMinor = Money.fromDouble(double.parse(_priceCtrl.text.trim()));

      final rateMicros = _currency == 'USD'
          ? 3750000
          : _currency == 'YER'
              ? 4000
              : 1000000;

      final docId = await AccountingService().saveAndPostDocument(
        docType: _docType,
        fiscalYear: widget.fiscalYear,
        docDate: DateTime.now().millisecondsSinceEpoch,
        branchId: 1,
        currencyCode: _currency,
        exchangeRateMicros: rateMicros,
        username: widget.username,
        role: widget.role,
        referenceNo: _refCtrl.text.trim().isEmpty ? null : _refCtrl.text.trim(),
        cashboxId: 1,
        partyId: 1,
        partyAccountCode: _docType == 'SALE_CREDIT' ? '110301' : '110101',
        receiverSig: _receiverSigCtrl.text.trim(),
        cashierSig: _cashierSigCtrl.text.trim(),
        accountantSig: _accountantSigCtrl.text.trim(),
        lines: [
          {
            'item_id': _digits == 7 ? 1 : 2,
            'description': 'فاتورة عداد ($_digits خانات)',
            'meter_start': s,
            'meter_end': e,
            'meter_digits': _digits,
            'meter_multiplier': _customMultiplier,
            'unit_price_minor': priceMinor,
          }
        ],
      );

      setState(() {
        _lastSavedDocId = docId;
        _statusMessage = 'تم حفظ وترحيل المستند بنجاح (رقم السجل: $docId)';
      });
    } catch (err) {
      setState(() {
        _statusMessage = err.toString();
      });
    }
  }

  Future<void> _printDoc() async {
    if (_lastSavedDocId == null) {
      setState(() => _statusMessage = 'احفظ المستند أولاً قبل الطباعة');
      return;
    }
    try {
      await PrintService().printDocumentWithCopyLabel(
        documentId: _lastSavedDocId!,
        username: widget.username,
        role: widget.role,
      );
    } catch (err) {
      setState(() => _statusMessage = err.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('فاتورة المبيعات وحاسبة العدادات')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _docType,
                      decoration: const InputDecoration(
                        labelText: 'نوع الفاتورة',
                        filled: true,
                        fillColor: Color(0xFFFFF8E1),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'SALE_CASH', child: Text('بيع نقدي')),
                        DropdownMenuItem(value: 'SALE_CREDIT', child: Text('بيع آجل')),
                      ],
                      onChanged: (v) => setState(() => _docType = v ?? 'SALE_CASH'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _currency,
                      decoration: const InputDecoration(
                        labelText: 'العملة',
                        filled: true,
                        fillColor: Color(0xFFFFF8E1),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'SAR', child: Text('ريال سعودي (SAR)')),
                        DropdownMenuItem(value: 'YER', child: Text('ريال يمني (YER)')),
                        DropdownMenuItem(value: 'USD', child: Text('دولار أمريكي (USD)')),
                      ],
                      onChanged: (v) => setState(() => _currency = v ?? 'SAR'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _refCtrl,
                decoration: const InputDecoration(labelText: 'رقم المرجع (اختياري)'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('عداد 7 خانات (×10)'),
                    selected: _digits == 7 && _customMultiplier == 10,
                    onSelected: (_) => setState(() {
                      _digits = 7;
                      _customMultiplier = 10;
                    }),
                  ),
                  ChoiceChip(
                    label: const Text('عداد عادي 8 خانات (×1)'),
                    selected: _digits == 8 && _customMultiplier == 1,
                    onSelected: (_) => setState(() {
                      _digits = 8;
                      _customMultiplier = 1;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _startCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'القراءة الأولى',
                        filled: true,
                        fillColor: Color(0xFFFFF8E1),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _endCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'القراءة الأخيرة',
                        filled: true,
                        fillColor: Color(0xFFFFF8E1),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'سعر الوحدة',
                  filled: true,
                  fillColor: Color(0xFFFFF8E1),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('الكمية المحتسبة آلياً: $_computedQty'),
                      const SizedBox(height: 6),
                      Text(
                        'الإجمالي: ${Money.format(_computedTotalMinor, currencyCode: _currency)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _receiverSigCtrl,
                decoration: const InputDecoration(labelText: 'توقيع المستلم'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _cashierSigCtrl,
                decoration: const InputDecoration(labelText: 'توقيع أمين الصندوق'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _accountantSigCtrl,
                decoration: const InputDecoration(labelText: 'توقيع المحاسب'),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _saveAndPost,
                      icon: const Icon(Icons.check_circle),
                      label: const Text('حفظ وترحيل'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _printDoc,
                      icon: const Icon(Icons.print),
                      label: const Text('طباعة (أصل/صورة)'),
                    ),
                  ),
                ],
              ),
              if (_statusMessage.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  _statusMessage,
                  style: TextStyle(
                    color: _statusMessage.startsWith('تم') ? Colors.green.shade800 : Colors.red.shade800,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
