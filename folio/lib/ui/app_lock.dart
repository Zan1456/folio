import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:folio/models/settings.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';
import 'app_lock.i18n.dart';

/// Keeps track of the unlocked session for the fingerprint lock.
///
/// A successful authentication unlocks everything protected by the current
/// [AppLockMode] until the app spends [SettingsProvider.appLockTimeout]
/// seconds in the background.
class AppLockController extends ChangeNotifier {
  AppLockController._();
  static final AppLockController instance = AppLockController._();

  final LocalAuthentication _auth = LocalAuthentication();

  bool _unlocked = false;
  bool _authenticating = false;
  DateTime? _lastAuthEnd;
  DateTime? _backgroundedAt;
  bool? _supported;

  bool get unlocked => _unlocked;

  Future<bool> isSupported() async {
    try {
      return _supported ??= await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// Shows the system authentication dialog (biometrics, or the screen lock
  /// as a fallback). Unlocks the session on success.
  Future<bool> authenticate([String? reason]) async {
    if (_authenticating) return false;
    _authenticating = true;
    bool ok = false;
    try {
      ok = await _auth.authenticate(
        localizedReason: reason ?? "unlock_reason".i18n,
        persistAcrossBackgrounding: true,
      );
    } catch (e) {
      debugPrint("AppLock: authentication failed: $e");
    } finally {
      _authenticating = false;
      _lastAuthEnd = DateTime.now();
    }

    if (ok && !_unlocked) {
      _unlocked = true;
      notifyListeners();
    }
    return ok;
  }

  /// Asks for authentication if [settings] require it for [action].
  /// Returns whether the action may continue.
  Future<bool> guard(SettingsProvider settings, String action) async {
    if (!requiresAction(settings, action) || _unlocked) return true;
    if (!await isSupported()) return true;
    return authenticate();
  }

  /// Asks for authentication before changing lock settings, unless the
  /// session is already unlocked. Devices without biometrics/screen lock
  /// can't enable the lock.
  Future<bool> authorizeChange() async {
    if (!await isSupported()) return false;
    if (_unlocked) return true;
    return authenticate("change_reason".i18n);
  }

  bool requiresAction(SettingsProvider settings, String action) =>
      settings.appLockEnabled &&
      settings.appLockMode == AppLockMode.security &&
      settings.appLockActions.contains(action);

  bool requiresPage(SettingsProvider settings, String page) =>
      settings.appLockEnabled &&
      settings.appLockMode == AppLockMode.pages &&
      settings.appLockPages.contains(page);

  bool requiresApp(SettingsProvider settings) =>
      settings.appLockEnabled && settings.appLockMode == AppLockMode.app;

  // The system auth dialog pauses/resumes the app; those events must not
  // end the session.
  bool get _inAuthFlow =>
      _authenticating ||
      (_lastAuthEnd != null &&
          DateTime.now().difference(_lastAuthEnd!) <
              const Duration(seconds: 2));

  void _onLifecycle(AppLifecycleState state, SettingsProvider settings) {
    if (!settings.appLockEnabled || _authenticating) return;

    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _backgroundedAt ??= DateTime.now();
        // lock right away so the app switcher preview doesn't show data
        if (settings.appLockTimeout == 0) _lock();
      case AppLifecycleState.resumed:
        if (_inAuthFlow) {
          _backgroundedAt = null;
          break;
        }
        final since = _backgroundedAt;
        _backgroundedAt = null;
        if (since != null &&
            DateTime.now().difference(since).inSeconds >=
                settings.appLockTimeout) {
          _lock();
        }
      default:
        break;
    }
  }

  void _lock() {
    if (!_unlocked) return;
    _unlocked = false;
    notifyListeners();
  }
}

/// Root wrapper: listens to the app lifecycle and covers the whole app in
/// [AppLockMode.app] until the user authenticates.
class AppLock extends StatefulWidget {
  const AppLock({super.key, required this.child});

  final Widget child;

  @override
  State<AppLock> createState() => _AppLockState();
}

class _AppLockState extends State<AppLock> with WidgetsBindingObserver {
  final _controller = AppLockController.instance;
  late final SettingsProvider _settings;

  bool get _locked => _controller.requiresApp(_settings) && !_controller.unlocked;

  @override
  void initState() {
    super.initState();
    _settings = Provider.of<SettingsProvider>(context, listen: false);
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onChange);
    _settings.addListener(_onChange);
    _promptIfLocked();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onChange);
    _settings.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  void _promptIfLocked() {
    if (!_locked) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // never lock out a device without biometrics/screen lock
      if (!await _controller.isSupported()) {
        _settings.update(appLockEnabled: false);
        return;
      }
      if (_locked && mounted) _controller.authenticate();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller._onLifecycle(state, _settings);
    if (state == AppLifecycleState.resumed) _promptIfLocked();
  }

  @override
  Widget build(BuildContext context) {
    final locked = _locked;
    return Stack(
      children: [
        // keep the app's state while locked, but hide it from screen readers
        ExcludeSemantics(excluding: locked, child: widget.child),
        if (locked)
          Positioned.fill(
            child: AppLockScreen(onUnlock: () => _controller.authenticate()),
          ),
      ],
    );
  }
}

/// Covers a navigation page in [AppLockMode.pages] until the user
/// authenticates.
class AppLockPageGate extends StatefulWidget {
  const AppLockPageGate({super.key, required this.page, required this.child});

  final String page;
  final Widget child;

  @override
  State<AppLockPageGate> createState() => _AppLockPageGateState();
}

class _AppLockPageGateState extends State<AppLockPageGate> {
  final _controller = AppLockController.instance;
  late final SettingsProvider _settings;
  bool _supported = true;

  bool get _locked =>
      _supported &&
      _controller.requiresPage(_settings, widget.page) &&
      !_controller.unlocked;

  @override
  void initState() {
    super.initState();
    _settings = Provider.of<SettingsProvider>(context, listen: false);
    _controller.addListener(_onChange);
    _settings.addListener(_onChange);
    _controller.isSupported().then((v) {
      if (mounted) setState(() => _supported = v);
    });
    _prompt();
  }

  @override
  void dispose() {
    _controller.removeListener(_onChange);
    _settings.removeListener(_onChange);
    super.dispose();
  }

  bool _wasLocked = false;

  void _onChange() {
    if (!mounted) return;
    setState(() {});
    // prompt again when the session ends while this page is open
    if (!_wasLocked && _locked) _prompt();
  }

  void _prompt() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_locked) return;
      // only prompt for the visible page
      if (ModalRoute.of(context)?.isCurrent ?? true) {
        _controller.authenticate();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _wasLocked = _locked;
    if (!_wasLocked) return widget.child;
    return AppLockScreen(
      compact: true,
      onUnlock: () => _controller.authenticate(),
    );
  }
}

/// Hides [child] in [AppLockMode.security] while [action] is protected and
/// the session is locked.
class AppLockActionGate extends StatefulWidget {
  const AppLockActionGate(
      {super.key, required this.action, required this.child});

  final String action;
  final Widget child;

  @override
  State<AppLockActionGate> createState() => _AppLockActionGateState();
}

class _AppLockActionGateState extends State<AppLockActionGate> {
  final _controller = AppLockController.instance;
  late final SettingsProvider _settings;
  bool _supported = true;

  bool get _locked =>
      _supported &&
      _controller.requiresAction(_settings, widget.action) &&
      !_controller.unlocked;

  @override
  void initState() {
    super.initState();
    _settings = Provider.of<SettingsProvider>(context, listen: false);
    _controller.addListener(_onChange);
    _settings.addListener(_onChange);
    _controller.isSupported().then((v) {
      if (mounted) setState(() => _supported = v);
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onChange);
    _settings.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_locked) return widget.child;
    return AppLockScreen(
      compact: true,
      title: "protected_title".i18n,
      subtitle: "protected_subtitle".i18n,
      onUnlock: () => _controller.authenticate(),
    );
  }
}

/// Blurs [child] and removes its colors while [action] is protected and the
/// session is locked; tapping it asks for the fingerprint.
///
/// Used for averages, whose value would also show through their grade color.
class AppLockBlur extends StatefulWidget {
  const AppLockBlur({
    super.key,
    required this.child,
    this.action = AppLockAction.averages,
    this.sigma = 5.0,
  });

  final Widget child;
  final String action;
  final double sigma;

  @override
  State<AppLockBlur> createState() => _AppLockBlurState();
}

class _AppLockBlurState extends State<AppLockBlur> {
  static const _grayscale = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  final _controller = AppLockController.instance;
  late final SettingsProvider _settings;
  bool _supported = true;

  bool get _locked =>
      _supported &&
      _controller.requiresAction(_settings, widget.action) &&
      !_controller.unlocked;

  @override
  void initState() {
    super.initState();
    _settings = Provider.of<SettingsProvider>(context, listen: false);
    _controller.addListener(_onChange);
    _settings.addListener(_onChange);
    _controller.isSupported().then((v) {
      if (mounted && v != _supported) setState(() => _supported = v);
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onChange);
    _settings.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_locked) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _controller.authenticate(),
      child: ExcludeSemantics(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: widget.sigma,
            sigmaY: widget.sigma,
            tileMode: TileMode.decal,
          ),
          child: ColorFiltered(colorFilter: _grayscale, child: widget.child),
        ),
      ),
    );
  }
}

class AppLockScreen extends StatelessWidget {
  const AppLockScreen({
    super.key,
    required this.onUnlock,
    this.compact = false,
    this.title,
    this.subtitle,
  });

  final VoidCallback onUnlock;
  // inside a page instead of covering the whole app
  final bool compact;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            children: [
              const Spacer(flex: 3),
              if (compact)
                Container(
                  padding: const EdgeInsets.all(18.0),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.lock_rounded,
                      size: 36.0, color: scheme.onSecondaryContainer),
                )
              else
                ClipRRect(
                  borderRadius: BorderRadius.circular(24.0),
                  child: Image.asset(
                    "assets/icons/ic_rounded.png",
                    width: 88.0,
                    height: 88.0,
                  ),
                ),
              const SizedBox(height: 28.0),
              Text(
                title ??
                    (compact ? "page_locked_title".i18n : "locked_title".i18n),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24.0,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 8.0),
              Text(
                subtitle ?? "locked_subtitle".i18n,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15.0,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const Spacer(flex: 4),
              InkResponse(
                onTap: onUnlock,
                radius: 48.0,
                child: Container(
                  padding: const EdgeInsets.all(20.0),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.fingerprint_rounded,
                    size: 44.0,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
              const SizedBox(height: 16.0),
              FilledButton(
                onPressed: onUnlock,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52.0),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16.0)),
                ),
                child: Text(
                  "unlock".i18n,
                  style: const TextStyle(
                      fontSize: 16.0, fontWeight: FontWeight.w600),
                ),
              ),
              SizedBox(height: compact ? 120.0 : 24.0),
            ],
          ),
        ),
      ),
    );
  }
}
