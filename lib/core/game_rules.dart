/// Local Firebase emulators; also unlocks the debug screens.
const useEmulator = bool.fromEnvironment('USE_EMULATOR');

/// Every tunable number in the game lives here. See docs/BUILD_PLAN.md.
abstract final class GameRules {
  static const defaultTargetLevel = 10;
  static const maxTargetLevel = 99;

  static const startLevel = 1;
  static const startExp = 0;
  static const startGold = 0;
  static const startEnergy = 0;
  static const startStatPoints = 0;
  static const startHp = 100;
  static const startAtk = 10;
  static const startDef = 5;
  static const startSpd = 5;

  static const questSize = 10;
  static const questClearScore = 6;
  static const reviewPerQuest = 3;

  // Battle stage, in art pixels.
  static const stageWidth = 180;
  static const stageHeight = 150;
  static const stageFloorY = 124;
  static const heroX = 46;
  static const monsterX = 108;
}
