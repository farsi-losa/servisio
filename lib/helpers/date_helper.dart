/// Menambahkan [months] bulan ke [date] dengan aman.
///
/// Jika tanggal hasil meluap (mis. 31 Januari + 1 bulan), tanggal akan
/// di-clamp ke hari terakhir bulan tujuan (28/29 Februari) alih-alih
/// meluber ke bulan berikutnya.
DateTime addMonthsClamped(DateTime date, int months) {
  final totalMonths = date.month - 1 + months;
  final targetYear = date.year + (totalMonths ~/ 12);
  final targetMonth = (totalMonths % 12) + 1;

  // Hari ke-0 dari bulan berikutnya = hari terakhir bulan tujuan.
  final lastDayOfTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
  final targetDay =
      date.day > lastDayOfTargetMonth ? lastDayOfTargetMonth : date.day;

  return DateTime(targetYear, targetMonth, targetDay);
}
