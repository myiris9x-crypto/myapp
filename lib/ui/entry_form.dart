import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../core/calc.dart';
import '../core/catalog.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/money.dart';
import 'theme.dart';
import 'widgets.dart';

/// Opens the add / edit screen. [copy] fills in details from an earlier entry.
Future<void> openForm(BuildContext context, Kind kind, {Entry? edit, Entry? copy, DateTime? date}) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => EntryForm(kind: kind, edit: edit, copy: copy, date: date ?? today()),
      ),
    );

class EntryForm extends StatefulWidget {
  const EntryForm({super.key, required this.kind, this.edit, this.copy, required this.date});
  final Kind kind;
  final Entry? edit, copy;
  final DateTime date;
  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  final form = GlobalKey<FormState>();
  late final Entry? src = widget.edit ?? widget.copy;
  late final String id = widget.edit?.id ?? newId();
  late String? category = src?.category;
  late DateTime date = widget.edit?.date ?? widget.date;
  late String unit = src?.unit ?? '';
  late String photo = widget.edit?.photo ?? '';
  late PayStatus status = widget.edit?.status ?? PayStatus.paid;
  late final name = TextEditingController(text: src?.name);
  late final party = TextEditingController(text: src?.party);
  late final notes = TextEditingController(text: widget.edit?.notes);
  late final rate = TextEditingController(text: src == null || kind == Kind.other ? '' : moneyInput(src!.rate));
  late final qty = TextEditingController(text: widget.edit == null ? '' : qtyText(widget.edit!.qty));
  late final workers = TextEditingController(
    text: src != null && kind == Kind.labour ? '${src!.workers}' : (kind == Kind.labour ? '1' : ''),
  );
  late final amount = TextEditingController(
    text: widget.edit != null && kind == Kind.other ? moneyInput(widget.edit!.total) : '',
  );
  late final paid = TextEditingController(
    text: widget.edit?.status == PayStatus.partial ? moneyInput(widget.edit!.paid) : '',
  );
  bool busy = false, done = false, noCategory = false;
  final added = <String>{};

  Kind get kind => widget.kind;
  List<TextEditingController> get _all => [name, party, notes, rate, qty, workers, amount, paid];

  @override
  void initState() {
    super.initState();
    _start = _snapshot;
    for (final c in _all) {
      c.addListener(_changed);
    }
  }

  late final String _start;
  String get _snapshot => [..._all.map((c) => c.text), category, unit, photo, status, date].join('\u0001');
  bool get dirty => _snapshot != _start;

  void _changed() => setState(() {});

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  int? get total => switch (kind) {
    Kind.material => switch ((parseQty(qty.text), parseMoney(rate.text))) {
      (final int q, final int r) => materialTotal(qtyMilli: q, ratePaise: r),
      _ => null,
    },
    Kind.labour => switch ((int.tryParse(workers.text), parseMoney(rate.text), parseQty(qty.text))) {
      (final int w, final int r, final int d) => labourTotal(workers: w, wagePaise: r, daysMilli: d),
      _ => null,
    },
    Kind.other => parseMoney(amount.text),
  };

  bool get isOther => category?.startsWith('Other') ?? false;

  Future<void> save() async {
    if (busy) return;
    setState(() => noCategory = category == null);
    final ok = form.currentState!.validate();
    if (!ok || category == null) {
      toast(context, category == null ? 'Choose ${_categoryPrompt()} first' : 'Check the fields marked in red');
      return;
    }
    setState(() => busy = true);
    final app = AppScope.read(context), nav = Navigator.of(context), messenger = ScaffoldMessenger.of(context);
    final t = total!;
    final paidNow = switch (status) {
      PayStatus.paid => t,
      PayStatus.unpaid => 0,
      PayStatus.partial => parseMoney(paid.text)!,
    };
    final e = Entry(
      id: id,
      projectId: widget.edit?.projectId ?? app.project.id,
      kind: kind,
      category: category!,
      name: name.text.trim(),
      qty: kind == Kind.other ? 0 : parseQty(qty.text)!,
      unit: kind == Kind.material ? unit : '',
      rate: kind == Kind.other ? 0 : parseMoney(rate.text)!,
      workers: kind == Kind.labour ? int.parse(workers.text) : 0,
      total: t,
      payments: adjustPayments(widget.edit?.payments ?? const [], paidNow, widget.edit == null ? date : today()),
      date: date,
      party: party.text.trim(),
      notes: notes.text.trim(),
      photo: photo,
      created: widget.edit?.created,
    );
    try {
      final dup = findDuplicate(app.entries, e);
      if (dup != null &&
          !await confirm(
            context,
            'Already added?',
            '${dup.title} for ${rupees(dup.total)} is already saved on ${dayLabel(dup.date)}. Save this one as well?',
            'Save as well',
            danger: false,
          )) {
        setState(() => busy = false);
        return;
      }
      final before = app.overDailyLimit;
      await app.saveEntry(e);
      for (final f in added.where((f) => f != photo)) {
        await app.device.deletePhoto(f);
      }
      done = true;
      nav.pop();
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              !before && app.overDailyLimit
                  ? 'Saved. Today’s spending is ${rupees(app.todayTotal)}, over your daily limit of ${rupees(app.project.dailyLimit)}.'
                  : 'Saved ${rupees(t)}',
            ),
          ),
        );
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, 'Could not save. Check that your phone has free storage, then try again.');
      }
    }
  }

  Future<void> leave() async {
    if (dirty && !await confirm(context, 'Leave without saving?', 'What you typed here will be lost.', 'Leave')) return;
    if (!mounted) return;
    final device = AppScope.read(context).device;
    done = true;
    Navigator.pop(context);
    for (final f in added) {
      await device.deletePhoto(f);
    }
  }

  String _categoryPrompt() => switch (kind) {
    Kind.material => 'a material',
    Kind.labour => 'the type of work',
    Kind.other => 'the type of expense',
  };

  String? _positive(String? v, int? Function(String) parse, String what) {
    final n = parse(v ?? '');
    return n == null || n <= 0 ? 'Enter $what' : null;
  }

  Widget _number(
    TextEditingController c,
    String label,
    String? Function(String?) check, {
    String? prefix,
    bool whole = false,
    int decimals = 2,
    String? helper,
  }) => TextFormField(
    controller: c,
    validator: check,
    autovalidateMode: AutovalidateMode.onUnfocus,
    keyboardType: TextInputType.numberWithOptions(decimal: !whole),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(whole ? r'^[0-9]{0,4}' : '^[0-9०-९,]{0,11}(\\.[0-9०-९]{0,$decimals})?')),
    ],
    textInputAction: TextInputAction.next,
    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
    decoration: InputDecoration(labelText: label, prefixText: prefix, helperText: helper),
  );

  Widget _text(TextEditingController c, String label, {String? Function(String?)? check, int lines = 1}) =>
      TextFormField(
        controller: c,
        validator: check,
        minLines: lines,
        maxLines: lines == 1 ? 1 : 5,
        maxLength: lines == 1 ? 80 : 500,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: lines == 1 ? TextInputAction.next : TextInputAction.newline,
        decoration: InputDecoration(labelText: label, counterText: ''),
      );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    final p = Palette.of(context), text = Theme.of(context).textTheme;
    final entries = AppScope.of(context).entries;
    final last = category == null
        ? null
        : entries.where((e) => e.kind == kind && e.category == category && e.id != id).firstOrNull;
    final t = total;
    final due = t == null
        ? null
        : switch (status) {
            PayStatus.paid => 0,
            PayStatus.unpaid => t,
            PayStatus.partial => t - (parseMoney(paid.text) ?? 0),
          };
    final noun = kind == Kind.other ? 'expense' : kind.label.toLowerCase();

    return PopScope(
      canPop: done || !dirty && added.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) leave();
      },
      child: Scaffold(
        appBar: AppBar(title: Text('${widget.edit == null ? 'Add' : 'Edit'} $noun')),
        body: Form(
          key: form,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Choose ${_categoryPrompt()}',
                      style: text.titleMedium?.copyWith(color: noCategory && category == null ? p.bad : null),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        for (final c in categoriesOf(kind))
                          ChoiceChip(
                            avatar: Icon(c.icon, size: 19, color: p.kind(kind)),
                            label: Text(c.name),
                            selected: category == c.name,
                            onSelected: (_) => setState(() {
                              if (kind == Kind.material && (unit.isEmpty || category != c.name)) {
                                unit = entries.where((e) => e.category == c.name).firstOrNull?.unit ?? c.unit;
                              }
                              category = c.name;
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (kind == Kind.material) ...[
                      if (isOther) ...[
                        _text(
                          name,
                          'Material name',
                          check: (v) => v!.trim().isEmpty ? 'Enter the material name' : null,
                        ),
                        gap,
                      ],
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _number(qty, 'Quantity', (v) => _positive(v, parseQty, 'the quantity'), decimals: 3),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey(unit),
                              initialValue: unit.isEmpty ? null : unit,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Unit'),
                              validator: (v) => v == null ? 'Choose a unit' : null,
                              items: [
                                for (final u in {...units, if (unit.isNotEmpty) unit})
                                  DropdownMenuItem(value: u, child: Text(u)),
                              ],
                              onChanged: (v) => setState(() {
                                unit = v!;
                              }),
                            ),
                          ),
                        ],
                      ),
                      gap,
                      _number(
                        rate,
                        unit.isEmpty ? 'Rate per unit' : 'Rate per ${unit.toLowerCase()}',
                        (v) => _positive(v, parseMoney, 'the rate'),
                        prefix: '₹ ',
                      ),
                    ],
                    if (kind == Kind.labour) ...[
                      _text(name, 'Worker name (optional)'),
                      gap,
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _number(
                              workers,
                              'Workers',
                              (v) => _positive(v, int.tryParse, 'how many'),
                              whole: true,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _number(
                              qty,
                              'Days worked',
                              (v) => _positive(v, parseQty, 'the days'),
                              decimals: 2,
                              helper: 'Half day = 0.5',
                            ),
                          ),
                        ],
                      ),
                      gap,
                      _number(
                        rate,
                        'Daily wage per worker',
                        (v) => _positive(v, parseMoney, 'the daily wage'),
                        prefix: '₹ ',
                      ),
                    ],
                    if (kind != Kind.other && last != null && last.rate != parseMoney(rate.text))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          icon: const Icon(Icons.history_rounded, size: 20),
                          label: Text(
                            'Use last rate, ${rupees(last.rate)}${kind == Kind.material ? ' per ${last.unit.toLowerCase()}' : ''}',
                          ),
                          onPressed: () => setState(() {
                            rate.text = moneyInput(last.rate);
                            if (kind == Kind.material) unit = last.unit;
                          }),
                        ),
                      ),
                    if (kind == Kind.other) ...[
                      _number(amount, 'Amount', (v) => _positive(v, parseMoney, 'the amount'), prefix: '₹ '),
                      gap,
                      _text(name, 'What was it for? (optional)'),
                    ],
                    gap,
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        final d = await pickDay(context, date);
                        if (d != null) {
                          setState(() {
                            date = d;
                          });
                        }
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: switch (kind) {
                            Kind.material => 'Purchase date',
                            Kind.labour => 'Payment date',
                            Kind.other => 'Date',
                          },
                          suffixIcon: const Icon(Icons.calendar_today_rounded, size: 20),
                        ),
                        child: Text(friendlyDay(date), style: text.bodyLarge),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text('Payment', style: text.titleMedium),
                    const SizedBox(height: 8),
                    SegmentedButton<PayStatus>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        textStyle: const TextStyle(fontFamily: 'Mukta', fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      segments: [
                        for (final s in PayStatus.values)
                          ButtonSegment(
                            value: s,
                            label: Text(kind == Kind.labour && s == PayStatus.partial ? 'Advance' : s.label),
                          ),
                      ],
                      selected: {status},
                      onSelectionChanged: (s) => setState(() {
                        status = s.first;
                      }),
                    ),
                    if (status == PayStatus.partial) ...[
                      gap,
                      _number(paid, kind == Kind.labour ? 'Advance paid' : 'Amount paid so far', (v) {
                        final a = parseMoney(v ?? '');
                        if (a == null || a <= 0) return 'Enter the amount paid';
                        if (t != null && a >= t) return 'This covers the full ${rupees(t)}. Choose Paid instead.';
                        return null;
                      }, prefix: '₹ '),
                    ],
                    const SizedBox(height: 18),
                    if (kind != Kind.labour) ...[
                      _text(party, kind == Kind.material ? 'Shop or supplier (optional)' : 'Paid to (optional)'),
                      gap,
                    ],
                    if (kind == Kind.material && !isOther) ...[_text(name, 'Brand or type (optional)'), gap],
                    _text(notes, 'Notes (optional)', lines: 2),
                    if (kind != Kind.labour) ...[
                      gap,
                      _PhotoField(
                        name: photo,
                        onAdded: (f) => setState(() {
                          added.add(f);
                          photo = f;
                        }),
                        onRemoved: () => setState(() {
                          photo = '';
                        }),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: Material(
          color: Theme.of(context).colorScheme.surface,
          child: Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: p.line)),
            ),
            // Keeps the total and Save button above the keyboard.
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            due != null && due > 0 ? 'Total, ${rupees(due)} still to pay' : 'Total',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, color: due != null && due > 0 ? p.bad : p.muted),
                          ),
                          Amount(t ?? 0, size: 26),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed: busy ? null : save,
                      style: FilledButton.styleFrom(minimumSize: const Size(124, 54)),
                      child: Text(widget.edit == null ? 'Save' : 'Save changes'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoField extends StatelessWidget {
  const _PhotoField({required this.name, required this.onAdded, required this.onRemoved});
  final String name;
  final ValueChanged<String> onAdded;
  final VoidCallback onRemoved;

  Future<void> _add(BuildContext context, bool camera) async {
    try {
      final f = await AppScope.read(context).device.addPhoto(camera: camera);
      if (f != null) onAdded(f);
    } catch (_) {
      if (context.mounted) {
        toast(context, 'Could not open the ${camera ? 'camera' : 'gallery'}. Allow access in phone settings.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => name.isNotEmpty
      ? Row(
          children: [
            BillPhoto(name, height: 96, width: 96),
            const SizedBox(width: 12),
            TextButton.icon(
              onPressed: onRemoved,
              icon: const Icon(Icons.close_rounded),
              label: const Text('Remove bill photo'),
            ),
          ],
        )
      : Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _add(context, true),
                icon: const Icon(Icons.photo_camera_rounded),
                label: const Text('Bill photo'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _add(context, false),
                icon: const Icon(Icons.photo_library_rounded),
                label: const Text('Gallery'),
              ),
            ),
          ],
        );
}

class BillPhoto extends StatefulWidget {
  const BillPhoto(this.name, {super.key, this.height, this.width});
  final String name;
  final double? height, width;
  @override
  State<BillPhoto> createState() => _BillPhotoState();
}

class _BillPhotoState extends State<BillPhoto> {
  late Future<Uint8List?> bytes = AppScope.read(context).device.readPhoto(widget.name);

  @override
  void didUpdateWidget(BillPhoto old) {
    super.didUpdateWidget(old);
    if (old.name != widget.name) bytes = AppScope.read(context).device.readPhoto(widget.name);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: bytes,
    builder: (c, s) => s.data == null
        ? SizedBox(
            height: widget.height,
            width: widget.width,
            child: Center(child: Text(s.connectionState == ConnectionState.done ? 'Photo not found' : '')),
          )
        : Semantics(
            button: true,
            label: 'Bill photo, tap to enlarge',
            child: GestureDetector(
              onTap: () => Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    backgroundColor: Colors.black,
                    appBar: AppBar(
                      backgroundColor: Colors.black,
                      foregroundColor: Colors.white,
                      title: const Text('Bill', style: TextStyle(color: Colors.white)),
                    ),
                    body: InteractiveViewer(maxScale: 6, child: Center(child: Image.memory(s.data!))),
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(s.data!, height: widget.height, width: widget.width, fit: BoxFit.cover),
              ),
            ),
          ),
  );
}
