import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';
import '../models/vehicle.dart';

// Acesso a tabela veiculos
class VehicleRepository {
  const VehicleRepository();

  SupabaseClient get _client => SupabaseConfig.client;

// Retorna o id autenticado
  String get currentUserId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw StateError('É preciso estar autenticado para gerenciar veículos.');
    }
    return id;
  }

  String get _currentUserId => currentUserId;
//verifica se tem veiculo cadastrado
  Future<bool> hasVehicle() async {
    final rows = await _client.from('vehicles').select('id').eq('user_id', _currentUserId).limit(1);
    return rows.isNotEmpty;
  }

  Future<List<Vehicle>> listMine() async {
    final rows = await _client.from('vehicles').select().eq('user_id', _currentUserId).order('created_at', ascending: false);
    return rows.map(Vehicle.fromMap).toList();
  }

  /// retorna veículo cadastradp ou null quando ainda não há
  Future<Vehicle?> findByCurrentUser() async {
    final vehicles = await listMine();
    return vehicles.isEmpty ? null : vehicles.first;
  }

  // uma placa por ursuário
  Future<void> save(Vehicle vehicle) async {
    await _client.from('vehicles').upsert(
          vehicle.toMap(),
          onConflict: 'user_id,plate',
        );
  }
}
