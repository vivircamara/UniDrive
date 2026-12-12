import '../data/repositories/vehicle_repository.dart';

// Consulta real ao Supabase para saber se o usuário tem veículo cadastrado.
class VehicleService {
  const VehicleService({this.repository});

  final VehicleRepository? repository;

  Future<bool> hasRegisteredVehicle() async {
    try {
      return await (repository ?? const VehicleRepository()).hasVehicle();
    } catch (_) {
      // Sem sessão/RLS negada: trata como "sem veículo" para mostrar o aviso.
      return false;
    }
  }
}
