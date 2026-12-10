import 'dart:math';

import 'catalog.dart';
import 'dates.dart';
import 'money.dart';

String newId() {
  final r = Random.secure();
  String hex(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
  return '${DateTime.now().millisecondsSinceEpoch.toRadixString(16)}-${hex(12)}';
}

int _now() => DateTime.now().millisecondsSinceEpoch;

class Project {
  Project({required this.id, required this.name, this.budget = 0, this.dailyLimit = 0, int? created, int? updated})
    : created = created ?? _now(),
      updated = updated ?? _now();

  final String id, name;

  /// Both in paise. Zero means "not set".
  final int budget, dailyLimit;
  final int created, updated;

  static const columns = ['id', 'name', 'budget', 'daily_limit', 'created', 'updated'];

  Map<String, Object?> toRow() => {
    'id': id, 'name': name, 'budget': budget, 'daily_limit': dailyLimit, 'created': created, 'updated': updated, //
  };

  factory Project.fromRow(Map<String, Object?> r) => Project(
    id: r['id'] as String,
    name: r['name'] as String,
    budget: r['budget'] as int,
    dailyLimit: r['daily_limit'] as int,
    created: r['created'] as int,
    updated: r['updated'] as int,
  );
}

enum PayStatus {
  paid('Paid'),
  partial('Partial'),
  unpaid('Unpaid');

  const PayStatus(this.label);
  final String label;
}

class Payment {
  const Payment(this.date, this.amount);
  final DateTime date;
  final int amount;
}

class Entry {
  Entry({
    required this.id,
    required this.projectId,
    required this.kind,
    required this.category,
    this.name = '',
    this.qty = 0,
    this.unit = '',
    this.rate = 0,
    this.workers = 0,
    required this.total,
    required this.payments,
    required this.date,
    this.party = '',
    this.notes = '',
    this.photo = '',
    int? created,
    int? updated,
  }) : created = created ?? _now(),
       updated = updated ?? _now();

  final String id, projectId;
  final Kind kind;
  final String category;

  /// Worker name, or the specific item for materials and other expenses.
  final String name;

  /// Material quantity or labour days, in thousandths.
  final int qty;
  final String unit;

  /// Rate per unit or daily wage, in paise.
  final int rate;
  final int workers;
  final int total;
  final List<Payment> payments;
  final DateTime date;
  final String party, notes;

  /// File name only. The folder can move when the app is updated.
  final String photo;
  final int created, updated;

  int get paid => payments.fold(0, (a, p) => a + p.amount);
  int get remaining => total - paid;
  PayStatus get status => remaining <= 0
      ? PayStatus.paid
      : paid > 0
      ? PayStatus.partial
      : PayStatus.unpaid;

  String get title => name.isEmpty
      ? category
      : kind == Kind.material && !category.startsWith('Other')
      ? '$category, $name'
      : name;

  /// How the total was worked out, e.g. "100 Bag × ₹380".
  String get working => switch (kind) {
    Kind.material => '${qtyText(qty)} $unit × ${rupees(rate)}',
    Kind.labour =>
      '$workers ${workers == 1 ? 'worker' : 'workers'} × ${rupees(rate)} × ${qtyText(qty)} ${qty == 1000 ? 'day' : 'days'}',
    Kind.other => '',
  };

  Entry withPayments(List<Payment> p) => Entry(
    id: id,
    projectId: projectId,
    kind: kind,
    category: category,
    name: name,
    qty: qty,
    unit: unit, //
    rate: rate,
    workers: workers,
    total: total,
    payments: p,
    date: date,
    party: party,
    notes: notes,
    photo: photo,
    created: created,
  );

  static const columns = [
    'id', 'project_id', 'kind', 'category', 'name', 'qty', 'unit', 'rate', 'workers', 'total', //
    'payments', 'date', 'party', 'notes', 'photo', 'created', 'updated',
  ];

  Map<String, Object?> toRow() => {
    'id': id, 'project_id': projectId, 'kind': kind.name, 'category': category, 'name': name, //
    'qty': qty, 'unit': unit, 'rate': rate, 'workers': workers, 'total': total,
    'payments': payments.map((p) => '${dateKey(p.date)}:${p.amount}').join(';'),
    'date': dateKey(date), 'party': party, 'notes': notes, 'photo': photo,
    'created': created, 'updated': updated,
  };

  factory Entry.fromRow(Map<String, Object?> r) => Entry(
    id: r['id'] as String,
    projectId: r['project_id'] as String,
    kind: Kind.values.byName(r['kind'] as String),
    category: r['category'] as String,
    name: r['name'] as String,
    qty: r['qty'] as int,
    unit: r['unit'] as String,
    rate: r['rate'] as int,
    workers: r['workers'] as int,
    total: r['total'] as int,
    payments: [
      for (final s in (r['payments'] as String).split(';'))
        if (s.isNotEmpty) Payment(tryParseKey(s.split(':')[0])!, int.parse(s.split(':')[1])),
    ],
    date: tryParseKey(r['date'])!,
    party: r['party'] as String,
    notes: r['notes'] as String,
    photo: r['photo'] as String,
    created: r['created'] as int,
    updated: r['updated'] as int,
  );
}

/// Works out the payment history after the paid amount is changed on the form.
/// The history always adds up to [newPaid].
List<Payment> adjustPayments(List<Payment> old, int newPaid, DateTime on) {
  final was = old.fold(0, (a, p) => a + p.amount);
  if (newPaid == was) return old;
  if (newPaid > was) return [...old, Payment(on, newPaid - was)];
  return newPaid == 0 ? const [] : [Payment(old.isEmpty ? on : old.first.date, newPaid)];
}
