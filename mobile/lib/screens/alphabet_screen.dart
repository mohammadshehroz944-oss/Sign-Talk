// Keep the SDK Material import compatible with Flutter 3.38+ installations.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../ui/components.dart';

class AlphabetScreen extends StatelessWidget {
  const AlphabetScreen({super.key});
  static final letters = [
    ...List.generate(19, (i) => String.fromCharCode(65 + i)),
    'Space',
    ...List.generate(7, (i) => String.fromCharCode(84 + i)),
  ];
  @override
  Widget build(BuildContext context) => PageBody(
    child: CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(
          child: PageHeading('Sign Alphabet', subtitle: 'ASL A–Z Reference'),
        ),
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.crossAxisExtent >= 300 ? 4 : 3;
            return SliverGrid.builder(
              itemCount: letters.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.79,
              ),
              itemBuilder: (context, index) {
                final letter = letters[index];
                return SignCard(
                  padding: const EdgeInsets.all(6),
                  borderColor: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.7),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(
                        letter == 'Space'
                            ? 'SPACE gesture reference'
                            : 'Sign $letter',
                      ),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset('assets/letters/$letter.png'),
                          ),
                          if (letter == 'Space')
                            const Padding(
                              padding: EdgeInsets.only(top: 16),
                              child: Text(
                                'Use this trained sign to separate words. Hold steadily, then move to the next sign.',
                              ),
                            ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: letter == 'Space'
                              ? Container(
                                  color: SignColors.purple.withValues(
                                    alpha: 0.12,
                                  ),
                                  child: const Center(
                                    child: Icon(
                                      Icons.space_bar_rounded,
                                      color: SignColors.purple,
                                      size: 30,
                                    ),
                                  ),
                                )
                              : Image.asset(
                                  'assets/letters/$letter.png',
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      FittedBox(
                        child: Text(
                          letter,
                          style: TextStyle(
                            fontSize: letter == 'Space' ? 12 : 16,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    ),
  );
}
