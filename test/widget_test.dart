import 'package:flutter_test/flutter_test.dart';

import 'package:servisio/helpers/date_helper.dart';
import 'package:servisio/models/maintenance_models.dart';

void main() {
  group('addMonthsClamped', () {
    test('menambah bulan secara normal', () {
      expect(
        addMonthsClamped(DateTime(2024, 5, 15), 3),
        DateTime(2024, 8, 15),
      );
    });

    test('melintasi pergantian tahun', () {
      expect(
        addMonthsClamped(DateTime(2024, 11, 20), 5),
        DateTime(2025, 4, 20),
      );
    });

    test('clamp tanggal 31 ke akhir bulan tujuan', () {
      expect(
        addMonthsClamped(DateTime(2024, 1, 31), 1),
        DateTime(2024, 2, 29),
      );
      expect(
        addMonthsClamped(DateTime(2025, 1, 31), 1),
        DateTime(2025, 2, 28),
      );
      expect(
        addMonthsClamped(DateTime(2024, 8, 31), 1),
        DateTime(2024, 9, 30),
      );
    });
  });

  group('Model', () {
    test('Item.fromMap/toMap mempertahankan field', () {
      final item = Item(
        id: 1,
        categoryId: 2,
        name: 'AC Kamar',
        brand: 'Daikin',
        location: 'Lantai 2',
        photoPath: '/tmp/ac.jpg',
        other: 'Garansi 2028',
      );

      final restored = Item.fromMap(item.toMap());
      expect(restored.id, 1);
      expect(restored.categoryId, 2);
      expect(restored.name, 'AC Kamar');
      expect(restored.brand, 'Daikin');
      expect(restored.location, 'Lantai 2');
      expect(restored.other, 'Garansi 2028');
    });

    test('ServiceLog.fromMap mengonversi cost numerik ke double', () {
      final log = ServiceLog.fromMap({
        'id': 7,
        'task_id': 3,
        'service_date': '2024-06-01',
        'cost': 50000,
        'notes': 'Cuci AC',
      });
      expect(log.cost, 50000.0);
      expect(log.taskId, 3);
    });
  });
}
