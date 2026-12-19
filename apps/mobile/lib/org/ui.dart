/// ORG bot 的通用视觉组件：懒加载列表、错峰入场、骨架屏、状态点。
///
/// 这些是"美术与流畅度"的落点：所有列表页共用同一套动画节奏，
/// 避免每个页面各写一遍导致手感不一致。
library;

import 'package:flutter/material.dart';

import 'theme.dart';

/// 错峰淡入上移。列表项包一层即可。
///
/// 超过 [maxStagger] 项后不再累加延迟——长列表滚到后面时不该等动画。
class StaggerIn extends StatelessWidget {
  final int index;
  final Widget child;
  final int maxStagger;

  const StaggerIn({
    super.key,
    required this.index,
    required this.child,
    this.maxStagger = 12,
  });

  @override
  Widget build(BuildContext context) {
    final delay = Duration(
      milliseconds: D.stagger.inMilliseconds * (index < maxStagger ? index : maxStagger),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + delay.inMilliseconds),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        // 前 1/3 时间用于等待，后 2/3 完成淡入与位移。
        final p = ((t - 0.15) / 0.85).clamp(0.0, 1.0);
        return Opacity(
          opacity: Curves.easeOut.transform(p),
          child: Transform.translate(offset: Offset(0, 12 * (1 - p)), child: child),
        );
      },
      child: child,
    );
  }
}

/// 骨架屏灰块。加载态用它而不是转圈，视觉上更稳。
class Skeleton extends StatefulWidget {
  final double height;
  final double? width;
  final double radius;

  const Skeleton({super.key, this.height = 16, this.width, this.radius = 8});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.onSurfaceVariant;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: base.withValues(alpha: 0.06 + 0.06 * _c.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// 列表骨架：几张卡片形状的占位。
class ListSkeleton extends StatelessWidget {
  final int count;
  final double height;

  const ListSkeleton({super.key, this.count = 4, this.height = 88});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: D.s3),
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (_, __) => Container(
        height: height,
        padding: const EdgeInsets.all(D.s4),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(D.radiusMd),
          border: Border.all(
            color: Theme.of(context).dividerTheme.color ?? const Color(0x11000000),
          ),
        ),
        child: Row(
          children: <Widget>[
            Skeleton(height: 44, width: 44, radius: 12),
            const SizedBox(width: D.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Skeleton(height: 14, width: 140),
                  const SizedBox(height: D.s2),
                  Skeleton(height: 11, width: 220),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 状态圆点（带柔和光晕）。
class StatusDot extends StatelessWidget {
  final Color color;
  final double size;
  final bool pulse;

  const StatusDot({super.key, required this.color, this.size = 9, this.pulse = false});

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[
          BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: size * 0.9, spreadRadius: 1),
        ],
      ),
    );
    if (!pulse) return dot;
    // 呼吸效果交给外层 AnimatedOpacity 控制，这里只返回静态点，
    // 避免在长列表里为每个点挂一个 AnimationController。
    return dot;
  }
}

/// 小标签。
class Tag extends StatelessWidget {
  final String text;
  final Color? color;

  const Tag(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(color: c, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// 空状态。
class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(D.s8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(D.radiusLg),
              ),
              child: Icon(icon, size: 30, color: theme.colorScheme.primary),
            ),
            const SizedBox(height: D.s4),
            Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...<Widget>[
              const SizedBox(height: D.s2),
              Text(
                message!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...<Widget>[
              const SizedBox(height: D.s5),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// 分区标题。
class SectionHeader extends StatelessWidget {
  final String title;
  final String? trailing;
  final VoidCallback? onAction;
  final String actionLabel;

  const SectionHeader(
    this.title, {
    super.key,
    this.trailing,
    this.onAction,
    this.actionLabel = '查看全部',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(D.pageInset, D.s4, D.pageInset, D.s2),
      child: Row(
        children: <Widget>[
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(width: D.s2),
          if (trailing != null)
            Text(
              trailing!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          const Spacer(),
          if (onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: D.s2),
              ),
              child: Text(actionLabel),
            ),
        ],
      ),
    );
  }
}

/// 底部主操作栏。
class BottomBar extends StatelessWidget {
  final bool dirty;
  final VoidCallback? onSave;
  final String dirtyLabel;
  final String cleanLabel;

  const BottomBar({
    super.key,
    required this.dirty,
    this.onSave,
    this.dirtyLabel = '有未保存的改动',
    this.cleanLabel = '已保存',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(color: theme.dividerTheme.color ?? const Color(0x11000000)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(D.s4, D.s2, D.s4, D.s2),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  dirty ? dirtyLabel : cleanLabel,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: dirty ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              FilledButton(
                onPressed: dirty ? onSave : null,
                child: const Text('保存'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
