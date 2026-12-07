import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/theme.dart';
import 'package:study_quest/fx/pixel_fx.dart';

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

  test('문제가 남긴 높이만큼 무대가 정수 배율로 커지고 상하한을 지킨다', () {
    // 1080px 폭 폰(dpr 2.625)에서 무대 150px: 3배 = 171.4, 6배 = 342.9 논리 픽셀
    const dpr = 2.625, small = 3 / dpr, full = 6 / dpr;
    expect(fitArtHeight(300, 150, dpr, small, full), 5 / dpr); // 787.5px → 5배
    expect(fitArtHeight(1000, 150, dpr, small, full), full);
    expect(fitArtHeight(50, 150, dpr, small, full), small);
    expect(fitArtHeight(-200, 150, dpr, small, full), small);
  });
}
