import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chahta_learn/screens/dictionary_screen.dart';
import 'package:chahta_learn/widgets/speaker.dart';

void main() {
  Sound.enabled = false;
  testWidgets('dictionary screen lists course words with an online link', (t) async {
    await t.pumpWidget(const MaterialApp(home: DictionaryScreen()));
    await t.pump();
    expect(find.text('halito'), findsOneWidget);
    expect(find.byTooltip('Hear a Choctaw speaker in the Choctaw Nation dictionary (online)'), findsWidgets);
    await t.enterText(find.byType(TextField), 'thank');
    await t.pump();
    expect(find.text('yakoke'), findsOneWidget);
    expect(find.text('halito'), findsNothing);
  });

}
