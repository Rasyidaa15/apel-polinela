import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';

class LoadingView extends StatelessWidget {
  final String? message;

  const LoadingView({
    super.key,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            height: 36,
            width: 36,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(AppConstants.primary),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: AppConstants.space16),
            Text(
              message!,
              style: const TextStyle(
                fontSize: 13,
                color: AppConstants.textMuted,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
