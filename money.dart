/// تمثيل المبالغ المالية بوحدات صحيحة صغيرة (1 وحدة أساسية = 100 وحدة صغرى)
/// لتجنب أخطاء الفاصلة العائمة (Floating Point) في الحسابات والقيود.
class Money {
  static const int scale = 100;

  static int fromDouble(double value) {
    return (value * scale).round();
  }

  static double toDouble(int minorUnits) {
    return minorUnits / scale;
  }

  static String format(int minorUnits, {String currencyCode = ''}) {
    final absVal = (minorUnits.abs() / scale).toStringAsFixed(2);
    final sign = minorUnits < 0 ? '-' : '';
    return currencyCode.isEmpty ? '$sign$absVal' : '$sign$absVal $currencyCode';
  }

  /// تحويل مبلغ بين عملتين عبر أسعار الصرف المخزنة بوحدات الميكرو (×1,000,000)
  static int convertByMicroRate({
    required int amountMinor,
    required int fromRateMicros,
    required int toRateMicros,
  }) {
    if (fromRateMicros <= 0 || toRateMicros <= 0) {
      throw ArgumentError('سعر الصرف يجب أن يكون أكبر من صفر');
    }
    final BigInt num = BigInt.from(amountMinor) * BigInt.from(fromRateMicros);
    final BigInt res =
        (num + BigInt.from(toRateMicros) ~/ BigInt.from(2)) ~/ BigInt.from(toRateMicros);
    return res.toInt();
  }
}
