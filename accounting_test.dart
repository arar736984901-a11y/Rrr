import 'package:flutter_test/flutter_test.dart';
import 'package:accounting_erp/services/accounting_service.dart';
import 'package:accounting_erp/core/money.dart';

void main() {
  test('Meter calculation: 7 digits x10 and 8 digits x1 and rollover and negative rejection', () {
    expect(
      AccountingService.meterQuantity(startReading: 100, endReading: 125, digits: 7),
      250,
    );
    expect(
      AccountingService.meterQuantity(startReading: 100, endReading: 125, digits: 8),
      25,
    );
    expect(
      AccountingService.meterQuantity(startReading: 9999990, endReading: 10, digits: 7),
      200,
    );
    expect(
      () => AccountingService.meterQuantity(startReading: 200, endReading: 150, digits: 8),
      throwsA(isA<AccountingException>()),
    );
    expect(
      () => AccountingService.meterQuantity(startReading: -5, endReading: 10, digits: 8),
      throwsA(isA<AccountingException>()),
    );
  });

  test('Money minor units and micro exchange rate conversion', () {
    final minor = Money.fromDouble(12.34);
    expect(minor, 1234);
    expect(Money.toDouble(minor), 12.34);

    final converted = Money.convertByMicroRate(
      amountMinor: 10000,
      fromRateMicros: 3750000,
      toRateMicros: 1000000,
    );
    expect(converted, 37500);
  });
}
