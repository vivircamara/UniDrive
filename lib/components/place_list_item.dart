import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/ride_models.dart';
import '../theme/app_colors.dart';

/// Item da lista 
class PlaceListItem extends StatelessWidget {
  const PlaceListItem({super.key, required this.place, this.onTap});

  final PlaceItem place;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(
                Icons.location_on,
                size: 24,
                color: AppColors.colorPrimary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    style: GoogleFonts.montserrat(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: AppColors.text,
                    ),
                  ),
                  Text(
                    place.address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.montserrat(
                      fontSize: 11,
                      color: AppColors.subtitle,
                    ),
                  ),
                ],
              ),
            ),
            if (place.distance != null) ...[
              const SizedBox(width: 8),
              Text(
                place.distance!,
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}