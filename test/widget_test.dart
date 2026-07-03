import 'package:flutter_test/flutter_test.dart';
import 'package:offline_music_player/main.dart';

void main() {
  testWidgets('Smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MusicPlayerApp());
    expect(find.byType(MusicPlayerApp), findsOneWidget);
  });
}
