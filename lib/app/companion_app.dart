import 'package:flutter/material.dart';

import 'bot_controller.dart';
import 'home_screen.dart';
import 'theme.dart';

class CompanionApp extends StatelessWidget {
  final BotController controller;

  const CompanionApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final accent = buffyAccentFor(controller.bodyColor);
        return MaterialApp(
          title: controller.companionName,
          debugShowCheckedModeBanner: false,
          theme: buffyTheme(accent),
          home: HomeScreen(controller: controller),
          builder: (context, child) {
            // Keep text readable when the system font is very large.
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                textScaler: media.textScaler.clamp(
                  minScaleFactor: 0.9,
                  maxScaleFactor: 1.6,
                ),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
        );
      },
    );
  }
}
