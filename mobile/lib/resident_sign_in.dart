import 'package:flutter/material.dart';

import 'resident_app_bar.dart';
import 'resident_preview.dart';
import 'resident_theme.dart';
import 'sample_catalog.dart';

class ResidentSignIn extends StatelessWidget {
  const ResidentSignIn({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(PadaroSpace.xl),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const ResidentBrandMark(),
                      const SizedBox(width: PadaroSpace.md),
                      Expanded(
                        child: Text(
                          'PaDaro',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: PadaroSpace.xl),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(residentCardRadius),
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 2, child: _photo(catalog[0])),
                          const SizedBox(width: PadaroSpace.xs),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: _photo(catalog[1])),
                                const SizedBox(height: PadaroSpace.xs),
                                Expanded(child: _photo(catalog[3])),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: PadaroSpace.xl),
                  Text(
                    'Bukidnon · Philippines',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: PadaroSpace.sm),
                  Text('Rent equipment', style: text.displaySmall),
                  const SizedBox(height: PadaroSpace.md),
                  Text(
                    'Try browsing equipment and requesting rental dates with a sample account.',
                    style: text.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: PadaroSpace.xl),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ResidentPreview(),
                      ),
                    ),
                    label: const Text('Enter sample preview'),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    iconAlignment: IconAlignment.end,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _photo(SampleTool tool) =>
      Image.asset(tool.image!, fit: BoxFit.cover, excludeFromSemantics: true);
}
