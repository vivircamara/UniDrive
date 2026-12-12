import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/button/wide_button.dart';
import '../components/dashboard/dashboard_filter_bar.dart';
import '../components/dashboard/dashboard_widgets.dart';
import '../models/admin_models.dart';
import '../service/admin_service.dart';
import '../service/report_exporter.dart';
import '../theme/app_colors.dart';


/// Painel de gerenciamento do UniDrive (somente administradores) = fernanda
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final _service = const AdminService();

  DashboardFilter _filter = DashboardFilter.initial();
  DashboardData? _data;
  bool _loading = true;
  bool _exporting = false;
  String? _error;
  int _requestId = 0; // descarta respostas antigas se o filtro mudar rápido

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await _service.fetchDashboard(_filter);
      if (!mounted || id != _requestId) return;
      setState(() => _data = data);
    } on AdminAccessException {
      if (!mounted || id != _requestId) return;
      setState(() {
        _data = null;
        _error = 'Acesso restrito a administradores.';
      });
    } catch (_) {
      if (!mounted || id != _requestId) return;
      setState(() => _error = 'Não foi possível carregar os indicadores.');
    } finally {
      if (mounted && id == _requestId) setState(() => _loading = false);
    }
  }

  void _onFilterChanged(DashboardFilter filter) {
    setState(() => _filter = filter);
    _load();
  }

  Future<void> _export(ExportFormat format, {ReportSection? section}) async {
    final data = _data;
    if (data == null || _exporting) return;

    setState(() => _exporting = true);
    try {
      await ReportExporter.export(
        format: format,
        data: data,
        filter: _filter,
        sections: section == null ? null : {section},
      );
    } catch (_) {
      _showMessage('Não foi possível gerar o relatório.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leadingWidth: 110,
        leading: TextButton.icon(
          onPressed: () => Navigator.maybePop(context),
          style: TextButton.styleFrom(foregroundColor: Colors.black),
          icon: const Icon(Icons.arrow_back_ios_new, size: 16),
          label: Text('Voltar', style: GoogleFonts.montserrat(fontSize: 16)),
        ),
        title: Text(
          'Gerenciamento',
          style: GoogleFonts.montserrat(
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: Colors.black,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(
              'Gerenciamento do UniDrive',
              style: GoogleFonts.montserrat(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.colorSecondary,
              ),
            ),
            Text(
              'Indicadores de uso, qualidade e demanda',
              style: GoogleFonts.montserrat(
                fontSize: 13,
                color: AppColors.subtitle,
              ),
            ),
            const SizedBox(height: 16),

            DashboardFilterBar(filter: _filter, onChanged: _onFilterChanged),
            const SizedBox(height: 16),

            if (data != null) ...[
              _buildDownloadButtons(),
              const SizedBox(height: 16),
            ],

            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _buildError()
            else if (data != null)
              ..._buildContent(data),
          ],
        ),
      ),
    );
  }

    Widget _buildDownloadButtons() {
    return Row(
      children: [
        Expanded(
          child: WideButton(
            label: _exporting ? 'Gerando...' : 'Baixar PDF',
            color: AppColors.colorPrimary,
            centered: true,
            fontSize: 14,
            height: 48,
            onPressed: _exporting ? null : () => _export(ExportFormat.pdf),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: WideButton(
            label: _exporting ? 'Gerando...' : 'Baixar CSV',
            color: AppColors.colorSecondary,
            centered: true,
            fontSize: 14,
            height: 48,
            onPressed: _exporting ? null : () => _export(ExportFormat.csv),
          ),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: GoogleFonts.montserrat(color: AppColors.subtitle),
          ),
          TextButton(onPressed: _load, child: const Text('Tentar novamente')),
        ],
      ),
    );
  }

  List<Widget> _buildContent(DashboardData d) {
    final routes = [...d.routes]..sort((a, b) => b.total.compareTo(a.total));
    final bucket = d.peakBucket;
    final shift = d.peakShift;


    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: KpiCard(
              label: 'Solicitações',
              value: formatInt(d.requests.total),
              icon: Icons.person_search,
              caption: '${formatInt(d.requests.completed)} concluídas',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: KpiCard(
              label: 'Caronas oferecidas',
              value: formatInt(d.rides.total),
              icon: Icons.directions_car,
              caption: '${formatInt(d.rides.completed)} concluídas',
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      KpiCard(
        label: 'Taxa de cancelamento',
        value: formatPct(d.cancellationRate),
        icon: Icons.cancel_outlined,
        color: AppColors.colorRed,
        caption: 'Solic. ${formatPct(d.requests.cancelRate)} · '
            'Caronas ${formatPct(d.rides.cancelRate)}',
      ),
      const SizedBox(height: 16),



      DashboardSection(
        title: 'Solicitações e caronas',
        subtitle: 'Comparativo por status no período selecionado',
        onDownload: () => _export(ExportFormat.csv, section: ReportSection.status),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GroupedColumnChart(
              labels: const ['Concluídas', 'Canceladas', 'Sem combinação'],
              seriesA: [d.requests.completed, d.requests.canceled, d.requests.noMatch],
              seriesB: [d.rides.completed, d.rides.canceled, d.rides.noMatch],
              legendA: 'Solicitações',
              legendB: 'Caronas',
              barWidth: 20,
              height: 190,
            ),
            const SizedBox(height: 20),
            StatusBar(title: 'Solicitações', status: d.requests),
            const SizedBox(height: 20),
            StatusBar(title: 'Caronas', status: d.rides),
            const SizedBox(height: 16),
            Text(
              'Taxa de cancelamento: solicitações ${formatPct(d.requests.cancelRate)} e caronas ${formatPct(d.rides.cancelRate)}',
              style: GoogleFonts.montserrat(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.colorSecondary,
              ),
            ),
          ],
        ),
      ),

      // rotas frequentes
      DashboardSection(
        title: 'Frequência de rotas',
        subtitle: 'Total de solicitações + caronas por rota',
        onDownload: () => _export(ExportFormat.csv, section: ReportSection.routes),
        child: BarListChart(
          items: [
            for (final r in routes)
              BarItem(
                label: r.label,
                value: r.total.toDouble(),
                valueLabel: formatInt(r.total),
                subtitle: 'Solicitações ${formatInt(r.requests)} · '
                    'Caronas ${formatInt(r.rides)}'
                    '${r.gap > 0 ? ' · Faltam ${formatInt(r.gap)} caronas' : ''}',
              ),
          ],
        ),
      ),

      //Turno e horário -----------------------------------------------
      DashboardSection(
        title: 'Turno e horário',
        subtitle: 'Quando as solicitações e caronas mais acontecem',
        onDownload: () =>
            _export(ExportFormat.csv, section: ReportSection.schedule),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (shift != null)
                  InfoChip(
                    icon: Icons.wb_twilight,
                    text: 'Turno mais procurado: ${shift.label}',
                  ),
                if (bucket != null)
                  InfoChip(
                    icon: Icons.schedule,
                    text: 'Pico: faixa das ${bucket.label}',
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Por turno',
              style: GoogleFonts.montserrat(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            GroupedColumnChart(
              labels: [for (final s in d.shifts) s.label],
              seriesA: [for (final s in d.shifts) s.requests],
              seriesB: [for (final s in d.shifts) s.rides],
              legendA: 'Solicitações',
              legendB: 'Caronas',
              barWidth: 22,
            ),
            const SizedBox(height: 20),
            Text(
              'Por horário (faixas de 2h)',
              style: GoogleFonts.montserrat(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            GroupedColumnChart(
              labels: [for (final b in d.timeBuckets) b.label],
              seriesA: [for (final b in d.timeBuckets) b.requests],
              seriesB: [for (final b in d.timeBuckets) b.rides],
              legendA: 'Solicitações',
              legendB: 'Caronas',
              showValues: false,
              barWidth: 8,
            ),
          ],
        ),
      ),

    ];
  }
}