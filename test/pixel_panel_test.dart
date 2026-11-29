import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/theme.dart';

void main() {
  testWidgets('PixelPanel의 그림자를 켜고 꺼도 안쪽 상태가 유지된다', (tester) async {
    var shadow = false;
    late StateSetter set;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) {
              set = setState;
              return PixelPanel(
                shadow: shadow,
                child: Material(
                  child: ExpansionTile(
                    title: const Text('제목'),
                    onExpansionChanged: (open) => set(() => shadow = open),
                    children: const [Text('내용')],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('제목'));
    await tester.pumpAndSettle();
    expect(shadow, isTrue);
    expect(find.text('내용'), findsOneWidget);
  });
}
