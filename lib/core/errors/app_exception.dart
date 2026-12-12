
// isso aqui é apenas para mostrar o erro de forma mais interativa
class AppException implements Exception {
  const AppException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}
