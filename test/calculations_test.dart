import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nirmaan_khata/core/calc.dart';
import 'package:nirmaan_khata/core/catalog.dart';
import 'package:nirmaan_khata/core/dates.dart';
import 'package:nirmaan_khata/core/models.dart';
import 'package:nirmaan_khata/core/money.dart';
import 'package:nirmaan_khata/data/backup.dart';

Entry entry(Kind kind, int total, {int paid = 0, String category = 'Cement', DateTime? date, String id = ''}) => Entry(
  id: id.isEmpty ? newId() : id,
  projectId: 'p',
  kind: kind,
  category: category,
  total: total,
  payments: paid == 0 ? const [] : [Payment(DateTime(2026, 1, 1), paid)],
  date: date ?? DateTime(2026, 1, 1),
);

void main() {
  test('material total = quantity x rate', () {
    expect(materialTotal(qtyMilli: parseQty('100')!, ratePaise: parseMoney('380')!), 3800000);
    expect(materialTotal(qtyMilli: parseQty('2')!, ratePaise: parseMoney('5,000')!), 1000000);
    expect(materialTotal(qtyMilli: parseQty('820.5')!, ratePaise: parseMoney('62.35')!), 5115818);
    expect(materialTotal(qtyMilli: parseQty('0.1')!, ratePaise: parseMoney('0.30')!), 3);
  });

  test('labour total = workers x wage x days', () {
    expect(labourTotal(workers: 2, wagePaise: parseMoney('900')!, daysMilli: parseQty('10')!), 1800000);
    expect(labourTotal(workers: 4, wagePaise: parseMoney('600')!, daysMilli: parseQty('10')!), 2400000);
    expect(labourTotal(workers: 3, wagePaise: parseMoney('650')!, daysMilli: parseQty('5.5')!), 1072500);
  });

  test('grand total, paid and pending', () {
    final t = Totals([
      entry(Kind.material, 3800000, paid: 3800000),
      entry(Kind.labour, 1800000, paid: 500000),
      entry(Kind.other, 450050),
    ]);
    expect(t.grand, 6050050);
    expect(t.paid, 4300000);
    expect(t.pending, 1750050);
    expect(t.paid + t.pending, t.grand);
  });

  test('payment status', () {
    expect(entry(Kind.other, 100, paid: 100).status, PayStatus.paid);
    expect(entry(Kind.other, 100, paid: 40).status, PayStatus.partial);
    expect(entry(Kind.other, 100).status, PayStatus.unpaid);
  });

  test('payment history always adds up', () {
    final d = DateTime(2026, 1, 5);
    for (final target in [0, 50, 100, 250]) {
      final p = adjustPayments([Payment(d, 60), Payment(d, 40)], target, d);
      expect(p.fold<int>(0, (a, x) => a + x.amount), target);
    }
  });

  test('typing and showing money', () {
    expect(parseMoney('12,34,567.5'), 123456750);
    expect(parseMoney('१२५०'), 125000);
    expect(parseMoney(''), null);
    expect(parseMoney('abc'), null);
    expect(parseMoney('-5'), null);
    expect(rupees(123456700), '₹12,34,567');
    expect(rupees(450050), '₹4,500.50');
    expect(rupees(99900), '₹999');
    expect(qtyText(5500), '5.5');
  });

  test('weeks, months and leap days', () {
    expect(dateKey(weekStart(DateTime(2026, 12, 8))), '2026-12-07');
    expect(dateKey(Span.month(DateTime(2028, 2, 10)).to!), '2028-02-29');
    expect(dateKey(Span.lastMonth(DateTime(2027, 1, 15)).from!), '2026-12-01');
    expect(tryParseKey('2026-02-30'), null);
  });

  test('chart columns count each entry once', () {
    final list = [for (var i = 0; i < 400; i++) entry(Kind.material, 100, date: addDays(DateTime(2026, 12, 8), -i))];
    expect(buckets(list, Every.day, DateTime(2026, 12, 8)).fold<int>(0, (a, b) => a + b.value), 700);
    expect(buckets(list, Every.week, DateTime(2026, 12, 8)).fold<int>(0, (a, b) => a + b.value), 3700);
    expect(buckets(list, Every.month, DateTime(2026, 12, 8)).fold<int>(0, (a, b) => a + b.value), 16100);
  });

  test('brick wall is never over-filled', () {
    for (final parts in [
      [1, 1, 1],
      [0, 0, 5],
      [999999, 1, 1],
      [10, 0, 3],
    ]) {
      for (final budget in [0, 10, 5000000]) {
        final b = brickCounts(parts, budget, 60);
        expect(b.fold<int>(0, (a, x) => a + x) <= 60, true);
        for (var i = 0; i < 3; i++) {
          expect(b[i] > 0, parts[i] > 0);
        }
      }
    }
    expect(brickCounts([0, 0, 0], 100, 60).join(), '000');
  });

  test('duplicates are found, but not the entry itself', () {
    final a = entry(Kind.material, 500, id: 'a');
    expect(findDuplicate([a], entry(Kind.material, 500))?.id, 'a');
    expect(findDuplicate([a], a), null);
    expect(findDuplicate([a], entry(Kind.material, 501)), null);
  });

  test('records survive saving and loading', () {
    final e = entry(Kind.labour, 1800000, paid: 500000);
    expect(Entry.fromRow(e.toRow()).toRow().toString(), e.toRow().toString());
  });

  test('a file that is not a backup is refused', () {
    var refused = false;
    try {
      readBackup(Uint8List.fromList([1, 2, 3]));
    } on BackupError {
      refused = true;
    }
    expect(refused, true);
  });
}
