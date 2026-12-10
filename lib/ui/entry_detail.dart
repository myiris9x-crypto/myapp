import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/catalog.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/money.dart';
import 'entry_form.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> openDetail(BuildContext context, Entry e) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => EntryDetail(e.id)));

class EntryDetail extends StatelessWidget {
  const EntryDetail(this.id, {super.key});
  final String id;

  Future<void> _pay(BuildContext context, Entry e) async {
    final app = AppScope.read(context);
    final amount = await showDialog<int>(context: context, builder: (_) => _PayDialog(e));
    if (amount == null) return;
    await app.saveEntry(e.withPayments([...e.payments, Payment(today(), amount)]));
    if (context.mounted) toast(context, 'Payment of ${rupees(amount)} saved');
  }

  Future<void> _delete(BuildContext context, Entry e) async {
    final app = AppScope.read(context), nav = Navigator.of(context), messenger = ScaffoldMessenger.of(context);
    if (!await confirm(
      context,
      'Delete this entry?',
      '${e.title}, ${rupees(e.total)} on ${dayLabel(e.date)}. This cannot be undone.',
      'Delete',
    )) {
      return;
    }
    nav.pop();
    await app.deleteEntry(e);
    messenger
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text('Entry deleted')));
  }

  @override
  Widget build(BuildContext context) {
    final e = AppScope.of(context).entries.where((x) => x.id == id).firstOrNull;
    if (e == null) return const Scaffold();
    final p = Palette.of(context), text = Theme.of(context).textTheme;
    Widget row(String k, String v) => v.isEmpty
        ? const SizedBox()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 118,
                  child: Text(k, style: TextStyle(color: p.muted)),
                ),
                Expanded(
                  child: Text(v, style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500, height: 1.3)),
                ),
              ],
            ),
          );
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Delete',
            onPressed: () => _delete(context, e),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
          IconButton(
            tooltip: 'Edit',
            onPressed: () => openForm(context, e.kind, edit: e),
            icon: const Icon(Icons.edit_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              Row(
                children: [
                  KindIcon(e.kind, category: e.category, size: 52),
                  const SizedBox(width: 14),
                  Expanded(child: Text(e.title, style: text.titleLarge)),
                ],
              ),
              const SizedBox(height: 14),
              Amount(e.total, size: 36),
              if (e.working.isNotEmpty) Text(e.working, style: TextStyle(color: p.muted, fontSize: 16)),
              const SizedBox(height: 16),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('Payment', style: text.titleMedium)),
                        StatusTag(e),
                      ],
                    ),
                    const SizedBox(height: 4),
                    row(e.kind == Kind.labour ? 'Advance / paid' : 'Paid', rupees(e.paid)),
                    row('Remaining', rupees(e.remaining)),
                    if (e.payments.length > 1) ...[
                      const Divider(height: 18),
                      for (final pay in e.payments) row(dayLabel(pay.date), rupees(pay.amount)),
                    ],
                    if (e.remaining > 0) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _pay(context, e),
                          icon: const Icon(Icons.payments_rounded),
                          label: const Text('Record a payment'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Panel(
                child: Column(
                  children: [
                    row('Date', friendlyDay(e.date)),
                    row('Category', e.category),
                    row(e.kind == Kind.material ? 'Supplier' : 'Paid to', e.party),
                    row('Notes', e.notes),
                  ],
                ),
              ),
              if (e.photo.isNotEmpty) ...[
                const SizedBox(height: 12),
                BillPhoto(e.photo, height: 240, width: double.infinity),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => openForm(context, e.kind, copy: e),
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Add again with today’s date'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PayDialog extends StatefulWidget {
  const _PayDialog(this.entry);
  final Entry entry;
  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  late final c = TextEditingController(text: moneyInput(widget.entry.remaining));
  String? error;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _save() {
    final a = parseMoney(c.text), left = widget.entry.remaining;
    if (a == null || a <= 0) return setState(() => error = 'Enter the amount paid');
    if (a > left) return setState(() => error = 'Only ${rupees(left)} is left to pay');
    Navigator.pop(context, a);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Record a payment'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${rupees(widget.entry.remaining)} is left to pay for ${widget.entry.title}.'),
        const SizedBox(height: 14),
        TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          decoration: InputDecoration(labelText: 'Amount paid today', prefixText: '₹ ', errorText: error),
          onSubmitted: (_) => _save(),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: _save, child: const Text('Save payment')),
    ],
  );
}
