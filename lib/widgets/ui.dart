import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

/// Апп даяар ашиглах тоон формат ба жижиг бүрэлдэхүүнүүд.
class Fmt {
  static final NumberFormat _money = NumberFormat('#,##0', 'en_US');
  static final NumberFormat _money2 = NumberFormat('#,##0.##', 'en_US');
  static final NumberFormat _compact = NumberFormat.compact(locale: 'en_US');

  /// 10114600 → "10,114,600₮"; бага үнэ (< 1000) бол 2 орон хүртэл.
  static String mnt(num v, {bool compact = false}) {
    if (compact && v.abs() >= 1e6) return '${_compact.format(v)}₮';
    return '${(v.abs() < 1000 ? _money2 : _money).format(v)}₮';
  }

  static String signedMnt(num v) => '${v > 0 ? '+' : ''}${mnt(v)}';

  /// 0.0259 → "+2.59%"
  static String pct(num fraction, {bool signed = true, int digits = 2}) =>
      '${signed && fraction > 0 ? '+' : ''}${(fraction * 100).toStringAsFixed(digits)}%';

  static String count(num v) => _money.format(v);
}

/// Цагаан, бөөрөнхий, зөөлөн сүүдэртэй карт.
class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color? color;

  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.symmetric(vertical: 6),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: margin,
      child: Material(
        color: color ?? scheme.surface,
        borderRadius: BorderRadius.circular(AppStyle.radius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppStyle.radius),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppStyle.radius),
              border: Border.all(color: scheme.outlineVariant.withValues(alpha: dark ? 1 : 0.7)),
              boxShadow: dark
                  ? null
                  : [
                      BoxShadow(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Өсөлт/бууралтыг өнгөт "pill"-ээр харуулна.
class ChangePill extends StatelessWidget {
  final double fraction;
  final bool dense;
  const ChangePill(this.fraction, {super.key, this.dense = false});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.change(fraction);
    final icon = fraction > 0
        ? Icons.arrow_upward_rounded
        : fraction < 0
            ? Icons.arrow_downward_rounded
            : Icons.remove_rounded;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 6 : 8, vertical: dense ? 2 : 4),
      decoration: BoxDecoration(
        color: AppColors.changeSoft(fraction),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: dense ? 12 : 14, color: c),
          const SizedBox(width: 2),
          Text(
            Fmt.pct(fraction.abs(), signed: false),
            style: TextStyle(
              color: c,
              fontWeight: FontWeight.w700,
              fontSize: dense ? 11.5 : 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Хувьцааны тэмдгийн өнгөт аватар.
class SymbolAvatar extends StatelessWidget {
  final String symbol;
  final double size;
  const SymbolAvatar(this.symbol, {super.key, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.forSymbol(symbol);
    final label = symbol.length <= 4 ? symbol : symbol.substring(0, 4);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: c,
          fontWeight: FontWeight.w800,
          fontSize: size * (label.length > 3 ? 0.23 : label.length > 2 ? 0.27 : 0.33),
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

/// Хэсгийн гарчиг (+ сонголтоор баруун талд үйлдэл).
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!,
                        style: t.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Хувьцааны жагсаалтын мөр: аватар, нэр, үнэ, өөрчлөлт.
class AssetRow extends StatelessWidget {
  final String symbol;
  final String name;
  final String price;
  final double? change;
  final String? caption;
  final VoidCallback? onTap;
  final Widget? leading;

  const AssetRow({
    super.key,
    required this.symbol,
    required this.name,
    required this.price,
    this.change,
    this.caption,
    this.onTap,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            leading ?? SymbolAvatar(symbol),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(symbol, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(caption ?? name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(color: muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(price, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                if (change != null) ChangePill(change!, dense: true),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Жижиг шошго-утга хос (KPI).
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool light;
  const StatTile(this.label, this.value, {super.key, this.valueColor, this.light = false});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: t.labelSmall?.copyWith(
                color: light ? Colors.white70 : Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        Text(value,
            style: t.titleSmall?.copyWith(
                color: valueColor ?? (light ? Colors.white : null),
                fontWeight: FontWeight.w700)),
      ],
    );
  }
}
