import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';

class InputNumber extends StatelessWidget {
  const InputNumber({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 8,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  Widget _button(IconData icon, VoidCallback? onPressed) {
    return IconButton(
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 24, height: 24),
      icon: Icon(icon, size: 20),
      color: AppColors.text,
      onPressed: onPressed,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(Icons.remove, value > min ? () => onChanged(value - 1) : null),
        const SizedBox(width: 8),
        Text(
          '$value',
          style: GoogleFonts.montserrat(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
          ),
        ),
        const SizedBox(width: 8),
        _button(Icons.add, value < max ? () => onChanged(value + 1) : null),
      ],
    );
  }
}