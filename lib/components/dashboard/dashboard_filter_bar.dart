import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/admin_models.dart';
import '../../theme/app_colors.dart';
import '../inputs/input_select.dart';
import '../inputs/input_search_where.dart';

// Filtros do dashboard: A cada mudança chama onChanged com o novo filtro.
class DashboardFilterBar extends StatelessWidget {
  const DashboardFilterBar({
    super.key,
    required this.filter,
    required this.onChanged,
  });

  final DashboardFilter filter;
  final ValueChanged<DashboardFilter> onChanged;

  Future<void> _pickRange(BuildContext context) async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: filter.period,
      helpText: 'Selecione o período',
    );
    if (range == null) return;
    onChanged(
      filter.copyWith(periodLabel: DashboardFilter.customLabel, period: range),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Atalhos de período
        Wrap(
          spacing: 8,
          children: [
            for (final label in DashboardFilter.presetDays.keys)
              ChoiceChip(
                label: Text(label),
                selected: filter.periodLabel == label,
                selectedColor: AppColors.colorPrimary,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.border),
                labelStyle: GoogleFonts.montserrat(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: filter.periodLabel == label
                      ? Colors.white
                      : AppColors.colorSecondary,
                ),
                showCheckmark: false,
                onSelected: (_) => onChanged(
                  DashboardFilter.preset(
                    label,
                    campus: filter.campus,
                    shift: filter.shift,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        InputSearchWhere.tile(
          icon: Icons.date_range,
          hint: '${formatDate(filter.period.start)}  -  '
              '${formatDate(filter.period.end)}',
          trailing: const Icon(Icons.expand_more, color: AppColors.text),
          onTap: () => _pickRange(context),
        ),
        const SizedBox(height: 12),

        // Campus e turno
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: InputSelect(
                hintText: 'Campus',
                value: filter.campus,
                items: DashboardFilter.campusOptions,
                onChanged: (v) {
                  if (v != null) onChanged(filter.copyWith(campus: v));
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InputSelect(
                hintText: 'Turno',
                value: filter.shift,
                items: DashboardFilter.shiftOptions,
                onChanged: (v) {
                  if (v != null) onChanged(filter.copyWith(shift: v));
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}