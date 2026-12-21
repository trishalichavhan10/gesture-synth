import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'features/synth/synth_screen.dart';

class GestureSynthApp extends StatelessWidget {
  const GestureSynthApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gesture Synth',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const SynthScreen(),
    );
  }
}
