import 'package:flutter/material.dart';
import 'package:unio_da_sorte/theme.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: AppSpacing.paddingXl,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.shield_outlined, size: 44, color: cs.primary),
              const SizedBox(height: AppSpacing.lg),
              Text('Carregando…', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: 220,
                child: LinearProgressIndicator(
                  backgroundColor: cs.surfaceContainerHighest,
                  color: cs.primary,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  minHeight: 6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
