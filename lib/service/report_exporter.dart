import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/admin_models.dart';

// exportação de relatorios
enum ReportSection { summary, status, routes, schedule }
enum ExportFormat { csv, pdf }

class _ReportTable {
  const _ReportTable(this.title, this.headers, this.rows);

  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

/// Gera relatórios (CSV ou PDF) a partir dos dados do dashboard 
class ReportExporter {
  ReportExporter._();

  static Future<void> export({
    required ExportFormat format,
    required DashboardData data,
    required DashboardFilter filter,
    Set<ReportSection>? sections,
  }) async {
    final selected = sections ?? ReportSection.values.toSet();
    final tables = <_ReportTable>[
      for (final s in ReportSection.values)
        if (selected.contains(s)) ..._tables(s, data),
    ];

    final single = selected.length == 1 ? selected.first.name : 'relatorio';
    final base = 'unidrive_${single}_${_stamp()}';

    switch (format) {
      case ExportFormat.csv:
        await _share(
          fileName: '$base.csv',
          bytes: utf8.encode(_csv(tables, filter)),
          mimeType: 'text/csv',
        );
      case ExportFormat.pdf:
        await _share(
          fileName: '$base.pdf',
          bytes: await _pdf(tables, filter),
          mimeType: 'application/pdf',
        );
    }
  }

  // Tabelas 

  static List<_ReportTable> _tables(ReportSection s, DashboardData d) {
    switch (s) {
      case ReportSection.summary:
        return [
          _ReportTable('Resumo', ['Indicador', 'Valor'], [
            ['Solicitações (total)', formatInt(d.requests.total)],
            ['Solicitações concluídas', formatInt(d.requests.completed)],
            ['Solicitações canceladas', formatInt(d.requests.canceled)],
            ['Solicitações sem combinação', formatInt(d.requests.noMatch)],
            ['Caronas (total)', formatInt(d.rides.total)],
            ['Caronas concluídas', formatInt(d.rides.completed)],
            ['Caronas canceladas', formatInt(d.rides.canceled)],
            ['Caronas sem combinação', formatInt(d.rides.noMatch)],
            ['Taxa de cancelamento (solicitações)',
              formatPct(d.requests.cancelRate)],
            ['Taxa de cancelamento (caronas)', formatPct(d.rides.cancelRate)],
            ['Taxa de cancelamento (geral)', formatPct(d.cancellationRate)],
          ]),
        ];
      case ReportSection.status:
        return [
          _ReportTable('Status de solicitações e caronas', [
            'Tipo',
            'Concluídas',
            'Canceladas',
            'Sem combinação',
            'Total',
            'Taxa de cancelamento',
          ], [
            [
              'Solicitações',
              formatInt(d.requests.completed),
              formatInt(d.requests.canceled),
              formatInt(d.requests.noMatch),
              formatInt(d.requests.total),
              formatPct(d.requests.cancelRate),
            ],
            [
              'Caronas',
              formatInt(d.rides.completed),
              formatInt(d.rides.canceled),
              formatInt(d.rides.noMatch),
              formatInt(d.rides.total),
              formatPct(d.rides.cancelRate),
            ],
          ]),
        ];
      case ReportSection.routes:
        final routes = [...d.routes]..sort((a, b) => b.total.compareTo(a.total));
        return [
          _ReportTable('Frequência de rotas', [
            'Rota',
            'Solicitações',
            'Caronas',
            'Total',
            'Déficit de oferta',
          ], [
            for (final r in routes)
              [
                r.label,
                formatInt(r.requests),
                formatInt(r.rides),
                formatInt(r.total),
                formatInt(r.gap),
              ],
          ]),
        ];
      case ReportSection.schedule:
        return [
          _ReportTable('Solicitações e caronas por turno', [
            'Turno',
            'Solicitações',
            'Caronas',
            'Sem combinação',
            'Taxa sem combinação',
          ], [
            for (final t in d.shifts)
              [
                t.label,
                formatInt(t.requests),
                formatInt(t.rides),
                formatInt(t.noMatch),
                formatPct(t.noMatchRate),
              ],
          ]),
          _ReportTable('Solicitações e caronas por horário', [
            'Faixa',
            'Solicitações',
            'Caronas',
          ], [
            for (final b in d.timeBuckets)
              [b.label, formatInt(b.requests), formatInt(b.rides)],
          ]),
        ];
    }
  }

  // arquivo CSV 

  static String _csv(List<_ReportTable> tables, DashboardFilter filter) {
  
    final b = StringBuffer('\uFEFF');
    b.writeln(_row(['Relatório UniDrive']));
    b.writeln(_row([
      'Período',
      '${formatDate(filter.period.start)} a ${formatDate(filter.period.end)}',
    ]));
    b.writeln(_row(['Campus', filter.campus]));
    b.writeln(_row(['Turno', filter.shift]));
    b.writeln();

    for (final t in tables) {
      b.writeln(_row([t.title]));
      b.writeln(_row(t.headers));
      for (final r in t.rows) {
        b.writeln(_row(r));
      }
      b.writeln();
    }
    return b.toString();
  }

  static String _row(List<String> cells) => cells.map(_cell).join(';');

  static String _cell(String v) {
    final needsQuotes = v.contains(';') || v.contains('"') || v.contains('\n');
    final escaped = v.replaceAll('"', '""');
    return needsQuotes ? '"$escaped"' : escaped;
  }

  // arquivo pdf
  static Future<Uint8List> _pdf(
    List<_ReportTable> tables,
    DashboardFilter filter,
  ) async {
    final doc = pw.Document();

    pw.Widget cell(String text, {bool header = false}) => pw.Padding(
          padding: const pw.EdgeInsets.all(4),
          child: pw.Text(
            text,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: header ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Text(
            'Relatório UniDrive',
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Período: ${formatDate(filter.period.start)} a '
            '${formatDate(filter.period.end)}  |  Campus: ${filter.campus}  |  '
            'Turno: ${filter.shift}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 16),
          for (final t in tables) ...[
            pw.Text(
              t.title,
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [for (final h in t.headers) cell(h, header: true)],
                ),
                for (final r in t.rows)
                  pw.TableRow(children: [for (final c in r) cell(c)]),
              ],
            ),
            pw.SizedBox(height: 16),
          ],
        ],
      ),
    );

    return doc.save();
  }

  static Future<void> _share({
    required String fileName,
    required List<int> bytes,
    required String mimeType,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: 'Relatório UniDrive',
      ),
    );
  }

  static String _stamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}';
  }
}