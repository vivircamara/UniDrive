// criação do usuário vinculado ao users do Supabase.
class Profile {
  const Profile({
    required this.id,
    this.displayName,
    this.email,
    this.registration,
    this.shift,
    this.gender,
    this.birthDate,
    this.campus,
    this.neighborhood,
    this.phone,
    this.countryCode = '+55',
    this.role = 'student', // comparação necessaria para apresentar as metricas necessarias
    this.createdAt,
  });

  final String id;
  final String? displayName;
  final String? email;
  final String? registration;
  final String? shift;
  final String? gender;
  final DateTime? birthDate;
  final String? campus;
  final String? neighborhood;
  final String? phone;
  final String countryCode;
  final String role;
  final DateTime? createdAt;
//deixar em ingles para facilitar a identificação na criação automatica do supabase
  bool get isAdmin => role.trim().toLowerCase() == 'admin';

  factory Profile.fromMap(Map<String, dynamic> map) {
    return Profile(
      id: map['id'] as String,
      displayName: map['display_name'] as String?,
      email: map['email'] as String?,
      registration: map['registration'] as String?,
      shift: map['shift'] as String?,
      gender: map['gender'] as String?,
      birthDate: map['birth_date'] == null
          ? null
          : DateTime.tryParse(map['birth_date'] as String),
      campus: map['campus'] as String?,
      neighborhood: map['neighborhood'] as String?,
      phone: map['phone'] as String?,
      countryCode: (map['country_code'] as String?) ?? '+55',
      role: (map['role'] as String?) ?? 'student',
      createdAt: map['created_at'] == null
          ? null
          : DateTime.tryParse(map['created_at'] as String),
    );
  }

  // para INSERT. `id` e `created_at` vem do auth
  Map<String, dynamic> toInsertMap() => {
        'id': id,
        'display_name': displayName,
        'email': email,
        'registration': registration,
        'shift': shift,
        'gender': gender,
        'birth_date': birthDate?.toIso8601String(),
        'campus': campus,
        'neighborhood': neighborhood,
        'phone': phone,
        'country_code': countryCode,
      };

  // para UPDATE. `id`, `role` e `created_at` (não podem ser alterados)
  Map<String, dynamic> toUpdateMap() => {
        'display_name': displayName,
        'email': email,
        'registration': registration,
        'shift': shift,
        'gender': gender,
        'birth_date': birthDate?.toIso8601String(),
        'campus': campus,
        'neighborhood': neighborhood,
        'phone': phone,
        'country_code': countryCode,
      };

  Profile copyWith({
    String? displayName,
    String? email,
    String? registration,
    String? shift,
    String? gender,
    DateTime? birthDate,
    String? campus,
    String? neighborhood,
    String? phone,
    String? countryCode,
  }) {
    return Profile(
      id: id,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      registration: registration ?? this.registration,
      shift: shift ?? this.shift,
      gender: gender ?? this.gender,
      birthDate: birthDate ?? this.birthDate,
      campus: campus ?? this.campus,
      neighborhood: neighborhood ?? this.neighborhood,
      phone: phone ?? this.phone,
      countryCode: countryCode ?? this.countryCode,
      role: role,
      createdAt: createdAt,
    );
  }
}
