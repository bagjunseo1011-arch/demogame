/// Local Firebase emulators; also unlocks the debug screens.
const useEmulator = bool.fromEnvironment('USE_EMULATOR');

/// Every tunable number in the game lives here. See docs/BUILD_PLAN.md.
abstract final class GameRules {
  static const defaultTargetLevel = 10;
  static const maxTargetLevel = 99;

  static const startLevel = 1;
  static const startExp = 0;
  static const startGold = 0;
  static const startStatPoints = 0;
  static const startHp = 100;
  static const startAtk = 10;
  static const startDef = 5;
  static const startSpd = 5;

  static const expPerCorrect = 10;
  static const expPerSkill = 20;

  /// Opening the explanation after a right answer.
  static const expPerExplanation = 5;
  static const statPointsPerLevel = 3;
  static const skillPointsPerLevel = 1;

  /// Skills each job can learn, the first known from the start.
  static const skillsPerJob = 6;
  static const streakPerSpd = 7;

  /// What one stat point adds, in [Stats.values] order: hp, atk, def, spd.
  static const statPointGain = [10, 2, 2, 1];
  static int expToLevelUp(int level) => level * 100;

  /// The D-day boss's stage in `stages`, outside the worlds.
  static const ddayStageId = 'dday';

  static const stagesPerWorld = 5;
  static const enemyHeavyMultiplier = 1.5;
  static const potionsPerBattle = 1;
  static const potionHeal = 0.3;
  static const guardFactor = 0.5;
  static const defenseFactor = 0.5;
  static const damageMin = 0.9;
  static const damageMax = 1.1;
  static const dodgePerSpd = 0.02;
  static const maxDodge = 0.3;

  // Battle stage, in art pixels.
  static const stageWidth = 180;
  static const stageHeight = 150;
  static const stageFloorY = 124;
  static const heroX = 46;
  static const monsterX = 108;
}
