import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'buffy_mascot.dart';

/// A screen title with an optional line under it.
class BuffyPageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const BuffyPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          BuffySpace.md, BuffySpace.md, BuffySpace.md, BuffySpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: Theme.of(context).textTheme.headlineMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: BuffySpace.xs),
                  Text(subtitle!,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: BuffySpace.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Small upper-case label above a group of cards.
class BuffySectionLabel extends StatelessWidget {
  final String text;

  const BuffySectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          BuffySpace.md, BuffySpace.lg, BuffySpace.md, BuffySpace.sm),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: BuffyColors.secondary,
              letterSpacing: 0.8,
            ),
      ),
    );
  }
}

/// A rounded surface that holds settings or a list.
class BuffyCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const BuffyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(BuffySpace.md),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: BuffySpace.md),
      child: Material(
        color: BuffyColors.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// One line inside a card: icon, title, description and a trailing control.
class BuffyRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? description;
  final Widget? trailing;
  final VoidCallback? onTap;

  const BuffyRow({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: BuffySpace.md, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: BuffySpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  if (description != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      description!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: BuffySpace.sm),
              trailing!,
            ] else if (onTap != null)
              const Icon(Icons.chevron_right,
                  size: 20, color: BuffyColors.secondary),
          ],
        ),
      ),
    );
  }
}

/// A small glass badge with an icon and a label.
class BuffyPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const BuffyPill({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Material(
      color: BuffyColors.surfaceRaised,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: BuffyColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A designed empty state with the mascot.
class BuffyEmptyState extends StatelessWidget {
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const BuffyEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(BuffySpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 148,
              height: 148,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [accent.withValues(alpha: 0.22), Colors.transparent],
                ),
              ),
              child: BuffyMascot(size: 88, bodyColor: accent),
            ),
            const SizedBox(height: BuffySpace.md),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: BuffySpace.sm),
            Text(
              message,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: BuffySpace.lg),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// The mascot, with a slow bob and a blink. It stops when the system asks
/// for reduced motion.
class AnimatedBuffy extends StatefulWidget {
  final double size;
  final Color bodyColor;
  final bool animate;

  const AnimatedBuffy({
    super.key,
    required this.size,
    required this.bodyColor,
    this.animate = true,
  });

  @override
  State<AnimatedBuffy> createState() => _AnimatedBuffyState();
}

class _AnimatedBuffyState extends State<AnimatedBuffy>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  Timer? _blinkTimer;
  bool _blink = false;

  @override
  void initState() {
    super.initState();
    _bob.repeat(reverse: true);
    _scheduleBlink();
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    _blinkTimer = Timer(const Duration(milliseconds: 2600), () {
      if (!mounted) return;
      setState(() => _blink = true);
      Future<void>.delayed(const Duration(milliseconds: 140), () {
        if (!mounted) return;
        setState(() => _blink = false);
        _scheduleBlink();
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (BuffyMotion.reduced(context) || !widget.animate) {
      _bob.stop();
      _bob.value = 0.5;
      _blinkTimer?.cancel();
      _blink = false;
    } else if (!_bob.isAnimating) {
      _bob.repeat(reverse: true);
      _scheduleBlink();
    }
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _bob,
      builder: (context, child) {
        final offset = (Curves.easeInOut.transform(_bob.value) - 0.5) * 8;
        return Transform.translate(offset: Offset(0, offset), child: child);
      },
      child: BuffyMascot(
        size: widget.size,
        bodyColor: widget.bodyColor,
        blink: _blink,
      ),
    );
  }
}

/// A soft accent halo, used behind the mascot.
class BuffyGlow extends StatelessWidget {
  final Widget child;
  final double size;
  final Color color;

  const BuffyGlow({
    super.key,
    required this.child,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: 0.30),
            color.withValues(alpha: 0.08),
            Colors.transparent,
          ],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: child,
    );
  }
}

/// A labelled switch with a short description.
class BuffySwitchRow extends StatelessWidget {
  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? extra;

  const BuffySwitchRow({
    super.key,
    required this.title,
    required this.description,
    required this.value,
    this.onChanged,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          BuffySpace.md, 12, BuffySpace.md, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(description,
                    style: Theme.of(context).textTheme.bodySmall),
                if (extra != null) ...[
                  const SizedBox(height: BuffySpace.sm),
                  extra!,
                ],
              ],
            ),
          ),
          const SizedBox(width: BuffySpace.md),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// A small dialog with one text field. It owns its controller, so the
/// controller lives until the dialog has fully closed.
class BuffyTextDialog extends StatefulWidget {
  final String title;
  final String? label;
  final String? hint;
  final String? helper;
  final String initial;
  final String confirmLabel;

  const BuffyTextDialog({
    super.key,
    required this.title,
    this.label,
    this.hint,
    this.helper,
    this.initial = '',
    this.confirmLabel = 'Save',
  });

  @override
  State<BuffyTextDialog> createState() => _BuffyTextDialogState();
}

class _BuffyTextDialogState extends State<BuffyTextDialog> {
  late final TextEditingController _input =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _done() => Navigator.of(context).pop(_input.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _input,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
            ),
            onSubmitted: (_) => _done(),
          ),
          if (widget.helper != null) ...[
            const SizedBox(height: BuffySpace.sm),
            Text(
              widget.helper!,
              style: const TextStyle(
                  fontSize: 12, color: BuffyColors.secondary),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _done,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Fills a text field's place with a quiet prompt line.
class BuffyDivider extends StatelessWidget {
  const BuffyDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: BuffySpace.md),
      child: Divider(height: 1),
    );
  }
}
