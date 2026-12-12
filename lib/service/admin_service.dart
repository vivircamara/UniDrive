import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/supabase_config.dart';
import '../models/admin_models.dart';

// Lançada quando o usuário não tem perfil de administrador (HTTP 403).
class AdminAccessException implements Exception {
  const AdminAccessException();
}

// Acesso aos indicadores do painel do administrador.
class AdminService {
  const AdminService();

  // = true -> para testar o painel sem depender do Supabase (teste)
  static const bool useMockData = false;

  Future<DashboardData> fetchDashboard(DashboardFilter filter) async {

    //if para teste de dados ficticios no dashboard
    // if (useMockData) {
    //   await Future<void>.delayed(const Duration(milliseconds: 400));
    //    return DashboardData.demo();
    // }

  
    try {
      final start = filter.period.start;
      final end = filter.period.end;
      final result = await SupabaseConfig.client.rpc(
        'admin_dashboard',
        params: {
          'p_from': DateTime(start.year, start.month, start.day)
              .toUtc()
              .toIso8601String(),
          'p_to': DateTime(end.year, end.month, end.day, 23, 59, 59, 999)
              .toUtc()
              .toIso8601String(),
          'p_campus': filter.campus == 'Todos' ? null : filter.campus,
          'p_shift': filter.shift == 'Todos' ? null : filter.shift,
        },
      );

      final raw = result is List
          ? (result.isEmpty ? null : result.first)
          : result;
      if (raw is Map<String, dynamic>) return DashboardData.fromJson(raw);
      if (raw is Map) {
        return DashboardData.fromJson(Map<String, dynamic>.from(raw));
      }
      // Banco sem dados: o painel mostra zeros em vez de valores fictícios.
      return DashboardData.fromJson(const {});
    } on PostgrestException catch (error) {
      if (error.code == '42501' || error.code == 'PGRST301') {
        throw const AdminAccessException();
      }
      rethrow;
    }
  }
}