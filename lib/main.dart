import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import 'linked_vault.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/splash_screen.dart';
import 'theme/theme.dart';
import 'theme/tokens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const CustosApp());
}

enum _Screen { splash, onboarding, setup, home }

/// App flow: Splash → (first launch) Onboarding → Setup → Vault.
/// A linked phone goes from the splash straight to the Vault.
class CustosApp extends StatefulWidget {
  const CustosApp({super.key});

  @override
  State<CustosApp> createState() => _CustosAppState();
}

class _CustosAppState extends State<CustosApp> {
  static const _store = FlutterSecureStorage();
  CustosTheme _theme = CustosTheme.obsidian;
  _Screen _screen = _Screen.splash;
  LinkedVault? _vault;
  bool _onboarded = false;
  late final Future<void> _boot = _load();

  Future<void> _load() async {
    final t = await _store.read(key: 'theme');
    _onboarded = await _store.read(key: 'onboarded') == '1';
    _vault = await LinkedVault.restore();
    if (mounted) {
      setState(() => _theme = CustosTheme.values.firstWhere((x) => x.name == t, orElse: () => CustosTheme.obsidian));
    }
  }

  Future<void> _afterSplash() async {
    await _boot;
    setState(() => _screen = _vault != null ? _Screen.home : (_onboarded ? _Screen.setup : _Screen.onboarding));
  }

  void _setTheme(CustosTheme t) {
    setState(() => _theme = t);
    _store.write(key: 'theme', value: t.name);
  }

  @override
  Widget build(BuildContext context) {
    final c = CustosColors.of(_theme);
    SystemChrome.setSystemUIOverlayStyle((c.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
        .copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: c.bg));
    return MaterialApp(
      title: 'Custos',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(_theme),
      themeAnimationDuration: Motion.normal,
      home: AnimatedSwitcher(
        duration: Motion.normal,
        switchInCurve: Motion.easeOut,
        child: KeyedSubtree(
          key: ValueKey(_screen),
          child: switch (_screen) {
            _Screen.splash => SplashScreen(onDone: _afterSplash),
            _Screen.onboarding => OnboardingScreen(onDone: () {
                _store.write(key: 'onboarded', value: '1');
                setState(() => _screen = _Screen.setup);
              }),
            _Screen.setup => SetupScreen(
                onBack: () => setState(() => _screen = _Screen.onboarding),
                onLinked: (v) => setState(() {
                  _vault = v;
                  _screen = _Screen.home;
                }),
              ),
            _Screen.home => HomeShell(
                vault: _vault!,
                theme: _theme,
                onTheme: _setTheme,
                onUnlinked: () => setState(() {
                  _vault = null;
                  _screen = _Screen.setup;
                }),
              ),
          },
        ),
      ),
    );
  }
}
