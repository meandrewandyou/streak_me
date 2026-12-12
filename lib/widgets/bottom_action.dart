import 'package:material_ui/material_ui.dart';

/// The main action of a form page, pinned under the content.
class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SizedBox(width: double.infinity, child: child),
    );
  }
}
