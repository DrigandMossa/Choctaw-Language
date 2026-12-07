import 'package:material_ui/material_ui.dart';

import 'audio/native_audio.dart';
import 'screens/alphabet_screen.dart';
import 'screens/learn_screen.dart';
import 'screens/practice_screen.dart';
import 'screens/profile_screen.dart';
import 'state/progress.dart';
import 'theme.dart';
import 'widgets/speaker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final progress = await Progress.load();
  Sound.autoplayEnabled = () => progress.autoplaySounds;
  await NativeAudio.instance.load();
  runApp(ChahtaApp(progress: progress));
}

class ChahtaApp extends StatelessWidget {
  const ChahtaApp({super.key, required this.progress});
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    return ProgressScope(
      progress: progress,
      child: MaterialApp(
        title: 'Chahta Steps',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        home: const HomeShell(),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;

  static const _pages = [LearnScreen(), AlphabetScreen(), PracticeScreen(), ProfileScreen()];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    const dests = [
      (Icons.route_outlined, Icons.route, 'Learn'),
      (Icons.abc_outlined, Icons.abc, 'Alphabet'),
      (Icons.fitness_center_outlined, Icons.fitness_center, 'Practice'),
      (Icons.person_outline, Icons.person, 'Progress'),
    ];
    final body = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: IndexedStack(index: tab, children: _pages),
      ),
    );
    if (wide) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: tab,
                onDestinationSelected: (i) => setState(() => tab = i),
                labelType: NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      Text('Chahta', style: choctawStyle(20, color: Theme.of(context).colorScheme.primary, weight: FontWeight.w700)),
                      const SpeakButton('Chahta', size: 20),
                    ],
                  ),
                ),
                destinations: [
                  for (final d in dests)
                    NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(child: body),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          for (final d in dests) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
        ],
      ),
    );
  }
}
