import 'package:flutter/material.dart';


//converte porcetagem
String formatPct(double v) =>
    '${(v * 100).toStringAsFixed(1).replaceAll('.', ',')}%';

//formatação
String formatInt(int v) => v
    .toString()
    .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

// fomatação de data
String formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';

// FILTROS
class DashboardFilter {
  const DashboardFilter({
    required this.periodLabel,
    required this.period,
    this.campus = 'Todos',
    this.shift = 'Todos',
  });

  // atalhos de período (dias)
  static const presetDays = {'7 dias': 7, '30 dias': 30, '90 dias': 90};
  static const customLabel = 'Personalizado';

  static const shiftOptions = ['Todos', 'Matutino', 'Vespertino', 'Noturno'];


  static const campusOptions = ['Todos', 'Ceilândia', 'Lago Norte'];

  final String periodLabel; 
  final DateTimeRange period;
  final String campus; 
  final String shift; 

  factory DashboardFilter.initial() => DashboardFilter.preset('30 dias');

  factory DashboardFilter.preset(
    String label, {
    String campus = 'Todos',
    String shift = 'Todos',
  }) {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day);
    final days = presetDays[label] ?? 30;
    return DashboardFilter(
      periodLabel: label,
      period: DateTimeRange(
        start: end.subtract(Duration(days: days - 1)),
        end: end,
      ),
      campus: campus,
      shift: shift,
    );
  }

  DashboardFilter copyWith({
    String? periodLabel,
    DateTimeRange? period,
    String? campus,
    String? shift,
  }) {
    return DashboardFilter(
      periodLabel: periodLabel ?? this.periodLabel,
      period: period ?? this.period,
      campus: campus ?? this.campus,
      shift: shift ?? this.shift,
    );
  }
}


// Dados do dashboard

// Contagem por status (usada para solicitações e para caronas).
class StatusCount {
  const StatusCount({
    required this.completed,
    required this.canceled,
    required this.noMatch,
  });

  final int completed; // concluídas
  final int canceled; // canceladas
  final int noMatch; // sem combinação (expiradas prosteriormente)

  int get total => completed + canceled + noMatch;
  double get cancelRate => total == 0 ? 0 : canceled / total;
  double get noMatchRate => total == 0 ? 0 : noMatch / total;
  double get completedRate => total == 0 ? 0 : completed / total;
}

// frequência de rota (origem > destino).
class RouteStat {
  const RouteStat({
    required this.origin,
    required this.destination,
    required this.requests,
    required this.rides,
  });

  final String origin;
  final String destination;
  final int requests; // solicitações 
  final int rides; // caronas oferecidas 

  String get label => '$origin > $destination';
  int get total => requests + rides;

  // Demanda menos oferta (positivo = falta oferta).
  int get gap => requests - rides;
}

// Solicitações e caronas por turno.
class ShiftStat {
  const ShiftStat({
    required this.label,
    required this.requests,
    required this.rides,
    required this.noMatch,
  });

  final String label; // Matutino, Vespertino, Noturno
  final int requests;
  final int rides;
  final int noMatch; // solicitações sem combinação

  double get noMatchRate => requests == 0 ? 0 : noMatch / requests;
}

// Solicitações e caronas por faixa de horário
class TimeBucket {
  const TimeBucket({
    required this.label,
    required this.requests,
    required this.rides,
  });

  final String label;
  final int requests;
  final int rides;
}

// Frequência por campus.
class CampusStat {
  const CampusStat({
    required this.campus,
    required this.requests,
    required this.rides,
    required this.canceledRequests,
  });

  final String campus;
  final int requests;
  final int rides;
  final int canceledRequests;

  double get cancelRate => requests == 0 ? 0 : canceledRequests / requests;
}

class DashboardData {
  const DashboardData({
    required this.requests,
    required this.rides,
    required this.routes,
    required this.shifts,
    required this.timeBuckets,
    required this.campuses,
 
  });


  final StatusCount requests;
  final StatusCount rides;
  final List<RouteStat> routes;
  final List<ShiftStat> shifts;
  final List<TimeBucket> timeBuckets;
  final List<CampusStat> campuses;


  // Cancelamentos (solicitações + caronas) sobre o total de ambas.
  double get cancellationRate {
    final total = requests.total + rides.total;
    return total == 0 ? 0 : (requests.canceled + rides.canceled) / total;
  }



  TimeBucket? get peakBucket => timeBuckets.isEmpty
      ? null
      : timeBuckets.reduce((a, b) => a.requests >= b.requests ? a : b);

  ShiftStat? get peakShift => shifts.isEmpty
      ? null
      : shifts.reduce((a, b) => a.requests >= b.requests ? a : b);


  // Dados fictícios para testar o painel 

  // factory DashboardData.demo() {
  //   return const DashboardData(
  //     requests: StatusCount(completed: 142, canceled: 28, noMatch: 35),
  //     rides: StatusCount(completed: 156, canceled: 19, noMatch: 12),
  //     routes: [
  //       RouteStat(origin: 'Ceilândia', destination: 'UnB Darcy', requests: 68, rides: 52),
  //       RouteStat(origin: 'Taguatinga', destination: 'UnB Darcy', requests: 54, rides: 61),
  //       RouteStat(origin: 'Samambaia', destination: 'UnB Ceilândia', requests: 39, rides: 24),
  //       RouteStat(origin: 'Recanto das Emas', destination: 'UnB Darcy', requests: 27, rides: 18),
  //       RouteStat(origin: 'Águas Claras', destination: 'UnB Darcy', requests: 17, rides: 21),
  //     ],
  //     shifts: [
  //       ShiftStat(label: 'Matutino', requests: 78, rides: 72, noMatch: 9),
  //       ShiftStat(label: 'Vespertino', requests: 52, rides: 49, noMatch: 10),
  //       ShiftStat(label: 'Noturno', requests: 75, rides: 55, noMatch: 16),
  //     ],
  //     timeBuckets: [
  //       TimeBucket(label: '06h', requests: 22, rides: 20),
  //       TimeBucket(label: '08h', requests: 34, rides: 31),
  //       TimeBucket(label: '10h', requests: 14, rides: 16),
  //       TimeBucket(label: '12h', requests: 18, rides: 17),
  //       TimeBucket(label: '14h', requests: 16, rides: 15),
  //       TimeBucket(label: '16h', requests: 21, rides: 19),
  //       TimeBucket(label: '18h', requests: 41, rides: 30),
  //       TimeBucket(label: '20h', requests: 26, rides: 18),
  //       TimeBucket(label: '22h', requests: 13, rides: 10),
  //     ],
  //     campuses: [
  //       CampusStat(campus: 'Ceilândia', requests: 96, rides: 74, canceledRequests: 11),
  //       CampusStat(campus: 'Darcy Ribeiro', requests: 109, rides: 113, canceledRequests: 17),
  //     ],

  //     reportsTotal: 6,
  //     complaintsTotal: 4,
  //   );
  // }

  // Constrói os indicadores a partir dos dados devolvidos
  factory DashboardData.fromJson(Map<String, dynamic> json) {
    int count(Object? value) => value is num ? value.toInt() : 0;
    List<dynamic> items(String key) =>
        json[key] is List ? json[key] as List<dynamic> : const [];

    StatusCount status(String key) {
      final raw = json[key];
      if (raw is! Map) return const StatusCount(completed: 0, canceled: 0, noMatch: 0);
      return StatusCount(
        completed: count(raw['completed']),
        canceled: count(raw['canceled']),
        noMatch: count(raw['no_match']),
      );
    }

    return DashboardData(
      requests: status('requests'),
      rides: status('rides'),
      routes: items('routes').whereType<Map>().map((r) => RouteStat(
            origin: r['origin']?.toString() ?? '',
            destination: r['destination']?.toString() ?? '',
            requests: count(r['requests']),
            rides: count(r['rides']),
          )).toList(),
      shifts: items('shifts').whereType<Map>().map((s) => ShiftStat(
            label: s['label']?.toString() ?? '',
            requests: count(s['requests']),
            rides: count(s['rides']),
            noMatch: count(s['no_match']),
          )).toList(),
      timeBuckets: items('time_buckets').whereType<Map>().map((b) => TimeBucket(
            label: b['label']?.toString() ?? '',
            requests: count(b['requests']),
            rides: count(b['rides']),
          )).toList(),
      campuses: items('campuses').whereType<Map>().map((c) => CampusStat(
            campus: c['campus']?.toString() ?? '',
            requests: count(c['requests']),
            rides: count(c['rides']),
            canceledRequests: count(c['canceled_requests']),
          )).toList(),
      
    );
  }
}