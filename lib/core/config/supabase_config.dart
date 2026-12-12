import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// inicialização e acesso ao cliente Supabase.
class SupabaseConfig {
  SupabaseConfig._();

  static bool _initialized = false;
  static Future<void> initialize({
    FlutterAuthClientOptions? authOptions,
  }) async {
    if (_initialized) return;

    await dotenv.load(fileName: '.env');
//chama o .env com as variáveis de ambiente
    final url = dotenv.env['SUPABASE_URL'];
    final key = dotenv.env['SUPABASE_PUBLISHABLE_KEY'];

    if (url == null || url.isEmpty || key == null || key.isEmpty) {
      throw StateError(
        'Configure SUPABASE_URL e SUPABASE_PUBLISHABLE_KEY no .env.',
      );
    }

    await Supabase.initialize(
      url: url,
      publishableKey: key,
      authOptions: authOptions ?? const FlutterAuthClientOptions(),
    );
    _initialized = true;
  }

  // client usado por repository.
  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError(
        'SupabaseConfig.initialize() precisa ser chamado antes de usar o cliente.',
      );
    }
    return Supabase.instance.client;
  }

  // lançamento de teste que consulta a tabela `teste_conexao`.
  //volta uma exceção se a chave estiver errada ou se o serviço estiver fora ou se a tabela/RLS não permitir a leitura anônima
  static Future<void> testConnection() async {
    await client.from('teste_conexao').select().limit(1);
  }
}
