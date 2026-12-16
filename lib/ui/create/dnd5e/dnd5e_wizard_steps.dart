// ============================================================
// dnd5e_wizard_steps.dart — D&D 5e 车卡向导步骤构建器与校验
// ============================================================

import 'package:flutter/material.dart';

import '../../../domain/character.dart';
import '../../../domain/dnd5e/dnd5e_data.dart';
import '../../../domain/dnd5e/dnd5e_rules.dart';
import '../../../domain/js_compat.dart';
import '../steps/step_rules.dart';
import '../wizard_steps.dart';
import 'step_dnd5e_attrs.dart';
import 'step_dnd5e_background.dart';
import 'step_dnd5e_basics.dart';
import 'step_dnd5e_class.dart';
import 'step_dnd5e_combat.dart';
import 'step_dnd5e_gear.dart';
import 'step_dnd5e_race.dart';
import 'step_dnd5e_summary.dart';

String? validateDnd5eBasics(Character c) {
  if (c.characterName.trim().isEmpty) return '请填写角色姓名';
  if (c.playerName.trim().isEmpty) return '请填写玩家名称';
  return null;
}

String? validateDnd5eRace(Character c) {
  final d = dnd5eData(c);
  final race = dnd5eRaceById(jsStr(d['raceId']));
  if (race == null) return '请选择一个种族';
  if (race.subraces.isNotEmpty &&
      dnd5eSubraceById(race, jsStr(d['subraceId'])) == null) {
    return '请选择${race.name}的亚种';
  }
  final flexNeed = dnd5eFlexAbilitySlots(c);
  final flexPicks = asList(d['raceBonusPicks']).map(jsStr).toList();
  if (flexPicks.length < flexNeed) {
    return '请选择 $flexNeed 项种族自由属性 +1';
  }
  final skillNeed = dnd5eRaceSkillSlots(c);
  final skillPicks = asList(d['raceSkillPicks']).map(jsStr).toList();
  if (skillPicks.length < skillNeed) {
    return '请选择 $skillNeed 项种族自选技能';
  }
  return null;
}

String? validateDnd5eClass(Character c) {
  final d = dnd5eData(c);
  final cls = dnd5eClassById(jsStr(d['classId']));
  if (cls == null) return '请选择一个职业';
  final picks = asList(d['classSkillPicks']).map(jsStr).toList();
  if (picks.length < cls.skillCount) {
    return '请为${cls.name}选择 ${cls.skillCount} 项本职技能（已选 ${picks.length} 项）';
  }
  return null;
}

String? validateDnd5eAttrs(Character c) {
  final d = dnd5eData(c);
  final base = asMap(d['baseAttributes']);
  if (jsStr(d['attrMethod']) == 'point_buy') {
    final spent = dnd5ePointBuySpent(base);
    if (spent == null) return '27 点购点模式下，每项基础属性必须在 8-15 之间';
    if (spent > dnd5ePointBuyBudget) {
      return '购点超出上限：已用 $spent / $dnd5ePointBuyBudget 点';
    }
  }
  for (final k in dnd5eAbilityKeys) {
    final v = jsParseInt(base[k]) ?? 0;
    if (v < 3 || v > 20) return '${dnd5eAbilityName(k)}基础数值无效';
  }
  return null;
}

String? validateDnd5eBackground(Character c) {
  final d = dnd5eData(c);
  if (dnd5eBackgroundById(jsStr(d['backgroundId'])) == null) {
    return '请选择一个角色背景（背景决定额外技能熟练与起始行囊）';
  }
  return null;
}

List<WizardStep> buildDnd5eWizardSteps({
  required Character draft,
  required VoidCallback onChanged,
  required void Function(String stepId) onJumpTo,
  Set<String> skipStepIds = const <String>{},
}) {
  void refresh() => recalcDnd5e(draft);

  final all = <WizardStep>[
    WizardStep(
      id: 'rules',
      title: '规则系统',
      short: '规则',
      icon: '1',
      builder: () => StepRules(draft: draft, onChanged: onChanged),
      validate: () => null,
    ),
    WizardStep(
      id: 'basics',
      title: '基本资料',
      short: '基本',
      icon: '2',
      builder: () => StepDnd5eBasics(draft: draft, onChanged: onChanged),
      validate: () => validateDnd5eBasics(draft),
    ),
    WizardStep(
      id: 'race',
      title: '选择种族',
      short: '种族',
      icon: '3',
      builder: () => StepDnd5eRace(draft: draft, onChanged: onChanged),
      validate: () => validateDnd5eRace(draft),
      onEnter: refresh,
    ),
    WizardStep(
      id: 'class',
      title: '选择职业',
      short: '职业',
      icon: '4',
      builder: () => StepDnd5eClass(draft: draft, onChanged: onChanged),
      validate: () => validateDnd5eClass(draft),
      onEnter: refresh,
    ),
    WizardStep(
      id: 'attrs',
      title: '属性分配',
      short: '属性',
      icon: '5',
      builder: () => StepDnd5eAttrs(draft: draft, onChanged: onChanged),
      validate: () => validateDnd5eAttrs(draft),
      onEnter: refresh,
    ),
    WizardStep(
      id: 'background',
      title: '背景与技能',
      short: '背景',
      icon: '6',
      builder: () => StepDnd5eBackground(draft: draft, onChanged: onChanged),
      validate: () => validateDnd5eBackground(draft),
      onEnter: refresh,
    ),
    WizardStep(
      id: 'combat',
      title: '战斗与法术',
      short: '战斗',
      icon: '7',
      builder: () => StepDnd5eCombat(draft: draft, onChanged: onChanged),
      validate: () => null,
      onEnter: refresh,
    ),
    WizardStep(
      id: 'gear',
      title: '物品与币制',
      short: '行囊',
      icon: '8',
      builder: () => StepDnd5eGear(draft: draft, onChanged: onChanged),
      validate: () => null,
      onEnter: refresh,
    ),
    WizardStep(
      id: 'summary',
      title: '概要与保存',
      short: '概要',
      icon: '9',
      builder: () => StepDnd5eSummary(draft: draft, onJumpTo: onJumpTo),
      validate: () => null,
      onEnter: refresh,
    ),
  ];
  return all.where((s) => !skipStepIds.contains(s.id)).toList();
}
