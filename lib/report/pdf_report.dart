import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show TextDirection, TextPainter, TextSpan, TextStyle, FontWeight;
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/catalog.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/money.dart';
import 'report_data.dart';

const _forest = PdfColor.fromInt(0xFF0B3D2C);
const _muted = PdfColor.fromInt(0xFF586575);
const _line = PdfColor.fromInt(0xFFD9E0E7);
const _tint = PdfColor.fromInt(0xFFDDF1E8);
const _kind = [PdfColor.fromInt(0xFF12855B), PdfColor.fromInt(0xFF2F62B5), PdfColor.fromInt(0xFFC9820E)];

/// The PDF library cannot join Hindi letters correctly, so any text it cannot
/// draw is drawn by the phone and placed in the PDF as a sharp picture.
class _Pictures {
  final _map = <String, (pw.MemoryImage, double, double)>{};
  static final _simple = RegExp(r'^[\x20-\x7E -ÿ–—‘’“”•…₹−\n]*$');

  Future<void> add(String s, {double size = 9, double width = 130, bool bold = false, int color = 0xFF12243D}) async {
    if (_simple.hasMatch(s) || _map.containsKey(s)) return;
    const k = 4.0;
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: 'Mukta',
          fontSize: size * k,
          height: 1.4,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          color: ui.Color(color),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width * k);
    final rec = ui.PictureRecorder();
    tp.paint(ui.Canvas(rec), ui.Offset.zero);
    final w = tp.width.ceil().clamp(1, 4000), h = tp.height.ceil().clamp(1, 8000);
    final img = await rec.endRecording().toImage(w, h);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    _map[s] = (pw.MemoryImage(png!.buffer.asUint8List()), w / k, h / k);
    img.dispose();
    tp.dispose();
  }

  pw.Widget text(String s, {pw.TextStyle? style}) {
    final m = _map[s];
    return m == null
        ? pw.Text(s, style: style)
        : pw.SizedBox(
            width: m.$2,
            child: pw.Align(
              alignment: pw.Alignment.centerLeft,
              child: pw.Image(m.$1, width: m.$2, height: m.$3),
            ),
          );
  }
}

Future<Uint8List> buildPdf(ReportData r) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Mukta-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Mukta-Bold.ttf'));
  final pics = _Pictures();
  await pics.add(r.project.name, size: 20, width: 480, bold: true);

  String item(Entry e) => [
    e.title,
    if (e.kind != Kind.material && e.name.isNotEmpty) e.category,
    if (e.party.isNotEmpty) e.party,
    if (e.notes.isNotEmpty) e.notes,
  ].join('\n');
  for (final e in r.entries) {
    await pics.add(item(e));
  }

  final t = r.totals, b = r.project.budget;
  final num9 = pw.TextStyle(font: regular, fontSize: 9);
  final boldStyle = pw.TextStyle(font: bold, fontSize: 9);

  pw.Widget cell(Object v, {bool head = false, bool right = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
    child: pw.Align(
      alignment: right ? pw.Alignment.topRight : pw.Alignment.topLeft,
      child: v is pw.Widget
          ? v
          : pw.Text('$v', style: head ? boldStyle : num9, textAlign: right ? pw.TextAlign.right : null),
    ),
  );

  /// Columns from [firstNumber] on are right-aligned. The last row is a total.
  pw.Widget table(List<String> head, List<List<Object>> rows, List<Object> total, int firstNumber, List<double> flex) =>
      pw.Table(
        columnWidths: {for (final (i, f) in flex.indexed) i: pw.FlexColumnWidth(f)},
        border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _line, width: .6)),
        children: [
          pw.TableRow(
            repeat: true,
            decoration: const pw.BoxDecoration(color: _tint),
            children: [for (final (i, h) in head.indexed) cell(h, head: true, right: i >= firstNumber)],
          ),
          for (final row in rows)
            pw.TableRow(children: [for (final (i, c) in row.indexed) cell(c, right: i >= firstNumber)]),
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: _tint),
            children: [for (final (i, c) in total.indexed) cell(c, head: true, right: i >= firstNumber)],
          ),
        ],
      );

  pw.Widget title(String s) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
    child: pw.Text(
      s,
      style: pw.TextStyle(font: bold, fontSize: 14, color: _forest),
    ),
  );

  pw.Widget figure(String label, int v, {PdfColor? dot}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      children: [
        if (dot != null) pw.Container(width: 14, height: 7, color: dot, margin: const pw.EdgeInsets.only(right: 8)),
        pw.Expanded(child: pw.Text(label, style: const pw.TextStyle(fontSize: 11))),
        pw.Text(rupees(v), style: pw.TextStyle(font: bold, fontSize: 11)),
      ],
    ),
  );

  List<List<Object>> entryRows(List<Entry> l) => [
    for (final e in l)
      [
        dayLabel(e.date),
        pics.text(item(e), style: num9),
        e.working.isEmpty ? '' : e.working,
        rupees(e.total),
        rupees(e.paid),
        rupees(e.remaining),
      ],
  ];
  List<Object> entryTotal(List<Entry> l) => [
    'Total', '', '', //
    rupees(l.fold(0, (a, e) => a + e.total)),
    rupees(l.fold(0, (a, e) => a + e.paid)),
    rupees(l.fold(0, (a, e) => a + e.remaining)),
  ];

  final cats = [
    for (final k in Kind.values)
      for (final c in r.categories(k)) (k, c),
  ];
  final doc =
      pw.Document(
        title: '${r.project.name} report',
        theme: pw.ThemeData.withFont(base: regular, bold: bold),
      )..addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(36),
          maxPages: 2000,
          footer: (c) => pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Nirmaan Khata, page ${c.pageNumber} of ${c.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: _muted),
            ),
          ),
          build: (c) => [
            pics.text(
              r.project.name,
              style: pw.TextStyle(font: bold, fontSize: 20, color: _forest),
            ),
            pw.Text(
              'Construction cost report. ${r.span.label}. Made on ${dayLabel(today())}.',
              style: const pw.TextStyle(fontSize: 10, color: _muted),
            ),
            pw.SizedBox(height: 14),
            pw.Container(
              color: _forest,
              padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      'Total construction cost',
                      style: const pw.TextStyle(color: PdfColors.white, fontSize: 13),
                    ),
                  ),
                  pw.Text(
                    rupees(t.grand),
                    style: pw.TextStyle(font: bold, color: PdfColors.white, fontSize: 22),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            for (final k in Kind.values) figure(k.plural, t.byKind[k]!, dot: _kind[k.index]),
            if (t.grand > 0)
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 4, bottom: 4),
                child: pw.Row(
                  children: [
                    for (final k in Kind.values)
                      if (t.byKind[k]! > 0)
                        pw.Expanded(
                          flex: (t.byKind[k]! * 1000 / t.grand).ceil(),
                          child: pw.Container(
                            height: 12,
                            color: _kind[k.index],
                            margin: const pw.EdgeInsets.only(right: 1.5),
                          ),
                        ),
                  ],
                ),
              ),
            title('Paid and unpaid'),
            figure('Paid', t.paid),
            figure('Still to pay', t.pending),
            if (b > 0) ...[
              title('Budget'),
              figure('Total budget', b),
              figure('Spent so far, all dates', r.totalToDate),
              figure(r.totalToDate > b ? 'Over budget by' : 'Budget left', (b - r.totalToDate).abs()),
            ],
            if (cats.isNotEmpty) ...[
              title('Cost by category'),
              table(
                ['Type', 'Category', 'Share', 'Amount'],
                [
                  for (final (k, c) in cats)
                    [k.label, c.key, '${(c.value * 1000 / t.grand).round() / 10}%', rupees(c.value)],
                ],
                ['Total', '', '', rupees(t.grand)],
                2,
                [2, 4, 1.5, 2.5],
              ),
              for (final (name, rows, month) in [
                ('Month by month', r.months, true),
                ('Day by day', r.days, false),
              ]) ...[
                title(name),
                table(
                  [month ? 'Month' : 'Date', 'Materials', 'Labour', 'Other', 'Total'],
                  [
                    for (final (d, x) in rows)
                      [
                        month ? monthLabel(d) : dayLabel(d),
                        rupees(x.material),
                        rupees(x.labour),
                        rupees(x.other),
                        rupees(x.grand),
                      ],
                  ],
                  ['Total', rupees(t.material), rupees(t.labour), rupees(t.other), rupees(t.grand)],
                  1,
                  [2, 2, 2, 2, 2],
                ),
              ],
            ],
            for (final k in Kind.values)
              if (r.of(k).isNotEmpty) ...[
                title('All ${k == Kind.other ? 'other expense' : k.label.toLowerCase()} entries'),
                table(
                  ['Date', 'Item', k == Kind.other ? '' : 'Working', 'Total', 'Paid', 'Remaining'],
                  entryRows(r.of(k)),
                  entryTotal(r.of(k)),
                  3,
                  [1.7, 4, k == Kind.other ? .4 : 3, 1.8, 1.8, 1.8],
                ),
              ],
          ],
        ),
      );
  return doc.save();
}
