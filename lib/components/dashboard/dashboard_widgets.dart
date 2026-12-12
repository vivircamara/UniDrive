import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/admin_models.dart';
import '../../theme/app_colors.dart';

class DashboardSection extends StatelessWidget {
  const DashboardSection({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.onDownload,
  });

  final String title;
  final String? subtitle;
  final Widget child;


  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.colorWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.montserrat(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.colorSecondary,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: GoogleFonts.montserrat(
                          fontSize: 11,
                          color: AppColors.subtitle,
                        ),
                      ),
                  ],
                ),
              ),
              if (onDownload != null)
                IconButton(
                  tooltip: 'Baixar esta seção (CSV)',
                  onPressed: onDownload,
                  icon: const Icon(Icons.download_rounded, size: 22),
                  color: AppColors.colorPrimary,
                ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

//indicador de icone, valor e legenda
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.caption,
    this.color = AppColors.colorPrimary,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.colorWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: AppColors.colorWhite),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.montserrat(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.subtitle,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.montserrat(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.colorSecondary,
            ),
          ),
          if (caption != null)
            Text(
              caption!,
              style: GoogleFonts.montserrat(
                fontSize: 10,
                color: AppColors.subtitle,
              ),
            ),
        ],
      ),
    );
  }
}


// Lista de barras horizontais (rotas, campus, motivos)

class BarItem {
  const BarItem({
    required this.label,
    required this.value,
    required this.valueLabel,
    this.subtitle,
  });

  final String label;
  final double value;
  final String valueLabel;
  final String? subtitle;
}

class BarListChart extends StatelessWidget {
  const BarListChart({
    super.key,
    required this.items,
    this.color = AppColors.colorPrimary,
  });

  final List<BarItem> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final maxValue = items.fold<double>(0, (m, e) => e.value > m ? e.value : m);

    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.label,
                        style: GoogleFonts.montserrat(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                    Text(
                      item.valueLabel,
                      style: GoogleFonts.montserrat(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.colorSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: maxValue == 0 ? 0 : item.value / maxValue,
                    minHeight: 8,
                    backgroundColor: const Color(0xFFE9ECF2),
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
                if (item.subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      item.subtitle!,
                      style: GoogleFonts.montserrat(
                        fontSize: 10,
                        color: AppColors.subtitle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}


// grafico de olunas agrupadas (turno, horário): solicitações x caronas

class GroupedColumnChart extends StatelessWidget {
  const GroupedColumnChart({
    super.key,
    required this.labels,
    required this.seriesA,
    required this.seriesB,
    required this.legendA,
    required this.legendB,
    this.colorA = AppColors.colorPrimary,
    this.colorB = AppColors.colorSecondary,
    this.showValues = true,
    this.barWidth = 16,
    this.height = 170,
  });

  final List<String> labels;
  final List<int> seriesA;
  final List<int> seriesB;
  final String legendA;
  final String legendB;
  final Color colorA;
  final Color colorB;
  final bool showValues;
  final double barWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    var maxValue = 0;
    for (final v in [...seriesA, ...seriesB]) {
      if (v > maxValue) maxValue = v;
    }

    const labelHeight = 18.0;
    final valueHeight = showValues ? 14.0 : 0.0;
    final barMax = height - labelHeight - valueHeight;

    Widget bar(int v, Color c) {
      final h = maxValue == 0 ? 0.0 : (v / maxValue) * barMax;
      return Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (showValues)
            SizedBox(
              height: valueHeight,
              child: Text(
                '$v',
                style: GoogleFonts.montserrat(
                  fontSize: 9,
                  color: AppColors.subtitle,
                ),
              ),
            ),
          Container(
            width: barWidth,
            height: h,
            decoration: BoxDecoration(
              color: c,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(3)),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          children: [
            LegendDot(color: colorA, label: legendA),
            LegendDot(color: colorB, label: legendB),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          bar(seriesA[i], colorA),
                          const SizedBox(width: 2),
                          bar(seriesB[i], colorB),
                        ],
                      ),
                      SizedBox(
                        height: labelHeight,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Text(
                            labels[i],
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.montserrat(
                              fontSize: 10,
                              color: AppColors.subtitle,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}


// grafico de barras empilhada de status (concluídas / canceladas / sem combinação)

class StatusBar extends StatelessWidget {
  const StatusBar({super.key, required this.title, required this.status});

  final String title;
  final StatusCount status;

  @override
  Widget build(BuildContext context) {
    final total = status.total;

    Widget legend(Color color, String label, int value) => LegendDot(
          color: color,
          label:
              '$label: ${formatInt(value)} (${formatPct(total == 0 ? 0 : value / total)})',
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$title  ·  ${formatInt(total)}',
          style: GoogleFonts.montserrat(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 14,
            width: double.infinity,
            child: total == 0
                ? const ColoredBox(color: Color(0xFFE9ECF2))
                : Row(
                    children: [
                      if (status.completed > 0)
                        Expanded(
                          flex: status.completed,
                          child: const ColoredBox(color: AppColors.colorGreen),
                        ),
                      if (status.canceled > 0)
                        Expanded(
                          flex: status.canceled,
                          child: const ColoredBox(color: AppColors.colorRed),
                        ),
                      if (status.noMatch > 0)
                        Expanded(
                          flex: status.noMatch,
                          child: const ColoredBox(color: AppColors.colorYellow),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            legend(AppColors.colorGreen, 'Concluídas', status.completed),
            legend(AppColors.colorRed, 'Canceladas', status.canceled),
            legend(AppColors.colorYellow, 'Sem combinação', status.noMatch),
          ],
        ),
      ],
    );
  }
}

// Legenda

class LegendDot extends StatelessWidget {
  const LegendDot({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.montserrat(
            fontSize: 11,
            color: AppColors.subtitle,
          ),
        ),
      ],
    );
  }
}

class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1FB),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.colorPrimary),
          const SizedBox(width: 6),
          Text(
            text,
            style: GoogleFonts.montserrat(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.colorSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

