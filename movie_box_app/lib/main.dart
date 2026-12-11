import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'library.dart';
import 'screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final library = MovieLibrary(await SharedPreferences.getInstance());
  runApp(MovieBoxApp(library: library));
  unawaited(library.backfillThumbnails());
}

class MovieBoxApp extends StatefulWidget {
  final MovieLibrary library;
  const MovieBoxApp({super.key, required this.library});
  @override
  State<MovieBoxApp> createState() => _MovieBoxAppState();
}

class _MovieBoxAppState extends State<MovieBoxApp> with WidgetsBindingObserver {
  late MovieApi api = MovieApi(
    baseUrl: widget.library.server,
    token: widget.library.token,
  );
  int tab = 0;
  final messengerKey = GlobalKey<ScaffoldMessengerState>();

  Future<void> restoreDownloads() async {
    try {
      await widget.library.initializeDownloads();
    } catch (error) {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        messengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text('Could not restore downloads: $error'),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => unawaited(restoreDownloads()),
            ),
          ),
        );
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(restoreDownloads());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(restoreDownloads());
      unawaited(widget.library.backfillThumbnails());
    }
  }

  void updated() {
    api.close();
    setState(
      () => api = MovieApi(
        baseUrl: widget.library.server,
        token: widget.library.token,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF090D12);
    const surface = Color(0xFF141B24);
    const elevated = Color(0xFF1B2531);
    const accent = Color(0xFFFFC36E);
    return MaterialApp(
      scaffoldMessengerKey: messengerKey,
      title: 'MovieBox',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: background,
        colorScheme: const ColorScheme.dark(
          primary: accent,
          secondary: Color(0xFF9CC9FF),
          surface: surface,
          onSurface: Color(0xFFF3F5F8),
          surfaceContainer: surface,
          surfaceContainerHigh: elevated,
          outline: Color(0xFF344252),
        ),
        splashFactory: InkSparkle.splashFactory,
        appBarTheme: const AppBarTheme(
          backgroundColor: background,
          foregroundColor: Color(0xFFF3F5F8),
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: Color(0xFFF3F5F8),
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 72,
          backgroundColor: const Color(0xFF101720),
          indicatorColor: accent.withValues(alpha: 0.16),
          labelTextStyle: WidgetStateProperty.resolveWith((states) =>
            TextStyle(
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith((states) =>
            IconThemeData(
              size: 22,
              color: states.contains(WidgetState.selected)
                  ? accent : const Color(0xFF9AA8B8),
            ),
          ),
        ),
        navigationRailTheme: const NavigationRailThemeData(
          backgroundColor: Color(0xFF101720),
          selectedIconTheme: IconThemeData(color: accent),
          unselectedIconTheme: IconThemeData(color: Color(0xFF9AA8B8)),
          indicatorColor: Color(0x2EFFC36E),
          labelType: NavigationRailLabelType.all,
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(18)),
            side: BorderSide(color: Color(0xFF263342), width: 0.7),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: elevated,
          selectedColor: const Color(0x2EFFC36E),
          side: const BorderSide(color: Color(0xFF2A3949)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          labelStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
        dividerTheme: const DividerThemeData(
          color: Color(0xFF25313E),
          thickness: 0.7,
          space: 1,
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: elevated,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: elevated,
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          hintStyle: const TextStyle(color: Color(0xFF8291A2)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: Color(0xFF263545)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: accent, width: 1.4),
          ),
        ),
      ),
      home: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final pages = IndexedStack(
            index: tab,
            children: [
              TickerMode(
                enabled: tab == 0,
                child: HomeScreen(api: api, library: widget.library),
              ),
              TickerMode(
                enabled: tab == 1,
                child: BookmarksScreen(api: api, library: widget.library),
              ),
              TickerMode(
                enabled: tab == 2,
                child: SearchScreen(
                  api: api,
                  library: widget.library,
                  active: tab == 2,
                ),
              ),
              TickerMode(
                enabled: tab == 3,
                child: LibraryScreen(api: api, library: widget.library),
              ),
              TickerMode(
                enabled: tab == 4,
                child: SettingsScreen(
                  api: api,
                  library: widget.library,
                  onSaved: updated,
                ),
              ),
            ],
          );
          return Scaffold(
            body: SafeArea(
              child: wide
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: tab,
                          onDestinationSelected: (index) =>
                              setState(() => tab = index),
                          extended: constraints.maxWidth >= 1200,
                          scrollable: true,
                          labelType: constraints.maxWidth >= 1200
                              ? NavigationRailLabelType.none
                              : NavigationRailLabelType.all,
                          destinations: const [
                            NavigationRailDestination(
                              icon: Icon(Icons.home_outlined),
                              selectedIcon: Icon(Icons.home),
                              label: Text('Home'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.bookmark_border),
                              selectedIcon: Icon(Icons.bookmark),
                              label: Text('Library'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.search),
                              label: Text('Search'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.download_outlined),
                              selectedIcon: Icon(Icons.download),
                              label: Text('Downloads'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.settings_outlined),
                              selectedIcon: Icon(Icons.settings),
                              label: Text('Settings'),
                            ),
                          ],
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: pages),
                      ],
                    )
                  : pages,
            ),
            bottomNavigationBar: wide
                ? null
                : NavigationBar(
                    selectedIndex: tab,
                    onDestinationSelected: (index) =>
                        setState(() => tab = index),
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.home_outlined),
                        selectedIcon: Icon(Icons.home),
                        label: 'Home',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.bookmark_border),
                        selectedIcon: Icon(Icons.bookmark),
                        label: 'Library',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.search),
                        label: 'Search',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.download_outlined),
                        selectedIcon: Icon(Icons.download),
                        label: 'Downloads',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.settings_outlined),
                        selectedIcon: Icon(Icons.settings),
                        label: 'Settings',
                      ),
                    ],
                  ),
          );
        },
      ),
      routes: {
        '/settings': (_) => SettingsScreen(
          api: api,
          library: widget.library,
          onSaved: updated,
          standalone: true,
        ),
      },
    );
  }
}
