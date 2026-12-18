import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/constants/app_constants.dart';
import '../widgets/app_button.dart';

class CommonPlaceholderScreen extends StatelessWidget {
  final String title;
  final String phaseDescription;
  final bool showBackButton;

  const CommonPlaceholderScreen({
    super.key,
    required this.title,
    required this.phaseDescription,
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: showBackButton
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
              )
            : null,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.space24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(AppConstants.space20),
                decoration: BoxDecoration(
                  color: AppConstants.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.construction,
                  size: 48,
                  color: AppConstants.primary,
                ),
              ),
              const SizedBox(height: AppConstants.space20),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.textDark,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.space8),
              Text(
                phaseDescription,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppConstants.textMuted,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.space24),
              AppButton(
                text: 'Kembali',
                width: 140,
                onPressed: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    context.go('/splash');
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
