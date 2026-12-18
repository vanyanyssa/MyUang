import 'package:flutter/material.dart';

/// Breakpoint responsif untuk menyesuaikan tata letak di mobile, tablet, dan web/desktop.
class ResponsiveBreakpoints {
  static const double tablet = 720;
  static const double desktop = 1080;

  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < tablet;

  static bool isMedium(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= tablet && width < desktop;
  }

  static bool isExpanded(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktop;
}

/// Membatasi lebar maksimum konten pada layar lebar agar tetap nyaman dibaca.
class ResponsiveContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = 1040,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width >= ResponsiveBreakpoints.desktop
        ? 28.0
        : width >= ResponsiveBreakpoints.tablet
            ? 24.0
            : 16.0;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding ?? EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: child,
        ),
      ),
    );
  }
}
