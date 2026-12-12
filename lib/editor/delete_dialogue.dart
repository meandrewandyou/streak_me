import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/widgets/error_text.dart';

class DeleteDialogue extends StatefulWidget {
  const DeleteDialogue({
    super.key,
    required this.definition,
    required this.definitions,
    required this.saveDefinitions,
    required this.now,
  });

  final Definition definition;
  final List<Definition> definitions;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;
  final DateTime Function() now;

  @override
  State<DeleteDialogue> createState() => _DeleteDialogueState();
}

class _DeleteDialogueState extends State<DeleteDialogue> {
  var _saving = false;
  String? _saveError;

  Future<void> _delete() async {
    if (_saving) return;
    final deleted = widget.definition.markDeleted(widget.now());
    setState(() => _saving = true);
    try {
      await widget.saveDefinitions([
        for (final definition in widget.definitions)
          if (definition.id == deleted.id) deleted else definition,
      ]);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'The streak could not be deleted.';
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while deleting a streak'),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    return GlassAlert(
      icon: Icons.delete_outline_rounded,
      tone: GlassTint.failure,
      title: const Text('Delete this streak?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '“${widget.definition.name}” will be removed from Streaks. This '
            "can't be undone, but its finished runs stay in History.",
            style: TextStyle(color: palette.muted),
          ),
          if (_saveError != null) ErrorText(_saveError!),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: palette.muted),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('confirmDelete'),
          onPressed: _saving ? null : _delete,
          style: FilledButton.styleFrom(
            backgroundColor: palette.danger,
            foregroundColor: Colors.white,
          ),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
