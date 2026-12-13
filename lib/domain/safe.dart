/* ============================================================
 * 通用异常记录（safe）：集中记录被有意吞掉的 best-effort 异常
 * ============================================================ */
/// 有意吞掉的异常集中记录（best-effort 清理、可选网络动作等）。
/// 不参与业务逻辑，只便于测试与诊断时回看；上限 200 条防止无限增长。
final List<String> ignoredErrors = <String>[];

void ignoreError(Object error, [StackTrace? stack]) {
  if (ignoredErrors.length >= 200) ignoredErrors.removeAt(0);
  ignoredErrors.add(error.toString());
}
