import 'package:flutter/material.dart';

import '../bot_controller.dart';
import '../theme.dart';
import 'buffy_mascot.dart';
import 'capabilities_view.dart';
import 'ui.dart';

/// The "You" page: mascot hero, appearance, wake and hide words, on-screen
/// switches, privacy and the way to the capabilities screen.
class YouView extends StatefulWidget {
  final BotController controller;
  final VoidCallback onOpenChat;

  const YouView({
    super.key,
    required this.controller,
    required this.onOpenChat,
  });

  @override
  State<YouView> createState() => _YouViewState();
}

class _YouViewState extends State<YouView> {
  static const double _collapsedHeight = 64;
  static const double _expandedHeight = 312;

  BotController get c => widget.controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final accent = Theme.of(context).colorScheme.primary;
        final reduced = BuffyMotion.reduced(context);
        return SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _HeroDelegate(
                  minExtent: _collapsedHeight,
                  maxExtent: _expandedHeight,
                  name: c.companionName,
                  callWord: c.showWord,
                  accent: accent,
                  visible: c.mascotVisible,
                  animate: !reduced,
                  onEdit: () => _editName(context),
                  onPrivate: () => _showPrivacy(context),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: BuffySpace.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const BuffySectionLabel('Appearance'),
                      _appearance(context, accent),
                      const BuffySectionLabel('Wake and hide words'),
                      _words(
                        context,
                        title: 'Call words',
                        description:
                            'Say one of these to bring Buffy on your screen.',
                        words: c.showWords,
                        onAdd: c.addShowWord,
                        onRemove: c.removeShowWord,
                      ),
                      const SizedBox(height: BuffySpace.sm),
                      _words(
                        context,
                        title: 'Hide words',
                        description:
                            'Say one of these to hide Buffy until you call her.',
                        words: c.hideWords,
                        onAdd: c.addHideWord,
                        onRemove: c.removeHideWord,
                      ),
                      const BuffySectionLabel('On screen'),
                      _onScreen(context),
                      const BuffySectionLabel('Messages'),
                      _messages(context),
                      const BuffySectionLabel('Privacy'),
                      _privacy(context),
                      const BuffySectionLabel('What Buffy can do'),
                      BuffyCard(
                        padding: EdgeInsets.zero,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CapabilitiesView(
                              controller: c,
                              onOpenChat: widget.onOpenChat,
                            ),
                          ),
                        ),
                        child: const BuffyRow(
                          icon: Icons.auto_awesome_outlined,
                          title: 'What Buffy can do',
                          description:
                              'Reminders, lists, alarms, calls, messages, apps and media.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------ appearance

  Widget _appearance(BuildContext context, Color accent) {
    return BuffyCard(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Text('Body colour',
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Text(
                  buffyAccentFor(c.bodyColor).name,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: buffyAccents.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 76,
            ),
            itemBuilder: (context, i) {
              final option = buffyAccents[i];
              final selected = c.bodyColor == option.color.toARGB32();
              return Semantics(
                label: '${option.name} colour',
                selected: selected,
                button: true,
                child: InkWell(
                  onTap: () => c.setBodyColor(option.color.toARGB32()),
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: BuffyMotion.of(context, BuffyMotion.fast),
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: option.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? BuffyColors.text
                                : Colors.transparent,
                            width: 2.5,
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: option.color.withValues(alpha: 0.45),
                                    blurRadius: 12,
                                  ),
                                ]
                              : null,
                        ),
                        child: selected
                            ? Icon(Icons.check,
                                size: 22, color: option.onColor)
                            : null,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        option.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w400,
                          color: selected
                              ? BuffyColors.text
                              : BuffyColors.secondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- words

  Widget _words(
    BuildContext context, {
    required String title,
    required String description,
    required List<String> words,
    required Future<void> Function(String) onAdd,
    required Future<void> Function(String) onRemove,
  }) {
    final accent = Theme.of(context).colorScheme.primary;
    return BuffyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(description, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final word in words)
                InputChip(
                  label: Text(word),
                  onDeleted: () => onRemove(word),
                  deleteButtonTooltipMessage: 'Remove $word',
                  deleteIcon: const Icon(Icons.close, size: 16),
                  deleteIconColor: BuffyColors.secondary,
                  avatar: Icon(Icons.graphic_eq, size: 15, color: accent),
                  labelStyle: const TextStyle(
                    fontSize: 14,
                    color: BuffyColors.text,
                  ),
                  backgroundColor: BuffyColors.surfaceRaised,
                  side: const BorderSide(color: BuffyColors.divider),
                  visualDensity: VisualDensity.standard,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                ),
              ActionChip(
                avatar: Icon(Icons.add, size: 17, color: accent),
                label: const Text('Add'),
                labelStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
                backgroundColor: accent.withValues(alpha: 0.14),
                side: BorderSide(color: accent.withValues(alpha: 0.35)),
                onPressed: () => _promptWord(context, title, onAdd),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _promptWord(
    BuildContext context,
    String title,
    Future<void> Function(String) onAdd,
  ) async {
    final word = await showDialog<String>(
      context: context,
      builder: (_) => BuffyTextDialog(
        title: 'Add a word',
        label: title == 'Call words' ? 'Call word' : 'Hide word',
        hint: title == 'Call words' ? 'hey buffy' : 'boom',
        confirmLabel: 'Add',
      ),
    );
    if (word != null && word.trim().isNotEmpty) {
      await onAdd(word);
    }
  }

  // ------------------------------------------------------------- on screen

  Widget _onScreen(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BuffyCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              BuffySwitchRow(
                title: 'Show ${c.companionName}',
                description:
                    'Buffy stands where you put her. Tap to talk, drag to move, double tap to open the app.',
                value: c.overlayEnabled,
                onChanged: (v) => c.setOverlay(v),
                extra: c.overlayEnabled
                    ? null
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton(
                          onPressed: () => c.setOverlay(true),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: accent,
                            side: BorderSide(color: accent.withValues(alpha: 0.5)),
                            minimumSize: const Size(48, 40),
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Allow'),
                        ),
                      ),
              ),
              const BuffyDivider(),
              BuffySwitchRow(
                title: 'Listen for call word',
                description:
                    'Listening works only while the screen is on. Say one of your call words.',
                value: c.wakeWordEnabled,
                onChanged: (v) => c.setWakeWord(v),
                extra: c.wakeWordEnabled
                    ? null
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton(
                          onPressed: () => c.setWakeWord(true),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: accent,
                            side: BorderSide(color: accent.withValues(alpha: 0.5)),
                            minimumSize: const Size(48, 40),
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Allow'),
                        ),
                      ),
              ),
              if (!c.contactsGranted) ...[
                const BuffyDivider(),
                BuffyRow(
                  icon: Icons.contacts_outlined,
                  title: 'Calls and messages',
                  description:
                      'Allow contacts and phone once to call and message by name.',
                  trailing: OutlinedButton(
                    onPressed: c.ensureContactsAccess,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accent,
                      side: BorderSide(color: accent.withValues(alpha: 0.5)),
                      minimumSize: const Size(48, 40),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Allow'),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (c.settingsNotice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                BuffySpace.md, BuffySpace.sm, BuffySpace.md, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline,
                    size: 16, color: BuffyColors.warning),
                const SizedBox(width: BuffySpace.sm),
                Expanded(
                  child: Text(
                    c.settingsNotice!,
                    style: const TextStyle(
                        color: BuffyColors.warning, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // -------------------------------------------------------------- messages

  Widget _messages(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BuffyCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              BuffyRow(
                icon: c.notificationAccess
                    ? Icons.mark_email_read_outlined
                    : Icons.notifications_off_outlined,
                title: 'Message access',
                description: c.notificationAccess
                    ? 'Buffy can read new WhatsApp and Instagram messages.'
                    : 'Allow notification access so Buffy can read new messages.',
                trailing: c.notificationAccess
                    ? null
                    : OutlinedButton(
                        onPressed: c.allowNotifications,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: accent,
                          side: BorderSide(
                              color: accent.withValues(alpha: 0.5)),
                          minimumSize: const Size(48, 40),
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('Allow'),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: BuffySpace.sm),
        _words(
          context,
          title: 'Watched contacts',
          description:
              'Buffy asks what to reply only for these people. Nothing is sent without your yes.',
          words: c.watchedContacts,
          onAdd: c.addWatchedContact,
          onRemove: c.removeWatchedContact,
        ),
      ],
    );
  }

  // --------------------------------------------------------------- privacy

  Widget _privacy(BuildContext context) {
    return BuffyCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          BuffySwitchRow(
            title: 'App lock',
            description: 'Fingerprint or PIN before your list, log and settings.',
            value: c.appLockEnabled,
            onChanged: (v) => c.setAppLock(v),
          ),
          const BuffyDivider(),
          BuffyRow(
            icon: Icons.lock_outline,
            title: 'Private mode',
            description: c.cloudAiEnabled ? 'Cloud AI is on.' : 'Everything stays on this phone.',
            trailing: const Icon(Icons.chevron_right,
                size: 20, color: BuffyColors.secondary),
            onTap: () => _showPrivacy(context),
          ),
        ],
      ),
    );
  }

  void _showPrivacy(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              BuffySpace.lg, 0, BuffySpace.lg, BuffySpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BuffyGlow(
                    size: 64,
                    color: accent,
                    child: BuffyMascot(size: 38, bodyColor: accent),
                  ),
                  const SizedBox(width: BuffySpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Private mode', style: BuffyType.heroName),
                        const SizedBox(height: 2),
                        Text(
                          c.cloudAiEnabled
                              ? 'Cloud AI is switched on.'
                              : 'Cloud AI is off.',
                          style: BuffyType.description,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: BuffySpace.lg),
              const _PrivacyLine(
                icon: Icons.phone_android,
                text:
                    'Your commands are read on this phone. Nothing is sent to a model.',
              ),
              const _PrivacyLine(
                icon: Icons.lock_outline,
                text:
                    'Your list, reminders and log sit in an encrypted database on this phone.',
              ),
              const _PrivacyLine(
                icon: Icons.block,
                text:
                    'Buffy never automates banking or payment apps, and never reads one-time codes.',
              ),
              const _PrivacyLine(
                icon: Icons.mic_none,
                text:
                    'The microphone listens only for your call words, and only while you switch it on.',
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ name

  Future<void> _editName(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => BuffyTextDialog(
        title: 'Companion name',
        hint: 'Buffy',
        initial: c.companionName,
        helper: 'Shown in the app, the bubble and the notification.',
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await c.setCompanionName(name);
    }
  }
}

/// The collapsing hero: big mascot and name when open, a compact bar when
/// the page scrolls.
class _HeroDelegate extends SliverPersistentHeaderDelegate {
  @override
  final double minExtent;

  @override
  final double maxExtent;
  final String name;
  final String callWord;
  final Color accent;
  final bool visible;
  final bool animate;
  final VoidCallback onEdit;
  final VoidCallback onPrivate;

  const _HeroDelegate({
    required this.minExtent,
    required this.maxExtent,
    required this.name,
    required this.callWord,
    required this.accent,
    required this.visible,
    required this.animate,
    required this.onEdit,
    required this.onPrivate,
  });

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      _buildHeader(context, shrinkOffset);

  @override
  bool shouldRebuild(covariant _HeroDelegate oldDelegate) =>
      oldDelegate.name != name ||
      oldDelegate.callWord != callWord ||
      oldDelegate.accent != accent ||
      oldDelegate.visible != visible ||
      oldDelegate.animate != animate;

  Widget _buildHeader(BuildContext context, double shrinkOffset) {
    final range = maxExtent - minExtent;
    final t = (shrinkOffset / range).clamp(0.0, 1.0);
    final expandedOpacity = (1 - t * 2.2).clamp(0.0, 1.0);
    final collapsedOpacity = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
    final mascotSize = 124 - (124 - 40) * t;

    return Material(
      color: Color.lerp(BuffyColors.bg, BuffyColors.surface, t),
      elevation: 0,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Expanded content.
          Opacity(
            opacity: expandedOpacity,
            child: IgnorePointer(
              ignoring: expandedOpacity < 0.5,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  BuffyGlow(
                    size: 168,
                    color: accent,
                    child: visible
                        ? AnimatedBuffy(
                            size: mascotSize,
                            bodyColor: accent,
                            animate: animate,
                          )
                        : Icon(
                            Icons.visibility_off_outlined,
                            size: 34,
                            color: accent.withValues(alpha: 0.7),
                          ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: BuffyType.heroName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit name',
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined,
                            size: 20, color: BuffyColors.secondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  if (visible)
                    BuffyPill(
                      icon: Icons.lock_outline,
                      label: 'Private mode',
                      onTap: onPrivate,
                    )
                  else
                    Text(
                      'Say "$callWord" to bring her back.',
                      style: const TextStyle(
                          fontSize: 12, color: BuffyColors.secondary),
                    ),
                ],
              ),
            ),
          ),
          // Compact bar, shown after the hero collapses.
          Opacity(
            opacity: collapsedOpacity,
            child: IgnorePointer(
              ignoring: collapsedOpacity < 0.5,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: BuffySpace.md),
                  child: Row(
                    children: [
                      if (visible)
                        BuffyMascot(
                          size: 40,
                          bodyColor: accent,
                          blink: false,
                        )
                      else
                        Icon(
                          Icons.visibility_off_outlined,
                          size: 26,
                          color: accent.withValues(alpha: 0.7),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          name,
                          style: Theme.of(context).textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit name',
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 20),
                      ),
                      const SizedBox(width: 4),
                      BuffyPill(
                        icon: Icons.lock_outline,
                        label: 'Private',
                        onTap: onPrivate,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

}

class _PrivacyLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _PrivacyLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: BuffySpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: BuffyColors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
