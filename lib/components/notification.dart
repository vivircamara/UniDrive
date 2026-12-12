import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../components/button/wide_button.dart';

// Ação (botão) de uma notificação. O diálogo fecha sozinho antes de chamar onpressed
class NotificationAction {
  const NotificationAction({
    required this.label,
    this.color,
    this.onPressed,
    this.outlined = false,
  });

  final String label;
  final Color? color; 
  final VoidCallback? onPressed;
  final bool outlined;
}

class NotificationDialog extends StatelessWidget {
  const NotificationDialog({
    super.key,
    required this.title,
    this.message,
    this.icon,
    this.iconColor = AppColors.colorPrimary,
    this.actions = const [],
  });

  final String title;
  final String? message;


  final IconData? icon;
  final Color iconColor;
  final List<NotificationAction> actions;

  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    String? message,
    IconData? icon,
    Color iconColor = AppColors.colorPrimary,
    List<NotificationAction> actions = const [],
    bool barrierDismissible = false,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (_) => NotificationDialog(
        title: title,
        message: message,
        icon: icon,
        iconColor: iconColor,
        actions: actions,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            
           if (icon != null)
              Container(
                width: 68,
                height: 68,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: iconColor, width: 3),
                ),
                child: Icon(icon, size: 36, color: iconColor),
              ),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.montserrat(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  color: AppColors.subtitle,
                ),
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 20),
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _buildAction(context, actions[i]),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAction(BuildContext context, NotificationAction a) {
    final color = a.color ?? AppColors.colorPrimary;
    void onTap() {
      Navigator.of(context).pop();
      a.onPressed?.call();
    }

    if (a.outlined) {
      return SizedBox(
        width: double.infinity,
        height: 48,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: color),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(
            a.label,
            style: GoogleFonts.montserrat(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return WideButton(
      label: a.label,
      color: color,
      centered: true,
      height: 48,
      fontWeight: FontWeight.w600,
      onPressed: onTap,
    );
  }
}