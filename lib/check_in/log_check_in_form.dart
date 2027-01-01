import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/streak/app_settings.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_photo.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/device_permission.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';
import 'package:streak_me/ui/streak_copy.dart';
import 'package:streak_me/widgets/error_text.dart';
import 'package:streak_me/widgets/field_label.dart';
import 'package:streak_me/widgets/leave_icon.dart';
import 'package:streak_me/widgets/message_banner.dart';

/// Camera and library photos are both scaled down and compressed, so a
/// check-in photo is a few hundred KB rather than a full-size original.
Future<PickedCheckInPhoto?> _pickCheckInPhoto(CheckInPhotoSource source) async {
  final file = await ImagePicker().pickImage(
    source: source == CheckInPhotoSource.camera
        ? ImageSource.camera
        : ImageSource.gallery,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 50,
  );
  if (file == null) return null;
  final picked = PickedCheckInPhoto(
    bytes: await file.readAsBytes(),
    name: file.name,
  );
  await _dropPickerCopy(file.path);
  return picked;
}

/// The picker leaves its copy in the app cache; the photo is saved elsewhere.
Future<void> _dropPickerCopy(String path) async {
  try {
    final cache = (await getTemporaryDirectory()).absolute.path;
    final copy = File(path).absolute;
    if (copy.path.startsWith('$cache${Platform.pathSeparator}')) {
      await copy.delete();
    }
  } on Object {
    // The system clears its cache on its own when this fails.
  }
}

class LogCheckInForm extends StatefulWidget {
  const LogCheckInForm({
    super.key,
    required this.definition,
    required this.run,
    required this.existing,
    required this.saveCheckIns,
    this.now,
    this.photoDirectory,
    this.pickCheckInPhoto,
  });

  final Definition definition;
  final Run run;
  final List<CheckIn> existing;
  final Future<void> Function(List<CheckIn> checkIns) saveCheckIns;
  final DateTime Function()? now;
  final Directory? photoDirectory;
  final PickCheckInPhoto? pickCheckInPhoto;

  @override
  State<LogCheckInForm> createState() => _LogCheckInFormState();
}

class _LogCheckInFormState extends State<LogCheckInForm> {
  final _value = TextEditingController();
  final _valueFocus = FocusNode();
  String? _valueError;
  String? _photoError;
  String? _saveError;
  AcceptedCheckInPhoto? _preview;
  var _picking = false;
  var _saving = false;

  @override
  void dispose() {
    _value.dispose();
    _valueFocus.dispose();
    super.dispose();
  }

  DateTime _now() => (widget.now ?? DateTime.now)();

  DateTime _today() => localCalendarDay(_now());

  bool get _beforeStart => isBeforeCalendarDay(_today(), widget.run.startDate);

  bool get _busy => _picking || _saving || _beforeStart;

  Future<void> _pick(CheckInPhotoSource source) async {
    if (_busy) return;
    setState(() => _picking = true);
    final pick = widget.pickCheckInPhoto ?? _pickCheckInPhoto;
    PickedCheckInPhoto? picked;
    try {
      picked = await pick(source);
    } catch (error, stackTrace) {
      final denied = cameraAccessDenied(error);
      if (denied) await openAppSettings();
      if (mounted) {
        setState(() {
          _picking = false;
          _photoError = denied
              ? context.l10n.cameraDenied
              : context.l10n.photoFailed;
        });
      }
      if (denied) return;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak form',
          context: ErrorDescription('while choosing a check-in photo'),
        ),
      );
      return;
    }
    if (!mounted) return;
    if (picked == null) {
      setState(() => _picking = false);
      return;
    }
    final accepted = acceptPickedCheckInPhoto(
      source: source,
      bytes: picked.bytes,
      name: picked.name,
    );
    setState(() {
      _picking = false;
      if (accepted == null) {
        _photoError = context.l10n.photoFailed;
      } else {
        _preview = accepted;
        _photoError = null;
      }
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final needsValue = widget.definition.valueName != null;
    num? value;
    if (needsValue) {
      final parsed = _parseCheckInValue(_value.text);
      if (parsed == null) {
        setState(() {
          _valueError = context.l10n.errorNotANumber;
          _saveError = null;
        });
        _valueFocus.requestFocus();
        return;
      }
      value = parsed;
    }

    final preview = _preview;
    final result = CheckIn.log(
      runId: widget.run.id,
      calendarDay: _today(),
      startDate: widget.run.startDate,
      valueRequired: needsValue,
      value: value,
      existing: widget.existing,
      singlePerDay: awaitsSingleLogToday(widget.definition, _today()),
      now: widget.now,
    );
    if (result is! CheckInLogged) return;

    final relative = preview == null
        ? null
        : checkInPhotoRelativePath(
            widget.definition.id,
            result.checkIn.id,
            extension: preview.extension,
          );
    if (preview != null &&
        (relative == null || widget.photoDirectory == null)) {
      setState(() => _photoError = context.l10n.photoFailed);
      return;
    }

    setState(() => _saving = true);
    if (preview != null) {
      try {
        await writeCheckInPhoto(
          supportDirectory: widget.photoDirectory!,
          relativePath: relative!,
          bytes: preview.bytes,
        );
      } catch (error, stackTrace) {
        if (mounted) {
          setState(() {
            _saving = false;
            _photoError = context.l10n.photoFailed;
          });
        }
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'streak form',
            context: ErrorDescription('while saving a check-in photo'),
          ),
        );
        return;
      }
    }

    final checkIn = preview == null
        ? result.checkIn
        : result.checkIn.withPhoto(relative!);
    try {
      await widget.saveCheckIns([...widget.existing, checkIn]);
    } catch (error, stackTrace) {
      if (preview != null) {
        try {
          await deleteCheckInPhoto(
            supportDirectory: widget.photoDirectory!,
            relativePath: relative!,
          );
        } catch (deleteError, deleteStack) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: deleteError,
              stack: deleteStack,
              library: 'streak form',
              context: ErrorDescription('while removing a check-in photo'),
            ),
          );
        }
      }
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = context.l10n.checkInSaveFailed;
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak form',
          context: ErrorDescription('while saving a check-in'),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final valueName = widget.definition.valueName;
    final beforeStart = _beforeStart;
    final preview = _preview;
    return GlassAlert(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatLongDay(context.l10n, _today()).toUpperCase(),
            style: text.labelSmall?.copyWith(color: palette.accentInk),
          ),
          const SizedBox(height: 6),
          Text(widget.definition.name),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          if (beforeStart) ...[
            MessageBanner(
              icon: Icons.schedule_rounded,
              tone: GlassTint.neutral,
              message: context.l10n.runStartsOn(
                formatDate(context.l10n, widget.run.startDate),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (valueName != null) ...[
            TextField(
              key: const Key('checkInValue'),
              controller: _value,
              focusNode: _valueFocus,
              keyboardType: const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: capitalized(valueName),
                prefixIcon: const Icon(Icons.tag_rounded),
                errorText: _valueError,
              ),
              onChanged: (_) {
                if (_valueError != null) setState(() => _valueError = null);
              },
            ),
            const SizedBox(height: 18),
          ],
          FieldLabel(context.l10n.photoOptional),
          if (preview != null) ...[
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              child: Image.memory(
                key: const Key('checkInPhotoPreview'),
                Uint8List.fromList(preview.bytes),
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                semanticLabel: context.l10n.selectedPhoto,
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('checkInCamera'),
                  onPressed: _busy
                      ? null
                      : () => _pick(CheckInPhotoSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(context.l10n.camera),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('checkInLibrary'),
                  onPressed: _busy
                      ? null
                      : () => _pick(CheckInPhotoSource.library),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(context.l10n.gallery),
                ),
              ),
            ],
          ),
          if (_photoError != null) ErrorText(_photoError!),
          if (_saveError != null) ErrorText(_saveError!),
        ],
      ),
      leadingAction: leaveIcon(
        context,
        back: false,
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
      ),
      actions: [
        FilledButton.icon(
          key: const Key('saveCheckIn'),
          onPressed: _busy ? null : _submit,
          icon: const Icon(Icons.check_rounded),
          label: Text(context.l10n.checkInDone),
        ),
      ],
    );
  }
}

final _checkInValuePattern = RegExp(r'^-?\d+(\.\d+)?$');

num? _parseCheckInValue(String text) {
  final trimmed = text.trim();
  if (!_checkInValuePattern.hasMatch(trimmed)) return null;
  if (trimmed.contains('.')) return double.parse(trimmed);
  return int.parse(trimmed);
}
