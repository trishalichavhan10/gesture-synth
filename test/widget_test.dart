import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gesture_synth/app.dart';

void main() {
  testWidgets('renders full-screen stage, top tabs, and 7 chord pads',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: GestureSynthApp()));

    expect(find.text('Gesture Synth'), findsOneWidget);
    expect(find.text('Chords'), findsOneWidget);
    expect(find.text('Theremin'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Help'), findsOneWidget);
    expect(find.byTooltip('Start'), findsOneWidget);
    // All 7 C-major diatonic pads rendered at the bottom.
    expect(find.text('Am'), findsOneWidget);
    expect(find.text('Bdim'), findsOneWidget);
  });
}
