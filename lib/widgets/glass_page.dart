import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streak_me/theme.dart';

/// A page on the glass backdrop.
class GlassPage extends StatelessWidget {
  const GlassPage({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.extendBody = false,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final bool extendBody;

  @override
  Widget build(BuildContext context) {
    final overlay =
        Theme.of(context).appBarTheme.systemOverlayStyle ??
        SystemUiOverlayStyle.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: StreakBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: extendBody,
          appBar: appBar,
          body: body,
          bottomNavigationBar: bottomNavigationBar,
        ),
      ),
    );
  }
}
