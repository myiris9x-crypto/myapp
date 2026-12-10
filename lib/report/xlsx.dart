import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../core/catalog.dart';
import '../core/dates.dart';
import '../core/models.dart';
import 'report_data.dart';

/// Money cell (paise).
class Rs {
  const Rs(this.paise);
  final int paise;
}

/// Bold total: adds up the money cells above it in the same column.
class Sum {
  const Sum(this.paise);
  final int paise;
}

/// Number cell in thousandths.
class Num {
  const Num(this.milli);
  final int milli;
}

class Head {
  const Head(this.text);
  final String text;
}

class _Sheet {
  _Sheet(this.name, this.widths, this.rows, {this.freeze = true});
  final String name;
  final List<double> widths;
  final List<List<Object?>> rows;
  final bool freeze;
}

Uint8List buildXlsx(ReportData r) {
  final t = r.totals, b = r.project.budget;
  List<Head> h(List<String> s) => [for (final x in s) Head(x)];
  Rs remaining(Entry e) => Rs(e.remaining);

  final sheets = [
    _Sheet(
      'Summary',
      [34, 20],
      [
        [Head(r.project.name)],
        ['Period', r.span.label],
        ['Report made on', today()],
        [],
        h(['Cost', 'Amount (₹)']),
        ['Materials', Rs(t.material)],
        ['Labour', Rs(t.labour)],
        ['Other expenses', Rs(t.other)],
        [const Head('Total construction cost'), Sum(t.grand)],
        [],
        h(['Payments', 'Amount (₹)']),
        ['Paid', Rs(t.paid)],
        ['Still to pay', Rs(t.pending)],
        if (b > 0) ...[
          [],
          h(['Budget', 'Amount (₹)']),
          ['Total budget', Rs(b)],
          ['Spent so far (all dates)', Rs(r.totalToDate)],
          ['Budget left', Rs(b - r.totalToDate)],
        ],
      ],
      freeze: false,
    ),
    _Sheet(
      'Categories',
      [20, 30, 18],
      [
        h(['Type', 'Category', 'Amount (₹)']),
        for (final k in Kind.values)
          for (final c in r.categories(k)) [k.plural, c.key, Rs(c.value)],
        [const Head('Total'), null, Sum(t.grand)],
      ],
    ),
    for (final (name, rows, month) in [('Monthly', r.months, true), ('Daily', r.days, false)])
      _Sheet(
        name,
        [16, 18, 18, 18, 18],
        [
          h([month ? 'Month' : 'Date', 'Materials (₹)', 'Labour (₹)', 'Other (₹)', 'Total (₹)']),
          for (final (d, x) in rows)
            [month ? monthLabel(d) : d, Rs(x.material), Rs(x.labour), Rs(x.other), Rs(x.grand)],
          [const Head('Total'), Sum(t.material), Sum(t.labour), Sum(t.other), Sum(t.grand)],
        ],
      ),
    _Sheet(
      'Materials',
      [14, 24, 22, 11, 11, 15, 17, 17, 17, 12, 24, 34],
      [
        h([
          'Date', 'Material', 'Brand or name', 'Quantity', 'Unit', 'Rate (₹)', 'Total (₹)', 'Paid (₹)', //
          'Remaining (₹)', 'Status', 'Supplier', 'Notes',
        ]),
        for (final e in r.of(Kind.material))
          [
            e.date, e.category, e.name, Num(e.qty), e.unit, Rs(e.rate), Rs(e.total), Rs(e.paid), remaining(e), //
            e.status.label, e.party, e.notes,
          ],
        _sums(r.of(Kind.material), 6),
      ],
    ),
    _Sheet(
      'Labour',
      [14, 22, 22, 10, 16, 10, 17, 17, 17, 12, 34],
      [
        h([
          'Payment date', 'Work', 'Worker name', 'Workers', 'Daily wage (₹)', 'Days', 'Total (₹)', //
          'Advance or paid (₹)', 'Remaining (₹)', 'Status', 'Notes',
        ]),
        for (final e in r.of(Kind.labour))
          [
            e.date, e.category, e.name, Num(e.workers * 1000), Rs(e.rate), Num(e.qty), Rs(e.total), Rs(e.paid), //
            remaining(e), e.status.label, e.notes,
          ],
        _sums(r.of(Kind.labour), 6),
      ],
    ),
    _Sheet(
      'Other expenses',
      [14, 24, 28, 17, 17, 17, 12, 24, 34],
      [
        h(['Date', 'Category', 'Details', 'Amount (₹)', 'Paid (₹)', 'Remaining (₹)', 'Status', 'Paid to', 'Notes']),
        for (final e in r.of(Kind.other))
          [e.date, e.category, e.name, Rs(e.total), Rs(e.paid), remaining(e), e.status.label, e.party, e.notes],
        _sums(r.of(Kind.other), 3),
      ],
    ),
    _Sheet(
      'Still to pay',
      [14, 12, 32, 24, 17, 17, 17],
      [
        h(['Date', 'Type', 'Item', 'Supplier or payee', 'Total (₹)', 'Paid (₹)', 'Remaining (₹)']),
        for (final e in r.pending) [e.date, e.kind.label, e.title, e.party, Rs(e.total), Rs(e.paid), remaining(e)],
        _sums(r.pending, 4),
      ],
    ),
  ];
  return _zip(sheets);
}

List<Object?> _sums(List<Entry> l, int blanks) => [
  const Head('Total'),
  for (var i = 1; i < blanks; i++) null,
  Sum(l.fold(0, (a, e) => a + e.total)),
  Sum(l.fold(0, (a, e) => a + e.paid)),
  Sum(l.fold(0, (a, e) => a + e.remaining)),
];

String _esc(String s) => s
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F￾￿]'), '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _money(int paise) =>
    '${paise < 0 ? '-' : ''}${paise.abs() ~/ 100}.${(paise.abs() % 100).toString().padLeft(2, '0')}';

String _col(int i) => String.fromCharCode(65 + i);

String _sheetXml(_Sheet s) {
  final b = StringBuffer(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetViews><sheetView workbookViewId="0">',
  );
  if (s.freeze) b.write('<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>');
  b.write('</sheetView></sheetViews><cols>');
  for (final (i, w) in s.widths.indexed) {
    b.write('<col min="${i + 1}" max="${i + 1}" width="$w" customWidth="1"/>');
  }
  b.write('</cols><sheetData>');
  for (final (ri, row) in s.rows.indexed) {
    b.write('<row r="${ri + 1}">');
    for (final (ci, v) in row.indexed) {
      final ref = '${_col(ci)}${ri + 1}';
      String text(String t, int style) =>
          '<c r="$ref" t="inlineStr" s="$style"><is><t xml:space="preserve">${_esc(t)}</t></is></c>';
      b.write(switch (v) {
        null || '' => '',
        Head(:final text) => '<c r="$ref" t="inlineStr" s="1"><is><t xml:space="preserve">${_esc(text)}</t></is></c>',
        String() => text(v, 0),
        Rs(:final paise) => '<c r="$ref" s="2"><v>${_money(paise)}</v></c>',
        Sum(:final paise) => _sum(s, ri, ci, ref, paise),
        Num(:final milli) => '<c r="$ref" s="0"><v>${milli / 1000}</v></c>',
        DateTime() =>
          '<c r="$ref" s="4"><v>${DateTime.utc(v.year, v.month, v.day).difference(DateTime.utc(1899, 12, 30)).inDays}</v></c>',
        _ => text('$v', 0),
      });
    }
    b.write('</row>');
  }
  b.write('</sheetData></worksheet>');
  return b.toString();
}

String _sum(_Sheet s, int ri, int ci, String ref, int paise) {
  var top = ri;
  while (top > 0 && s.rows[top - 1].length > ci && s.rows[top - 1][ci] is Rs) {
    top--;
  }
  final f = top == ri ? '' : '<f>SUM(${_col(ci)}${top + 1}:${_col(ci)}$ri)</f>';
  return '<c r="$ref" s="3">$f<v>${_money(paise)}</v></c>';
}

Uint8List _zip(List<_Sheet> sheets) {
  const x = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  const ct = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  const rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const pkg = 'http://schemas.openxmlformats.org/package/2006';
  const main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  final n = sheets.length;
  String each(String Function(int i) f) => [for (var i = 1; i <= n; i++) f(i)].join();
  final files = {
    '[Content_Types].xml':
        '$x<Types xmlns="$pkg/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="$ct.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="$ct.styles+xml"/>'
        '${each((i) => '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="$ct.worksheet+xml"/>')}</Types>',
    '_rels/.rels':
        '$x<Relationships xmlns="$pkg/relationships">'
        '<Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    'xl/workbook.xml':
        '$x<workbook xmlns="$main" xmlns:r="$rel"><sheets>'
        '${each((i) => '<sheet name="${sheets[i - 1].name}" sheetId="$i" r:id="rId$i"/>')}</sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '$x<Relationships xmlns="$pkg/relationships">'
        '${each((i) => '<Relationship Id="rId$i" Type="$rel/worksheet" Target="worksheets/sheet$i.xml"/>')}'
        '<Relationship Id="rId${n + 1}" Type="$rel/styles" Target="styles.xml"/></Relationships>',
    // Number format 164 groups digits the Indian way (12,34,567.00).
    'xl/styles.xml':
        '$x<styleSheet xmlns="$main"><numFmts count="2">'
        '<numFmt numFmtId="164" formatCode="[&gt;=10000000]##\\,##\\,##\\,##0.00;[&gt;=100000]##\\,##\\,##0.00;#,##0.00"/>'
        '<numFmt numFmtId="165" formatCode="dd\\-mmm\\-yyyy"/></numFmts>'
        '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
        '<fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>'
        '<fill><patternFill patternType="solid"><fgColor rgb="FFDDF1E8"/></patternFill></fill></fills>'
        '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="5">'
        '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf fontId="1" fillId="2" applyFont="1" applyFill="1" xfId="0"/>'
        '<xf numFmtId="164" applyNumberFormat="1" xfId="0"/>'
        '<xf numFmtId="164" fontId="1" fillId="2" applyNumberFormat="1" applyFont="1" applyFill="1" xfId="0"/>'
        '<xf numFmtId="165" applyNumberFormat="1" applyAlignment="1" xfId="0"><alignment horizontal="left"/></xf>'
        '</cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>',
    for (final (i, s) in sheets.indexed) 'xl/worksheets/sheet${i + 1}.xml': _sheetXml(s),
  };
  final zip = Archive();
  files.forEach((k, v) => zip.addFile(ArchiveFile.bytes(k, utf8.encode(v))));
  return ZipEncoder().encodeBytes(zip);
}
