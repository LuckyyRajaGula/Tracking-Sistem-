import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String rupiah(num amount) => _currency.format(amount);

  static String shortDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) return '-';
    final DateTime? dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('dd MMM yyyy, HH:mm').format(dt.toLocal());
  }

  static String distance(double? meters) {
    if (meters == null) return '-';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }
}
