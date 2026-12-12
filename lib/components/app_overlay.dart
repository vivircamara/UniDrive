import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';


class AppOverlay extends StatelessWidget {
  const AppOverlay({
    super.key,
    this.title,
    this.titleWeight = FontWeight.w700,
    this.child,
    this.contentPadding = const EdgeInsets.fromLTRB(16, 16, 16, 0),
    this.buttons = const [],
  });

  final String? title;
  final FontWeight titleWeight;

  /// Conteúdo do painel (rola se for maior que a tela).
  final Widget? child;
  final EdgeInsetsGeometry contentPadding;

  /// Botões exibidos no rodapé do painel.
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.9;

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: AppColors.colorWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _topBar(context),
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  title!,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.montserrat(
                    fontSize: 20,
                    fontWeight: titleWeight,
                    color: AppColors.text,
                  ),
                ),
              ),
            const Divider(height: 1, thickness: 1, color: AppColors.border),
            if (child != null)
              Flexible(
                child: SingleChildScrollView(
                  padding: contentPadding,
                  child: child,
                ),
              ),
            if (buttons.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < buttons.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      buttons[i],
                    ],
                  ],
                ),
              )
            else
              const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Stack(
        children: [
          Center(
            child: Container(
              width: 134,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              icon: const Icon(Icons.close, size: 20, color: Colors.black87),
              onPressed: () => Navigator.maybePop(context),
            ),
          ),
        ],
      ),
    );
  }
}
