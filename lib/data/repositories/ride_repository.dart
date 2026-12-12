import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';
import '../../models/ride_models.dart';
import '../models/ride.dart';

//acesso às caronas e solicitações 
class RideRepository {
  const RideRepository();

  SupabaseClient get _client => SupabaseConfig.client;

  String get _currentUserId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw StateError('É preciso estar autenticado para criar uma carona.');
    }
    return id;
  }

  // Id do usuário autenticado, ou `null` quando não há sessão
  String? get currentUserId => _client.auth.currentUser?.id;

  // true quando a oferta foi criada pelo próprio usuário autenticado
  bool isOwnOffer(Ride ride) =>
      ride.kind == 'offer' && ride.userId == currentUserId;

  // cria uma solicitação de carona e devolve o id gerado pelo banco.
  Future<String> createRequest({
    required String origin,
    required String destination,
    double? originLat,
    double? originLng,
    double? destinationLat,
    double? destinationLng,
    required int seats,
    required double price,
    DateTime? departsAt,
  }) async {
    final duplicate = await hasDuplicateRequest(
      origin: origin,
      destination: destination,
      departsAt: departsAt,
    );
    if (duplicate) {
      throw StateError('Você já solicitou esta carona.');
    }
    return _insert(
      Ride(
        userId: _currentUserId,
        kind: 'request',
        origin: origin,
        destination: destination,
        originLat: originLat,
        originLng: originLng,
        destinationLat: destinationLat,
        destinationLng: destinationLng,
        seats: seats,
        price: price,
        departsAt: departsAt,
      ),
    );
  }

  //b usca caronas disponíveis (ofertas) que correspondam +ou- a origem e destino. 
  //Usado pela tela "Selecionar Endereço".
  Future<List<Ride>> searchAvailableMatches(
    String origin,
    String destination,
  ) async {
    final terms = <String>{
      _cleanTerm(origin), // limpa os caracteres especiais
      _cleanTerm(destination),
    }..removeWhere((t) => t.isEmpty);

    if (terms.isEmpty) return listAvailable();

    final filter = terms
        .map((t) => 'origin.ilike.*$t*,destination.ilike.*$t*')
        .join(',');

    final userId = currentUserId;
    final query = _client
        .from('rides')
        .select()
        .eq('kind', 'offer')
        .eq('status', 'open')
        .isFilter('archived_at', null)
        .or(filter);
    final rows = userId == null
        ? await query.order('created_at', ascending: false).limit(20)
        : await query
            .neq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(20);
    return _dedupeRides(
      rows
          .map(Ride.fromMap)
          .where(_isNotExpired)
          .where((ride) => !isOwnOffer(ride))
          .toList(),
    );
  }

  // remove caracteres especiais
  String _cleanTerm(String value) =>
      value.replaceAll(RegExp(r'[,()*%\\]'), ' ').trim().toLowerCase();

  //cria uma  carona (motorista)
  Future<String> createOffer({
    required String origin,
    required String destination,
    double? originLat,
    double? originLng,
    double? destinationLat,
    double? destinationLng,
    required int seats,
    required double price,
    DateTime? departsAt,
  }) {
    return _insert(
      Ride(
        userId: _currentUserId,
        kind: 'offer',
        origin: origin,
        destination: destination,
        originLat: originLat,
        originLng: originLng,
        destinationLat: destinationLat,
        destinationLng: destinationLng,
        seats: seats,
        price: price,
        departsAt: departsAt,
      ),
    );
  }

  Future<String> _insert(Ride ride) async {
    final rows = await _client
        .from('rides')
        .insert(ride.toMap())
        .select('id')
        .single();
    return rows['id'] as String;  }

  Future<List<Ride>> listMyRides({int limit = 100}) async {
    final rows = await _client
        .from('rides')
        .select()
        .eq('user_id', _currentUserId)
        .isFilter('archived_at', null)
        .order('created_at', ascending: false)
        .limit(limit);
    return _dedupeRides(rows.map(Ride.fromMap).toList());
  }

  Future<String> getRequesterName(String userId) async {
    try {
      final result = await _client.rpc('get_profile_name', params: {'p_user_id': userId});
      if (result is String && result.trim().isNotEmpty) return result.trim();
    } catch (_) {}
    return 'Passageiro UniDrive';
  }

  // notificar o motorista quando alguém solicita sua carona
  Future<List<Ride>> listIncomingRequestsForDriver({int limit = 50}) async {
    final rows = await _client
        .from('rides')
        .select()
        .eq('kind', 'request')
        .eq('driver_id', _currentUserId)
        .inFilter('status', ['matched', 'open'])
        .isFilter('archived_at', null)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(Ride.fromMap).toList();
  }

  // Viagens solicitadas no descubra
  Future<List<Ride>> listOpenRequestsFromOthers({int limit = 50}) async {
    final userId = currentUserId;
    final query = _client.from('rides').select().eq('kind', 'request').eq('status', 'open').isFilter('archived_at', null);
    final rows = userId == null
        ? await query.order('created_at', ascending: false).limit(limit)
        : await query.neq('user_id', userId).order('created_at', ascending: false).limit(limit);
    return _dedupeRides(
      rows.map(Ride.fromMap).where(_isNotExpired).toList(),
    );
  }

  // ofertas com vagas restantes.
  Future<List<Ride>> listAvailableOffersWithSeats({int limit = 20}) async {
    final rides = await listAvailable(limit: limit);
    final result = <Ride>[];
    for (final ride in rides) {
      final accepted = await countAcceptedForOffer(ride);
      if (ride.seats - accepted > 0) result.add(ride);
    }
    return result;
  }

  // Aceita solicitações abertas da mesma rota (ordem FIFO) até lotar vagas.
  // Retorna quantas solicitações foram aceitas. é a oferta recém-criada pelo motorista: cada solicitação aceita fica vinculada a ela, e o banco garante a capacidade.
  Future<int> acceptMatchingRequests({
    required Ride target,
    required int availableSeats,
    String? offerId,
  }) async {
    if (currentUserId == null) {
      throw StateError('É preciso estar autenticado.');
    }
    dynamic query = _client.from('rides').select().eq('kind', 'request').eq('status', 'open').eq('origin', target.origin).eq('destination', target.destination).neq('user_id', _currentUserId).isFilter('archived_at', null).order('created_at', ascending: true);
    if (target.departsAt != null) {
      query = query.eq('departs_at', Ride.toDbTimestamp(target.departsAt)!);
    }
    final rows = await query;
    final requests = rows.map(Ride.fromMap).toList();

    int remaining = availableSeats.toInt();
    int acceptedCount = 0;
    for (final req in requests) {
      if (remaining <= 0) break;
      if (req.id == null) continue;
      final int reqSeats = req.seats.toInt();
      if (reqSeats > remaining) continue; // mantém ordem sem "furar" capacidade
      final List<dynamic> updated;
      try {
        updated = await _client.from('rides')
            .update({
              'status': 'matched',
              'driver_id': _currentUserId,
              'offer_id': ?offerId,
            })
            .eq('id', req.id!)
            .eq('status', 'open')
            .select('id');
      } on PostgrestException catch (e) {
        // retorno quase falte vagas
        if (e.code == 'P0001') break;
        rethrow;
      }
      
      if (updated.isEmpty) continue;
      remaining = remaining - reqSeats;
      acceptedCount = acceptedCount + 1;
    }
    return acceptedCount;
  }

  Future<Ride?> getById(String id) async {
    final row = await _client
        .from('rides')
        .select()
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Ride.fromMap(row);
  }

  
  // Ofertas expiradas
 
  Future<List<Ride>> listAvailable({int limit = 20}) async {
    final userId = currentUserId;
    final query = _client.from('rides').select()
        .eq('kind', 'offer')
        .eq('status', 'open')
        .isFilter('archived_at', null);
    final rows = userId == null
        ? await query.order('created_at', ascending: false).limit(limit)
        : await query
            .neq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(limit);
    return _dedupeRides(
      rows.map(Ride.fromMap).where(_isNotExpired)
          .where((ride) => !isOwnOffer(ride))
          .toList(),
    );
  }

  // remove duplicatas visuais
  List<Ride> _dedupeRides(List<Ride> rides) {
    final seen = <String>{};
    final out = <Ride>[];
    for (final ride in rides) {
      final dep = ride.departsAt == null
          ? 'null'
          : ride.departsAt!.toUtc().millisecondsSinceEpoch.toString();
      final key = [
        ride.kind,
        ride.userId,
        ride.driverId ?? '',
        ride.origin.trim().toLowerCase(),
        ride.destination.trim().toLowerCase(),
        dep,
        ride.seats.toString(),
        ride.price.toStringAsFixed(2),
        ride.status,
      ].join('|');
      if (seen.add(key)) out.add(ride);
    }
    return out;
  }

  bool _isNotExpired(Ride ride) =>
      ride.departsAt == null || ride.departsAt!.isAfter(DateTime.now());

  Future<void> cancel(String id) async {
    await _client
        .from('rides')
        .update({'status': 'canceled'})
        .eq('id', id)
        .eq('user_id', _currentUserId);
  }

  // Reagenda uma carona oferecida pelo próprio usuário: atualiza a data/hora, sem criar uma carona nova.
  Future<void> rescheduleOffer({
    required Ride offer,
    required DateTime departsAt,
  }) async {
    final id = offer.id;
    if (id == null || offer.kind != 'offer') {
      throw StateError('Não foi possível reagendar esta carona.');
    }
    // As solicitações dos passageiros guardam a data da carona e só podem ser alteradas por eles
    final accepted = await countAcceptedForOffer(offer);
    if (accepted > 0) {
      throw StateError(
        'Esta carona já tem passageiros confirmados e não pode ser reagendada.',
      );
    }

    final updated = await _client
        .from('rides')
        .update({'departs_at': Ride.toDbTimestamp(departsAt)})
        .eq('id', id)
        .eq('user_id', _currentUserId)
        .eq('kind', 'offer')
        .select('id');
    if (updated.isEmpty) {
      throw StateError('Não foi possível reagendar esta carona.');
    }
  }

  Future<void> complete(String id) async {
    await _client
        .from('rides')
        .update({'status': 'completed'})
        .eq('id', id)
        .eq('user_id', _currentUserId);
  }

  // impede de solicitar a mesma carona mais de uma vez
  Future<bool> hasDuplicateRequest({
    required String origin,
    required String destination,
    DateTime? departsAt,
    String? driverId,
  }) async {
    var query = _client.from('rides').select('id').eq('user_id', _currentUserId).eq('kind', 'request').eq('origin', origin).eq('destination', destination).inFilter('status', ['open', 'matched']);
    if (driverId != null) {
      query = query.eq('driver_id', driverId);
    }
    if (departsAt != null) {
      query = query.eq('departs_at', Ride.toDbTimestamp(departsAt)!);
    }
    final rows = await query.limit(1);
    return rows.isNotEmpty;
  }

  // Conta quantos passageiros já aceitaram a oferta.
  Future<int> countAcceptedForOffer(Ride offer) async {
    try {
      final result = await _client.rpc('count_offer_passengers', params: {
        'p_driver_id': offer.userId,
        'p_origin': offer.origin,
        'p_destination': offer.destination,
        'p_departs_at': Ride.toDbTimestamp(offer.departsAt),
      });
      if (result is num) return result.toInt();
      return int.tryParse('$result') ?? 0;
    } catch (_) {
      // resolve a quebra de fluxo
      var query = _client.from('rides').select('seats')
          .eq('kind', 'request')
          .eq('driver_id', offer.userId)
          .eq('origin', offer.origin)
          .eq('destination', offer.destination)
          .inFilter('status', ['matched', 'completed']);
      if (offer.departsAt != null) {
        query = query.eq('departs_at', Ride.toDbTimestamp(offer.departsAt)!);
      }
      final rows = await query;
      var total = 0;
      for (final row in rows) {
        total += ((row['seats'] as num?)?.toInt() ?? 1);
      }
      return total;
    }
  }

  // Solicita uma carona existente e vincula a ela a solicitação do passageiro.
  Future<void> requestExistingOffer({
    required Ride offer,
    required int passengers,
  }) async {
    if (isOwnOffer(offer)) {
      throw StateError('Você não pode solicitar a própria carona.');
    }
    final duplicate = await hasDuplicateRequest(
      origin: offer.origin,
      destination: offer.destination,
      departsAt: offer.departsAt,
      driverId: offer.userId,
    );
    if (duplicate) {
      throw StateError('Você já solicitou esta carona.');
    }

    final accepted = await countAcceptedForOffer(offer);
    final remaining = offer.seats - accepted;
    if (passengers > remaining) {
      throw StateError(
        remaining <= 0
            ? 'Esta carona não possui vagas disponíveis.'
            : 'Esta carona possui apenas $remaining vaga(s) disponível(is).',
      );
    }

    try {
      await _client.from('rides').insert({
        'user_id': _currentUserId,
        'kind': 'request',
        'origin': offer.origin,
        'destination': offer.destination,
        'origin_lat': offer.originLat,
        'origin_lng': offer.originLng,
        'destination_lat': offer.destinationLat,
        'destination_lng': offer.destinationLng,
        'seats': passengers,
        'price_cents': (offer.price * 100).round(),
        'status': 'matched',
        'departs_at': Ride.toDbTimestamp(offer.departsAt),
        'driver_id': offer.userId,
        'offer_id': offer.id,
      });
    } on PostgrestException catch (e) {
      // se a oferta foi preenchida por outro passageiro, o banco retorna P0001 (violação de capacidade)
      if (e.code == 'P0001') throw StateError(e.message);
      rethrow;
    }
  }

  // Arquiva a carona (marca archived_at). nao aparece nas listagens, mas  mantem no historico
  Future<void> archive(String id) async {
    await _client
        .from('rides')
        .update({'archived_at': DateTime.now().toUtc().toIso8601String()}) 
        .eq('id', id)
        .eq('user_id', _currentUserId);
  }

  // consulta detalhes do motorista de uma carona 
  Future<DriverDetails> getDriverDetails(String driverId) async {
    final data = await _client.rpc(
      'get_driver_details',
      params: {'p_driver_id': driverId},
    );
    return DriverDetails.fromJson(Map<String, dynamic>.from(data as Map));
  }
}
