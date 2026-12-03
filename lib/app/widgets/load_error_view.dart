import 'package:flutter/material.dart';

import '../theme/midnight_teal.dart';

/// Consistent "couldn't load" state with a Retry button.
class LoadErrorView extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback onRetry;

  const LoadErrorView({
    super.key,
    this.title = "Couldn't load tasks",
    this.message = 'Check your connection and try again.',
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: MT.error),
            const SizedBox(height: 12),
            Text(
              title,
              style: MT.title.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: MT.caption.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: MT.champagne,
                foregroundColor: MT.bg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(MT.radiusButton),
                ),
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
