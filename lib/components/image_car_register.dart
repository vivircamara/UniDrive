import 'package:flutter/material.dart';

/// Imagem de asset com fallback se falhar ao carregar.
class ImageCarRegister extends StatelessWidget {
  const ImageCarRegister(
    this.src, {
    super.key,
    this.fit = BoxFit.cover,
    required this.fallback,
  });

  final String src;
  final BoxFit fit;

  // Widget mostrado quando a imagem falha ao carregar.
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      src,
      fit: fit,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
