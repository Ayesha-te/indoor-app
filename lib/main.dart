import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'screens/auth_screen.dart';
import 'screens/broadcast_screen.dart';
import 'screens/home_screen.dart';
import 'screens/watch_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light));
  await Api.i.restore();
  runApp(const CricketApp());
}

class CricketApp extends StatelessWidget {
  const CricketApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Indoor Cricket Online',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      onGenerateRoute: (settings) {
        final name = settings.name ?? '/';
        final parts = Uri.parse(name).pathSegments;
        // Public links: /watch/CODE (audience) and /broadcast/CODE (stream overlay). No sign-in needed.
        if (parts.length == 2 && parts[0] == 'watch') {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => WatchScreen(code: parts[1]),
          );
        }
        if (parts.length == 2 && parts[0] == 'broadcast') {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => BroadcastScreen(code: parts[1]),
          );
        }
        return MaterialPageRoute(settings: settings, builder: (_) => const Gate());
      },
    );
  }
}

class Gate extends StatelessWidget {
  const Gate({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Api.i,
      builder: (context, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: Api.i.signedIn ? const HomeScreen(key: ValueKey('home')) : const AuthScreen(key: ValueKey('auth')),
      ),
    );
  }
}
