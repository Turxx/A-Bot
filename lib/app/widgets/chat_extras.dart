import 'package:flutter/material.dart';

import '../bot_controller.dart';
import '../theme.dart';
import 'buffy_mascot.dart';

/// Shown when the wake word was heard inside the app.
class AskBanner extends StatelessWidget {
  final BotController controller;
  final VoidCallback onSpeak;

  const AskBanner({
    super.key,
    required this.controller,
    required this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.fromLTRB(
          BuffySpace.md, 0, BuffySpace.md, BuffySpace.sm),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BuffyColors.surfaceRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BuffyMascot(size: 32, bodyColor: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('What do you want?',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Say your command, or tap the mic.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: controller.dismissAsk,
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          const SizedBox(height: BuffySpace.sm),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: onSpeak,
              icon: const Icon(Icons.mic, size: 18),
              label: const Text('Speak'),
            ),
          ),
        ],
      ),
    );
  }
}

/// A new message from WhatsApp or Instagram, with a reply shortcut.
class IncomingCard extends StatelessWidget {
  final BotController controller;

  const IncomingCard({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final msg = controller.incoming;
    if (msg == null) return const SizedBox.shrink();
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.fromLTRB(
          BuffySpace.md, 0, BuffySpace.md, BuffySpace.sm),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BuffyColors.surfaceRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.sms_outlined, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'New on ${msg.app}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: BuffyColors.secondary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss',
                visualDensity: VisualDensity.compact,
                onPressed: controller.dismissIncoming,
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
          Text(msg.sender,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            msg.text,
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: BuffySpace.sm),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: controller.replyToIncoming,
              icon: const Icon(Icons.reply, size: 18),
              label: const Text('Reply'),
            ),
          ),
        ],
      ),
    );
  }
}

/// A short in-app reply from the mascot, like "Okay, bye!".
class ReactionBubble extends StatelessWidget {
  final String text;

  const ReactionBubble({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          BuffySpace.md, 0, BuffySpace.md, BuffySpace.sm),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: BuffyColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Text(text,
                style: const TextStyle(
                    fontSize: 14, color: BuffyColors.text)),
          ),
        ],
      ),
    );
  }
}
