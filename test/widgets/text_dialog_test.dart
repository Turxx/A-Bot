import 'package:companion/app/theme.dart';
import 'package:companion/app/widgets/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('text dialog closes without a disposed controller error',
      (tester) async {
    String? saved;
    await tester.pumpWidget(MaterialApp(
      theme: buffyTheme(buffyAccents.first),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              saved = await showDialog<String>(
                context: context,
                builder: (_) => const BuffyTextDialog(
                  title: 'Companion name',
                  hint: 'Buffy',
                  initial: 'Gutzz',
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(BuffyTextDialog), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(saved, 'Gutzz');
    expect(find.byType(BuffyTextDialog), findsNothing);
  });
}
