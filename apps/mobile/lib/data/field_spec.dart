/// 字段描述与通用表单渲染。
///
/// 设计动机：装备、功法、技能、道具、境界、商店……如果每个实体都手写一个
/// 编辑页，很快会变成 20 个互相抄来抄去的文件，改一处样式要改 20 遍。
///
/// 这里把"字段"抽成数据：每条 [FieldSpec] 用 read/write 闭包绑定到具体模型，
/// 由 [SpecForm] 统一渲染成折叠分区 + 输入控件。新增实体只写一份 spec 列表。
///
/// 为什么用闭包而不是 JSON 序列化：模型是强类型的（int/double/枚举），走
/// Map 中转会丢掉类型、还要写两套转换代码。闭包直接读写强类型字段，编译期
/// 就能发现拼写错误。
library;


/// 字段类型，决定渲染成什么控件。
enum FieldKind {
  text, // 单行文本
  longText, // 多行文本
  integer, // 整数输入
  decimal, // 小数输入
  toggle, // 开关
  choice, // 单选（下拉或分段）
  multiChoice, // 多选（芯片）
}

/// 选项：value 存进模型，label 显示给用户。
typedef FieldOption = ({String value, String label});

/// 一条字段定义。
class FieldSpec<T> {
  final String label;
  final FieldKind kind;
  final Object? Function(T obj) read;
  final void Function(T obj, Object? value) write;

  /// 归属分区名。同一分区的字段会放进同一张折叠卡片。
  final String section;

  final String? hint;
  final String? help;
  final int? min;
  final int? max;
  final List<FieldOption>? options;

  /// 高级字段默认折叠，避免新手被吓到。
  final bool advanced;

  /// 用等宽字体显示（id 这类字段用）。
  final bool monospace;

  /// 仅当返回 true 时显示该字段（用于"开启缩放后才显示基准境界"这类联动）。
  final bool Function(T obj)? visibleWhen;

  const FieldSpec({
    required this.label,
    required this.kind,
    required this.read,
    required this.write,
    required this.section,
    this.hint,
    this.help,
    this.min,
    this.max,
    this.options,
    this.advanced = false,
    this.monospace = false,
    this.visibleWhen,
  });
}

/// 把一个对象的 spec 列表按分区归组。
Map<String, List<FieldSpec<T>>> groupBySection<T>(List<FieldSpec<T>> specs) {
  final out = <String, List<FieldSpec<T>>>{};
  for (final s in specs) {
    out.putIfAbsent(s.section, () => <FieldSpec<T>>[]).add(s);
  }
  return out;
}
