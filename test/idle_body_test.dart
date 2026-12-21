import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eggquest/widgets/ui.dart';

void main() {
  Future<double> bob(WidgetTester tester, String id, int ms) async {
    await tester.pumpWidget(MaterialApp(
      home: Center(child: IdleBody(id: id, size: 100, child: const SizedBox(width: 100, height: 100))),
    ));
    await tester.pump(Duration(milliseconds: ms));
    final t = tester.widget<Transform>(find.byType(Transform).first);
    return t.transform.getTranslation().y;
  }

  testWidgets('the dragon moves on its own at rest', (tester) async {
    final a = await bob(tester, 'bird_11', 0);
    final b = await bob(tester, 'bird_11', 850);
    expect(a == b, isFalse, reason: 'the dragon should breathe between two moments');
  });

  testWidgets('a bird that is not on the list is left alone', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Center(child: IdleBody(id: 'bird_1', size: 100, child: SizedBox(width: 100, height: 100))),
    ));
    expect(find.byType(Transform), findsNothing);
  });
}
