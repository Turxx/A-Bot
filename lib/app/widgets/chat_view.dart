import 'package:flutter/material.dart';

import '../../services/speech.dart';
import '../bot_controller.dart';
import '../theme.dart';
import 'buffy_mascot.dart';
import 'chat_extras.dart';

class ChatView extends StatefulWidget {
  final BotController controller;

  const ChatView({super.key, required this.controller});

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final FocusNode _focus = FocusNode();
  final SpeechService _speech = SpeechService();

  bool _listening = false;
  String _partial = '';
  String? _seenDraft;

  BotController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.addListener(_onControllerChange);
    _input.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    if (_listening) {
      // Never leave the wake word paused after the screen closes.
      c.bridge.setAppListening(false);
    }
    c.removeListener(_onControllerChange);
    _input.removeListener(_onInputChanged);
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onControllerChange() {
    final draft = c.draftCommand;
    if (draft != null && draft != _seenDraft) {
      _seenDraft = draft;
      _input.text = draft;
      _input.selection =
          TextSelection.collapsed(offset: _input.text.length);
      c.clearDraft();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  void _scrollToEnd() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: BuffyMotion.of(context, BuffyMotion.normal),
      curve: Curves.easeOut,
    );
  }

  Future<void> _send([String? preset]) async {
    final text = preset ?? _input.text;
    if (text.trim().isEmpty) return;
    _input.clear();
    _focus.unfocus();
    await c.submit(text);
  }

  Future<void> _startListening() async {
    if (_listening) return;
    // Stop the wake word while the app records, so the mic is free.
    await c.bridge.setAppListening(true);
    final ok = await _speech.start(onPartial: (words) {
      if (!mounted) return;
      setState(() => _partial = words);
      _input.text = words;
      _input.selection =
          TextSelection.collapsed(offset: _input.text.length);
    });
    if (!ok) {
      await c.bridge.setAppListening(false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Speech recognition is not available. Check the microphone permission, or type your command.'),
      ));
      return;
    }
    setState(() {
      _listening = true;
      _partial = '';
    });
  }

  Future<void> _stopListening() async {
    if (!_listening) return;
    await _speech.stop();
    await c.bridge.setAppListening(false);
    if (!mounted) return;
    setState(() => _listening = false);
    final words = _input.text.trim();
    if (words.isNotEmpty) {
      await _send(words);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final pending = c.pending;
          final empty = c.messages.isEmpty;
          return Column(
            children: [
              _header(context),
              Expanded(
                child: empty
                    ? _EmptyChat(
                        bodyColor: Color(c.bodyColor),
                        showMascot: c.mascotVisible,
                        onPick: (phrase) {
                          _input.text = phrase;
                          _input.selection = TextSelection.collapsed(
                              offset: phrase.length);
                          _focus.requestFocus();
                        },
                      )
                    : ListView.builder(
                        controller: _scroll,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(
                            BuffySpace.md, BuffySpace.sm, BuffySpace.md, 12),
                        itemCount: c.messages.length,
                        itemBuilder: (context, i) => _Bubble(
                          message: c.messages[i],
                          bodyColor: Color(c.bodyColor),
                        ),
                      ),
              ),
              if (c.isWorking) const _ThinkingLine(),
              if (c.reaction != null) ReactionBubble(text: c.reaction!),
              if (c.incoming != null) IncomingCard(controller: c),
              if (c.askingInApp) AskBanner(controller: c, onSpeak: _startListening),
              if (pending != null) _PendingCard(controller: c),
              _inputBar(context),
            ],
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          BuffySpace.md, BuffySpace.sm, BuffySpace.md, BuffySpace.xs),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: c.mascotVisible
                ? BuffyMascot(size: 30, bodyColor: accent)
                : Icon(Icons.visibility_off_outlined,
                    size: 18, color: accent.withValues(alpha: 0.7)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.companionName,
                    style: Theme.of(context).textTheme.titleLarge),
                Row(
                  children: [
                    Icon(Icons.lock_outline,
                        size: 12, color: BuffyColors.secondary),
                    const SizedBox(width: 4),
                    Text(
                      c.cloudAiEnabled ? 'Cloud AI on' : 'Private mode',
                      style: const TextStyle(
                          fontSize: 12, color: BuffyColors.secondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _inputBar(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(
          BuffySpace.md, BuffySpace.xs, BuffySpace.md, BuffySpace.sm),
      child: Column(
        children: [
          if (_listening)
            Padding(
              padding: const EdgeInsets.only(bottom: BuffySpace.sm),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      _partial.isEmpty
                          ? 'Listening\u2026 release to send'
                          : '\u201c$_partial\u201d',
                      style: const TextStyle(
                          color: BuffyColors.secondary, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  focusNode: _focus,
                  textInputAction: TextInputAction.send,
                  minLines: 1,
                  maxLines: 4,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(
                    hintText: 'Ask Buffy\u2026',
                  ),
                ),
              ),
              const SizedBox(width: BuffySpace.sm),
              if (_input.text.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: IconButton.filled(
                    tooltip: 'Send',
                    onPressed: () => _send(),
                    style: IconButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor:
                          Theme.of(context).colorScheme.onPrimary,
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.arrow_upward, size: 20),
                  ),
                ),
              const SizedBox(width: BuffySpace.sm),
              GestureDetector(
                onLongPressStart: (_) => _startListening(),
                onLongPressEnd: (_) => _stopListening(),
                onLongPressCancel: _stopListening,
                onTap: _listening ? _stopListening : _startListening,
                child: AnimatedContainer(
                  duration: BuffyMotion.of(context, BuffyMotion.fast),
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _listening
                        ? accent
                        : accent.withValues(alpha: 0.16),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.5),
                      width: 1.2,
                    ),
                  ),
                  child: Icon(
                    _listening ? Icons.stop : Icons.mic,
                    size: 26,
                    color: _listening
                        ? Theme.of(context).colorScheme.onPrimary
                        : accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              _listening ? 'Tap the mic to stop' : 'Hold the mic to talk',
              style: const TextStyle(fontSize: 11, color: BuffyColors.secondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  final Color bodyColor;
  final bool showMascot;
  final ValueChanged<String> onPick;

  const _EmptyChat({
    required this.bodyColor,
    required this.showMascot,
    required this.onPick,
  });

  static const _suggestions = [
    'remind me to go to the ground at 8 am',
    'add milk to my list',
    'set an alarm for 10 am',
    'call Anna',
    'message Anna saying I am late',
    'open WhatsApp',
  ];

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
          BuffySpace.lg, BuffySpace.md, BuffySpace.lg, BuffySpace.md),
      children: [
        if (showMascot)
          Center(
            child: Container(
              width: 148,
              height: 148,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accent.withValues(alpha: 0.22),
                    Colors.transparent,
                  ],
                ),
              ),
              child: BuffyMascot(size: 88, bodyColor: bodyColor),
            ),
          ),
        const SizedBox(height: BuffySpace.md),
        const Text('Say what you need',
            style: BuffyType.heroName, textAlign: TextAlign.center),
        const SizedBox(height: BuffySpace.sm),
        const Text(
          'Buffy runs your words on this phone. Try one of these:',
          style: BuffyType.description,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: BuffySpace.lg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final phrase in _suggestions)
              ActionChip(
                label: Text(phrase),
                labelStyle: const TextStyle(
                    fontSize: 13, color: BuffyColors.text),
                backgroundColor: BuffyColors.surface,
                side: const BorderSide(color: BuffyColors.divider),
                onPressed: () => onPick(phrase),
              ),
          ],
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  final Color bodyColor;

  const _Bubble({required this.message, this.bodyColor = BuffyColors.body});

  @override
  Widget build(BuildContext context) {
    final bot = message.fromBot;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = Theme.of(context).colorScheme.onPrimary;
    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.78,
      ),
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bot ? BuffyColors.surface : accent,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(bot ? 6 : 20),
          bottomRight: Radius.circular(bot ? 20 : 6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            message.text,
            style: TextStyle(
              color: bot ? BuffyColors.text : onAccent,
              fontSize: 15,
              height: 1.35,
            ),
          ),
          if (message.note != null) ...[
            const SizedBox(height: 4),
            Text(
              message.note!,
              style: TextStyle(
                color: bot
                    ? BuffyColors.secondary
                    : onAccent.withValues(alpha: 0.75),
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );

    if (!bot) {
      return Align(alignment: Alignment.centerRight, child: bubble);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 6, bottom: 4),
          child: BuffyMascot(size: 24, bodyColor: bodyColor),
        ),
        Flexible(child: bubble),
      ],
    );
  }
}

class _ThinkingLine extends StatelessWidget {
  const _ThinkingLine();

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(BuffySpace.lg, 0, BuffySpace.lg, 6),
      child: Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: accent,
            ),
          ),
          const SizedBox(width: 8),
          const Text('Buffy is working\u2026',
              style: TextStyle(fontSize: 12, color: BuffyColors.secondary)),
        ],
      ),
    );
  }
}

class _PendingCard extends StatelessWidget {
  final BotController controller;

  const _PendingCard({required this.controller});

  @override
  Widget build(BuildContext context) {
    final pending = controller.pending!;
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.fromLTRB(
          BuffySpace.md, 0, BuffySpace.md, BuffySpace.sm),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BuffyColors.surfaceRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.help_outline, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(pending.question,
                    style: const TextStyle(fontSize: 14, height: 1.35)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: controller.confirmNo,
                child: const Text('No'),
              ),
              const SizedBox(width: 4),
              FilledButton(
                onPressed: controller.confirmYes,
                child: const Text('Yes'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
