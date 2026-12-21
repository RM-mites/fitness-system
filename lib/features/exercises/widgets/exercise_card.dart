import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

import '../exercise_styles.dart';
import '../models/exercise.dart';

/// Network image with a clean placeholder when there is no image / it fails.
class ExerciseImage extends StatelessWidget {
  final String? url;
  final double? width;
  final double? height;
  final double radius;

  const ExerciseImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.radius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: AppColors.of(context).surfaceAlt,
      alignment: Alignment.center,
      child: Icon(Icons.fitness_center, color: AppColors.of(context).muted),
    );

    // Decode the picture at the size it is shown (saves memory in the list).
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final cacheWidth = (width != null && width!.isFinite)
        ? (width! * dpr).round()
        : null;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: (url == null || url!.trim().isEmpty)
          ? placeholder
          : Image.network(
              url!.trim(),
              width: width,
              height: height,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              cacheWidth: cacheWidth,
              errorBuilder: (_, _, _) => placeholder,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : placeholder,
            ),
    );
  }
}

class ExerciseCard extends StatelessWidget {
  final Exercise exercise;
  final bool isFavorite;
  final VoidCallback onTap;

  /// If null, the heart button is hidden (used for the alternatives list).
  final VoidCallback? onFavorite;

  const ExerciseCard({
    super.key,
    required this.exercise,
    required this.onTap,
    this.isFavorite = false,
    this.onFavorite,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.of(context).surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.of(context).border),
          ),
          child: Row(
            children: [
              ExerciseImage(url: exercise.imageUrl, width: 64, height: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exercise.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.of(context).text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      exercise.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.of(context).muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (onFavorite != null)
                IconButton(
                  tooltip: isFavorite ? 'Remove favorite' : 'Add favorite',
                  onPressed: onFavorite,
                  icon: Icon(
                    isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: isFavorite ? kExFav : AppColors.of(context).muted,
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(
                    Icons.chevron_right,
                    color: AppColors.of(context).muted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
