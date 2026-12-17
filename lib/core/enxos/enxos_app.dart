import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'auth_state.dart';
import 'dashboard_screen.dart';
import 'enx_module.dart';
import 'enx_route.dart';
import 'enx_router.dart';
import 'enxos_theme.dart';
import 'enxos_ui_state.dart';
import 'foreground_service.dart';
import 'login_screen.dart';
import 'module_state.dart';
import 'module_unlock_dialog.dart';
import '../../modules/actionhash/actionhash_screen.dart';
import '../../modules/freemarket/freemarket_screen.dart';
import '../../modules/inasx/provider/inasx_repository.dart';
import '../../modules/inasx/inasx_screen.dart';
import '../../modules/inasx/state/inasx_state.dart';
import '../../modules/pigeon/pigeon_screen.dart';

class EnxosApp extends StatefulWidget {
  const EnxosApp({super.key});

  @override
  State<EnxosApp> createState() => _EnxosAppState();
}

class _EnxosAppState extends State<EnxosApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final _moduleNavigatorObserver = _EnxModuleNavigatorObserver();
  EnxRouter? _router;

  EnxRouter get _activeRouter => _router!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _router ??= EnxRouter(
      isUnlocked: context.read<ModuleState>().isUnlocked,
      openModule: _openModule,
      requestUnlock: _requestUnlock,
    );
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        ForegroundServiceController.initialize();
      } catch (error, stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'enxOS serviço Android',
            context: ErrorDescription(
              'ao preparar o serviço em primeiro plano',
            ),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _router?.dispose();
    super.dispose();
  }

  Future<bool> _requestUnlock(EnxModule module) async {
    final dialogContext = _navigatorKey.currentContext;
    if (dialogContext == null) return false;

    return await showDialog<bool>(
          context: dialogContext,
          barrierDismissible: false,
          builder: (_) => ModuleUnlockDialog(module: module),
        ) ??
        false;
  }

  void _openModule(EnxModule module) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    final existingRoute = _moduleNavigatorObserver.routeFor(module);
    if (existingRoute != null) {
      navigator.popUntil((route) => identical(route, existingRoute));
      return;
    }

    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          settings: RouteSettings(name: _moduleRouteName(module)),
          builder: (_) => switch (module) {
            EnxModule.inasx => ChangeNotifierProvider<InasxState>(
              create: (context) => InasxState(
                repository: CacheInasxRepository(
                  cookie: () => context
                      .read<ModuleState>()
                      .sessionCookieFor(EnxModule.inasx),
                ),
              ),
              child: InasxScreen(onLauncherTap: _handleLauncherTap),
            ),
            EnxModule.pigeon => PigeonScreen(onLauncherTap: _handleLauncherTap),
            EnxModule.freeMarket => FreeMarketScreen(
              onLauncherTap: _handleLauncherTap,
            ),
            EnxModule.actionHash => ActionHashScreen(
              onLauncherTap: _handleLauncherTap,
            ),
          },
        ),
      ),
    );
  }

  Future<void> _handleLauncherTap(EnxModule? module) async {
    if (module == null) {
      _activeRouter.clearActive();
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      return;
    }

    await _activeRouter.open(EnxRoute(module: module));
  }

  @override
  Widget build(BuildContext context) {
    final uiState = context.watch<EnxosUiState>();
    return ChangeNotifierProvider<EnxRouter>.value(
      value: _activeRouter,
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        navigatorObservers: [_moduleNavigatorObserver],
        title: 'enxOS',
        color: EnxosPalette.light.page,
        debugShowCheckedModeBanner: false,
        theme: EnxosTheme.light,
        darkTheme: EnxosTheme.dark,
        themeMode: uiState.themeMode,
        home: Consumer<AuthState>(
          builder: (context, auth, _) {
            if (!auth.isAuthenticated) return const LoginScreen();
            return const DashboardScreen();
          },
        ),
      ),
    );
  }

  String _moduleRouteName(EnxModule module) => 'enxos-module:${module.name}';
}

class _EnxModuleNavigatorObserver extends NavigatorObserver {
  final Map<EnxModule, Route<dynamic>> _routes = {};

  Route<dynamic>? routeFor(EnxModule module) => _routes[module];

  EnxModule? _moduleFor(Route<dynamic>? route) {
    final name = route?.settings.name;
    if (name == null) return null;
    for (final module in EnxModule.values) {
      if (name == 'enxos-module:${module.name}') return module;
    }
    return null;
  }

  void _forget(Route<dynamic>? route) {
    final module = _moduleFor(route);
    if (module != null && identical(_routes[module], route)) {
      _routes.remove(module);
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    final module = _moduleFor(route);
    if (module != null) _routes[module] = route;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _forget(route);
    super.didPop(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _forget(route);
    super.didRemove(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _forget(oldRoute);
    final module = _moduleFor(newRoute);
    if (module != null) _routes[module] = newRoute!;
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}
