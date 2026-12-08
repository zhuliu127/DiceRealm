import 'package:flutter_test/flutter_test.dart';
import 'package:dice_realm/domain/occupation.dart';
import 'package:dice_realm/domain/room_rules.dart';

void main() {
  group('P2-13 场景步 CRITICAL 难度', () {
    const rules = CocRules();
    Map<String, Object?> step() => <String, Object?>{
          'id': 's',
          'difficulty': 'CRITICAL',
          'onSuccess': <String, Object?>{'next': 'ok'},
          'onFailure': <String, Object?>{'next': 'bad'},
        };

    test('极难成功（level 4）不算 CRITICAL 成功', () {
      final r = rules.sceneStepResolve(step(), 4);
      expect(r['required'], 5);
      expect(r['success'], false);
      expect(r['branch'], 'failure');
    });

    test('大成功（level 5）才算成功', () {
      final r = rules.sceneStepResolve(step(), 5);
      expect(r['success'], true);
      expect(r['branch'], 'success');
      expect(r['critical'], true);
    });
  });

  group('P2-17 职业「任选N项：清单」', () {
    test('下面任选两项不再拆成三个固定技能', () {
      final r = parseSkillText(
          '攀爬或游泳，闪避，格斗，射击，潜行，生存，下面任选两项：急救、机械维修、外语。');
      final choice = r.where((e) => e['type'] == 'choice').toList();
      expect(choice.length, 1);
      expect(choice.first['count'], 2);
      expect((choice.first['pool'] as List).length, 3);
      // 不能再出现 weight:2 的固定「急救」
      expect(r.where((e) => e['type'] == 'fixed' && e['skill'] == 'first_aid'),
          isEmpty);
    });

    test('下面任选一项：四个选项只算一项', () {
      final r = parseSkillText(
          '攀爬，闪避，电气维修或机械维修，格斗，急救，跳跃，游泳，下面任选一项：潜水、汽车驾驶、驾驶（任一），骑乘。');
      final choice = r.where((e) => e['type'] == 'choice' && e['count'] == 1).toList();
      expect(choice.length, 1);
      expect((choice.first['pool'] as List).length, 4);
    });
  });
}
