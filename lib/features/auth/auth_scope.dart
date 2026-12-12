import 'package:flutter/widgets.dart';

import 'auth_controller.dart';

/// Disponibiliza o [AuthController] para toda a árvore de widgets.
///
/// Como não há pacote de state management no projeto, usamos um
/// [InheritedNotifier]: os descendentes são reconstruídos automaticamente
/// sempre que o controlador chama `notifyListeners()`.
class AuthScope extends InheritedNotifier<AuthController> {
  const AuthScope({
    super.key,
    required AuthController controller,
    required super.child,
  }) : super(notifier: controller);

  static AuthController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AuthScope>();
    final controller = scope?.notifier;
    if (controller == null) {
      throw StateError(
        'AuthScope não encontrado. Envolva o app com AuthScope no main.dart.',
      );
    }
    return controller;
  }

  /// Versão que não reconstrói o widget quando o estado muda.
  static AuthController read(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<AuthScope>();
    final controller = (element?.widget as AuthScope?)?.notifier;
    if (controller == null) {
      throw StateError(
        'AuthScope não encontrado. Envolva o app com AuthScope no main.dart.',
      );
    }
    return controller;
  }
}
