import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'state/remote_controller.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LgRemoteProApp());
}

class LgRemoteProApp extends StatefulWidget {
  const LgRemoteProApp({super.key});

  @override
  State<LgRemoteProApp> createState() => _LgRemoteProAppState();
}

class _LgRemoteProAppState extends State<LgRemoteProApp>
    with WidgetsBindingObserver {
  final RemoteController _controller = RemoteController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.init();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.onAppResumed();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _controller.onAppPaused(backgrounded: true);
    } else if (state == AppLifecycleState.inactive) {
      _controller.onAppPaused(backgrounded: false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final isDark = _controller.isDarkTheme;
        final palette = isDark ? Ui3Palette.midnightSlate : Ui3Palette.warmPaper;
        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: palette.l0,
            systemNavigationBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
          ),
        );

        return MaterialApp(
          title: 'LG 智慧遙控',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(dark: false),
          darkTheme: buildAppTheme(dark: true),
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          themeAnimationDuration: const Duration(milliseconds: 240),
          themeAnimationCurve: Curves.easeInOutCubic,
          home: HomeScreen(controller: _controller),
        );
      },
    );
  }
}
