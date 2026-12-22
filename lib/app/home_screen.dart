import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import 'bot_controller.dart';
import 'theme.dart';
import 'widgets/buffy_mascot.dart';
import 'widgets/chat_view.dart';
import 'widgets/log_view.dart';
import 'widgets/tasks_view.dart';
import 'widgets/you_view.dart';

class HomeScreen extends StatefulWidget {
  final BotController controller;

  const HomeScreen({super.key, required this.controller});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tab = 0;

  BotController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.addListener(_onControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => c.onAppResumed());
  }

  @override
  void dispose() {
    c.removeListener(_onControllerChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  IncomingMessage? _seenIncoming;

  /// The wake word and new messages open the Chat tab, where they are shown.
  void _onControllerChanged() {
    if (!mounted) return;
    if (c.incoming == null) _seenIncoming = null;
    final freshMessage =
        c.incoming != null && !identical(c.incoming, _seenIncoming);
    if (freshMessage) _seenIncoming = c.incoming;
    if ((c.askingInApp || freshMessage) && _tab != 0) {
      setState(() => _tab = 0);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      c.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final locked = c.appLockEnabled && !c.unlocked;
        return Scaffold(
          body: locked
              ? SafeArea(child: _LockGate(onUnlocked: c.markUnlocked))
              : IndexedStack(
                  index: _tab,
                  children: [
                    ChatView(controller: c),
                    TasksView(controller: c),
                    LogView(controller: c),
                    YouView(
                      controller: c,
                      onOpenChat: () => setState(() => _tab = 0),
                    ),
                  ],
                ),
          bottomNavigationBar: locked ? null : _navBar(context),
        );
      },
    );
  }

  Widget _navBar(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: BuffyColors.surface,
        border: Border(top: BorderSide(color: BuffyColors.divider, width: 0.7)),
      ),
      child: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'Chat',
            ),
            NavigationDestination(
              icon: Icon(Icons.checklist_outlined),
              selectedIcon: Icon(Icons.checklist),
              label: 'List',
            ),
            NavigationDestination(
              icon: Icon(Icons.timeline_outlined),
              selectedIcon: Icon(Icons.timeline),
              label: 'Log',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'You',
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for fingerprint or PIN, then unlocks the app.
class _LockGate extends StatefulWidget {
  final VoidCallback onUnlocked;

  const _LockGate({required this.onUnlocked});

  @override
  State<_LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<_LockGate> {
  String? _error;
  bool _busy = false;

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = LocalAuthentication();
    try {
      final ok = await auth.authenticate(localizedReason: 'Unlock Buffy');
      if (ok) {
        widget.onUnlocked();
        return;
      }
      setState(() => _error = 'Not unlocked.');
    } on LocalAuthException catch (e) {
      setState(() => _error =
          e.code == LocalAuthExceptionCode.noBiometricHardware
              ? 'No fingerprint or screen lock is set on this phone.'
              : 'Unlock failed. Try again.');
    } catch (_) {
      setState(() => _error = 'Unlock failed. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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
              width: 160,
              height: 160,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [accent.withValues(alpha: 0.22), Colors.transparent],
                ),
              ),
              child: BuffyMascot(size: 92, bodyColor: accent),
            ),
            const SizedBox(height: BuffySpace.md),
            const Text('Buffy is locked', style: BuffyType.heroName),
            const SizedBox(height: BuffySpace.sm),
            const Text(
              'Your list, reminders and log are private.',
              style: BuffyType.description,
              textAlign: TextAlign.center,
            ),
            if (_error != null) ...[
              const SizedBox(height: BuffySpace.md),
              Text(
                _error!,
                style: const TextStyle(color: BuffyColors.danger, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: BuffySpace.lg),
            FilledButton.icon(
              onPressed: _busy ? null : _unlock,
              icon: const Icon(Icons.fingerprint),
              label: const Text('Unlock'),
            ),
          ],
        ),
      ),
    );
  }
}
