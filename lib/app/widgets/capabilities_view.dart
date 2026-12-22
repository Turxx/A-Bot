import 'package:flutter/material.dart';

import '../bot_controller.dart';
import '../theme.dart';

/// One ability: a title, an icon and example phrases.
class _Ability {
  final IconData icon;
  final String title;
  final List<String> phrases;

  const _Ability(this.icon, this.title, this.phrases);
}

const List<_Ability> _abilities = [
  _Ability(Icons.notifications_active_outlined, 'Reminders', [
    'remind me to go to the ground at 8 am',
    'remind me in 20 minutes to stretch',
  ]),
  _Ability(Icons.checklist_rounded, 'List', [
    'add milk to my list',
    'mark milk as done',
  ]),
  _Ability(Icons.alarm, 'Alarms', [
    'set an alarm for 10 am',
    'wake me up at 6:30 am',
  ]),
  _Ability(Icons.call_outlined, 'Calls', [
    'call Anna',
    'call mom',
  ]),
  _Ability(Icons.sms_outlined, 'Messages', [
    'message Anna saying I am late',
    'text Anna on WhatsApp saying hi',
  ]),
  _Ability(Icons.apps_rounded, 'Apps', [
    'open WhatsApp',
    'open Instagram',
  ]),
  _Ability(Icons.play_circle_outline, 'Media', [
    'play despacito',
    'search cats on YouTube',
  ]),
];

/// "What Buffy can do": a grid of cards. Tapping an example fills the Chat
/// box without sending it.
class CapabilitiesView extends StatelessWidget {
  final BotController controller;
  final VoidCallback onOpenChat;

  const CapabilitiesView({
    super.key,
    required this.controller,
    required this.onOpenChat,
  });

  void _useExample(BuildContext context, String phrase) {
    controller.setDraft(phrase);
    onOpenChat();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('What Buffy can do'),
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 720
                ? 3
                : constraints.maxWidth >= 520
                    ? 3
                    : 2;
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(
                  BuffySpace.md, BuffySpace.sm, BuffySpace.md, BuffySpace.xl),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: 232,
              ),
              itemCount: _abilities.length,
              itemBuilder: (context, i) => _AbilityCard(
                ability: _abilities[i],
                onPhrase: (p) => _useExample(context, p),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AbilityCard extends StatelessWidget {
  final _Ability ability;
  final ValueChanged<String> onPhrase;

  const _AbilityCard({required this.ability, required this.onPhrase});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final radius = BorderRadius.circular(24);
    return Material(
      color: BuffyColors.surface,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(ability.icon, size: 22, color: accent),
            ),
            const SizedBox(height: 10),
            Text(ability.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final phrase in ability.phrases)
                    Expanded(
                      child: InkWell(
                        onTap: () => onPhrase(phrase),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '\u201c$phrase\u201d',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.25,
                                    color: BuffyColors.secondary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const Icon(Icons.north_west,
                                  size: 13, color: BuffyColors.secondary),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
