import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_quest/core/router.dart';
import 'package:study_quest/features/auth/login_screen.dart';
import 'package:study_quest/features/character/user_profile.dart';
import 'package:study_quest/fx/pixel_sheet.dart';

SheetInfo sheet(String name) => SheetInfo.fromJson(
  jsonDecode(File('assets/fx/$name.json').readAsStringSync())
      as Map<String, dynamic>,
);

void main() {
  group('SheetInfo', () {
    test('one-shots hold the last frame, loops wrap', () {
      final once = sheet('hero_azure_sword-slash');
      expect(once.loop, isFalse);
      expect(once.frameAt(0), 0);
      expect(once.frameAt(999), once.frames - 1);

      final loop = sheet('slime');
      expect(loop.loop, isTrue);
      expect(loop.frameAt(loop.seconds), 0);
    });

    test('reads the hit of a real act sheet', () {
      final hit = sheet('hero_azure_sword-slash').hits.single;
      expect(hit.frame, 18); // (0.55 windup + 0.06) * 30 fps
      expect(hit.freeze, 0.14);
      expect(hit.push, 2.8);
    });

    test('effects without an act have no hits', () {
      expect(sheet('slime').hits, isEmpty);
    });
  });

  group('redirectFor', () {
    String? go({
      bool loading = false,
      bool signedIn = true,
      bool hasProfile = true,
      required String at,
    }) => redirectFor(
      loading: loading,
      signedIn: signedIn,
      hasProfile: hasProfile,
      location: at,
    );

    test('signed-out users only reach login', () {
      expect(go(signedIn: false, hasProfile: false, at: '/quest'), '/login');
      expect(go(signedIn: false, hasProfile: false, at: '/login'), isNull);
    });

    test('new users must create a character', () {
      expect(go(hasProfile: false, at: '/battle'), '/create');
      expect(go(hasProfile: false, at: '/create'), isNull);
    });

    test('returning users land on the quest tab and stay where they are', () {
      expect(go(at: '/login'), '/quest');
      expect(go(at: '/create'), '/quest');
      expect(go(at: '/splash'), '/quest');
      expect(go(at: '/character'), isNull);
    });

    test('nothing moves while loading except to splash', () {
      expect(go(loading: true, at: '/quest'), '/splash');
      expect(go(loading: true, at: '/splash'), isNull);
    });
  });

  test('a new hero survives a round trip through the document', () {
    final map = UserProfile.newHero('ember').toMap();
    final back = UserProfile.fromMap(map);
    expect(back.toMap(), map);
    expect(back.level, 1);
    expect(back.energy, 0);
    expect(back.stats.hp, 100);
    expect(back.equipment, isEmpty);
  });

  test('wrong credentials do not reveal which part was wrong', () {
    expect(
      authErrorMessage('user-not-found'),
      authErrorMessage('wrong-password'),
    );
  });
}
