import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Círculo com a inicial do nome do usuário.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.size = 130,
  });

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial =
        trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();

    return SizedBox(
      width: size,
      height: size,
      child: CircleAvatar(
        backgroundColor: AppColors.border,
        child: Text(
          initial,
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
