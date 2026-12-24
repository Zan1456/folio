import 'package:flutter/material.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio/ui/app_lock.dart';
import 'package:folio_mobile_ui/common/bottom_sheet_menu/rounded_bottom_sheet.dart';
import 'package:folio_mobile_ui/common/haptic.dart';
import 'package:folio_mobile_ui/common/panel/panel_button.dart';
import 'package:folio_mobile_ui/common/splitted_panel/splitted_panel.dart';
import 'package:provider/provider.dart';
import 'app_lock_settings.i18n.dart';

/// Values edited by [AppLockOptions].
class AppLockConfig {
  final bool enabled;
  final AppLockMode mode;
  final List<String> pages;
  final List<String> actions;
  final int timeout;

  const AppLockConfig({
    required this.enabled,
    required this.mode,
    required this.pages,
    required this.actions,
    required this.timeout,
  });

  factory AppLockConfig.of(SettingsProvider s) => AppLockConfig(
        enabled: s.appLockEnabled,
        mode: s.appLockMode,
        pages: List.of(s.appLockPages),
        actions: List.of(s.appLockActions),
        timeout: s.appLockTimeout,
      );

  AppLockConfig copyWith({
    bool? enabled,
    AppLockMode? mode,
    List<String>? pages,
    List<String>? actions,
    int? timeout,
  }) =>
      AppLockConfig(
        enabled: enabled ?? this.enabled,
        mode: mode ?? this.mode,
        pages: pages ?? this.pages,
        actions: actions ?? this.actions,
        timeout: timeout ?? this.timeout,
      );

  Future<void> save(SettingsProvider s) => s.update(
        appLockEnabled: enabled,
        appLockMode: mode,
        appLockPages: pages,
        appLockActions: actions,
        appLockTimeout: timeout,
      );
}

/// Fingerprint lock options; shared by the settings screen and the setup
/// sheet.
class AppLockOptions extends StatelessWidget {
  const AppLockOptions({
    super.key,
    required this.config,
    required this.onChanged,
    this.supported = true,
    this.showEnableSwitch = true,
  });

  final AppLockConfig config;
  final ValueChanged<AppLockConfig> onChanged;
  final bool supported;
  // without the switch (settings modal), the options are always shown
  final bool showEnableSwitch;

  static const _pages = [
    "home",
    "grades",
    "timetable",
    "messages",
    "absences",
    "notes",
  ];
  static const _timeouts = [0, 30, 60, 300, 900];

  static String timeoutLabel(int seconds) => switch (seconds) {
        0 => "lock_immediately".i18n,
        30 => "lock_30s".i18n,
        60 => "lock_1m".i18n,
        300 => "lock_5m".i18n,
        900 => "lock_15m".i18n,
        _ => "${seconds}s",
      };

  void _haptic(BuildContext context) => performHapticFeedback(
      Provider.of<SettingsProvider>(context, listen: false).vibrate);

  List<String> _toggle(List<String> list, String value, bool on) => [
        ...list.where((e) => e != value),
        if (on) value,
      ];

  @override
  Widget build(BuildContext context) {
    final text = AppColors.of(context).text;
    final secondary = Theme.of(context).colorScheme.secondary;
    final enabled = config.enabled && supported;
    final showOptions = enabled || !showEnableSwitch;

    Widget card(List<Widget> children) => Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12.0),
          clipBehavior: Clip.antiAlias,
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        );

    Widget label(String title, [String? subtitle]) => Padding(
          padding: const EdgeInsets.fromLTRB(8.0, 14.0, 8.0, 6.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: text.withValues(alpha: 0.6))),
              if (subtitle != null)
                Text(subtitle,
                    style: TextStyle(
                        fontSize: 12.0, color: text.withValues(alpha: 0.5))),
            ],
          ),
        );

    Widget modeTile(
            AppLockMode mode, IconData icon, String title, String subtitle) =>
        RadioListTile<AppLockMode>(
          value: mode,
          groupValue: config.mode,
          activeColor: secondary,
          contentPadding: const EdgeInsets.only(left: 14.0, right: 8.0),
          controlAffinity: ListTileControlAffinity.trailing,
          secondary: Icon(icon, color: text.withValues(alpha: 0.8)),
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle,
              style: TextStyle(
                  fontSize: 12.5, color: text.withValues(alpha: 0.6))),
          onChanged: (m) {
            _haptic(context);
            onChanged(config.copyWith(mode: m));
          },
        );

    Widget check(String title, bool value, ValueChanged<bool> onToggle) =>
        CheckboxListTile(
          value: value,
          activeColor: secondary,
          dense: true,
          contentPadding: const EdgeInsets.only(left: 14.0, right: 8.0),
          title: Text(title, style: const TextStyle(fontSize: 14.5)),
          onChanged: (v) {
            _haptic(context);
            onToggle(v ?? false);
          },
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showEnableSwitch)
          card([
            SwitchListTile(
              value: enabled,
              activeColor: secondary,
              contentPadding: const EdgeInsets.only(left: 14.0, right: 8.0),
              secondary: Icon(Icons.fingerprint_rounded,
                  size: 24.0,
                  color: text.withValues(alpha: enabled ? .95 : .4)),
              title: Text("app_lock".i18n,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                supported ? "app_lock_desc".i18n : "app_lock_unsupported".i18n,
                style: TextStyle(
                    fontSize: 12.5, color: text.withValues(alpha: 0.6)),
              ),
              onChanged: supported
                  ? (v) {
                      _haptic(context);
                      onChanged(config.copyWith(enabled: v));
                    }
                  : null,
            ),
          ]),
        if (showOptions) ...[
          label("what_to_protect".i18n),
          card([
            modeTile(AppLockMode.security, Icons.shield_rounded,
                "mode_security".i18n, "mode_security_desc".i18n),
            modeTile(AppLockMode.pages, Icons.web_stories_rounded,
                "mode_pages".i18n, "mode_pages_desc".i18n),
            modeTile(AppLockMode.app, Icons.lock_rounded, "mode_app".i18n,
                "mode_app_desc".i18n),
          ]),
          if (config.mode == AppLockMode.security) ...[
            const SizedBox(height: 8.0),
            card([
              for (final action in AppLockAction.all)
                check(
                  "action_$action".i18n,
                  config.actions.contains(action),
                  (on) => onChanged(config.copyWith(
                      actions: _toggle(config.actions, action, on))),
                ),
            ]),
          ],
          if (config.mode == AppLockMode.pages) ...[
            const SizedBox(height: 8.0),
            card([
              for (final page in _pages)
                check(
                  "page_$page".i18n,
                  config.pages.contains(page),
                  (on) => onChanged(
                      config.copyWith(pages: _toggle(config.pages, page, on))),
                ),
            ]),
          ],
          label("ask_again".i18n, "ask_again_desc".i18n),
          Wrap(
            spacing: 6.0,
            runSpacing: 6.0,
            children: _timeouts
                .map((t) => ChoiceChip(
                      label: Text(timeoutLabel(t)),
                      selected: config.timeout == t,
                      showCheckmark: false,
                      onSelected: (_) {
                        _haptic(context);
                        onChanged(config.copyWith(timeout: t));
                      },
                    ))
                .toList(),
          ),
        ],
      ],
    );
  }
}

/// Settings screen row: switch for the lock, tapping the row opens the
/// options in a modal. Every change needs authentication.
class AppLockSettingsSection extends StatefulWidget {
  const AppLockSettingsSection({super.key});

  @override
  State<AppLockSettingsSection> createState() => _AppLockSettingsSectionState();
}

class _AppLockSettingsSectionState extends State<AppLockSettingsSection> {
  bool _supported = true;

  @override
  void initState() {
    super.initState();
    AppLockController.instance.isSupported().then((v) {
      if (mounted) setState(() => _supported = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final enabled = settings.appLockEnabled && _supported;
    final color =
        AppColors.of(context).text.withValues(alpha: enabled ? .95 : .25);

    return SplittedPanel(
      padding: EdgeInsets.zero,
      cardPadding: const EdgeInsets.all(4.0),
      isSeparated: true,
      children: [
        PanelButton(
          padding: const EdgeInsets.only(left: 14.0, right: 6.0),
          onPressed: () {
            performHapticFeedback(settings.vibrate);
            if (!_supported) {
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("app_lock_unsupported".i18n)));
              return;
            }
            AppLockSettingsSheet.show(context);
          },
          title: Text("app_lock".i18n, style: TextStyle(color: color)),
          leading: Icon(Icons.fingerprint_rounded, size: 22.0, color: color),
          trailingDivider: true,
          trailing: Switch(
            value: enabled,
            activeColor: Theme.of(context).colorScheme.secondary,
            onChanged: _supported
                ? (v) async {
                    performHapticFeedback(settings.vibrate);
                    if (!await AppLockController.instance.authorizeChange()) {
                      return;
                    }
                    await settings.update(appLockEnabled: v);
                  }
                : null,
          ),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(12.0),
            bottom: Radius.circular(12.0),
          ),
        ),
      ],
    );
  }
}

/// Modal with the lock options (mode, actions/pages, timeout).
class AppLockSettingsSheet extends StatelessWidget {
  const AppLockSettingsSheet({super.key});

  static Future<void> show(BuildContext context) =>
      showRoundedModalBottomSheet(context, child: const AppLockSettingsSheet());

  Future<void> _change(SettingsProvider settings, AppLockConfig config) async {
    if (!await AppLockController.instance.authorizeChange()) return;
    await config.save(settings);
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final text = AppColors.of(context).text;

    return ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.fingerprint_rounded,
                    color: Theme.of(context).colorScheme.secondary),
                const SizedBox(width: 10.0),
                Text(
                  "app_lock".i18n,
                  style: TextStyle(
                      fontSize: 20.0, fontWeight: FontWeight.w700, color: text),
                ),
              ],
            ),
            if (!settings.appLockEnabled)
              Padding(
                padding: const EdgeInsets.only(top: 6.0),
                child: Text(
                  "app_lock_off_hint".i18n,
                  style: TextStyle(
                      fontSize: 13.0, color: text.withValues(alpha: 0.6)),
                ),
              ),
            AppLockOptions(
              config: AppLockConfig.of(settings),
              showEnableSwitch: false,
              onChanged: (c) => _change(settings, c),
            ),
          ],
        ),
      ),
    );
  }
}

/// One-time setup step offering the fingerprint lock after login.
class AppLockSetupSheet extends StatefulWidget {
  const AppLockSetupSheet({super.key});

  static const feature = "app_lock_setup";

  static Future<void> show(BuildContext context) async {
    await showRoundedModalBottomSheet(context,
        child: const AppLockSetupSheet());
    // shown once, whatever the user chose
    if (!context.mounted) return;
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    await settings.update(
      unseenNewFeatures:
          settings.unseenNewFeatures.where((f) => f != feature).toList(),
    );
  }

  @override
  State<AppLockSetupSheet> createState() => _AppLockSetupSheetState();
}

class _AppLockSetupSheetState extends State<AppLockSetupSheet> {
  late AppLockConfig _config;
  bool _supported = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _config =
        AppLockConfig.of(Provider.of<SettingsProvider>(context, listen: false));
    AppLockController.instance.isSupported().then((v) {
      if (mounted) setState(() => _supported = v);
    });
  }

  Future<void> _done() async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    setState(() => _saving = true);

    var config = _config;
    if (!_supported) {
      config = config.copyWith(enabled: false);
    } else if (config.enabled &&
        !await AppLockController.instance.authenticate()) {
      // confirm the fingerprint works before relying on it
      if (mounted) setState(() => _saving = false);
      return;
    }

    await config.save(settings);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = AppColors.of(context).text;

    return ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.fingerprint_rounded,
                    size: 40.0, color: theme.colorScheme.onSecondaryContainer),
              ),
            ),
            const SizedBox(height: 16.0),
            Text(
              "setup_title".i18n,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 22.0, fontWeight: FontWeight.w800, color: text),
            ),
            const SizedBox(height: 8.0),
            Text(
              "setup_desc".i18n,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14.0, color: text.withValues(alpha: 0.65)),
            ),
            const SizedBox(height: 18.0),
            AppLockOptions(
              config: _config,
              supported: _supported,
              onChanged: (c) => setState(() => _config = c),
            ),
            const SizedBox(height: 20.0),
            FilledButton(
              onPressed: _saving ? null : _done,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50.0),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16.0)),
              ),
              child: Text("setup_done".i18n,
                  style: const TextStyle(
                      fontSize: 16.0, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 4.0),
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: Text("setup_later".i18n),
            ),
          ],
        ),
      ),
    );
  }
}
