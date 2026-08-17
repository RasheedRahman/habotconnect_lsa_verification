/// FrictionLogger - dedicated class for "UI friction" telemetry on input
/// fields, kept entirely OUT of the widget tree.
///
/// Why it exists as its own class (assessment requirement):
/// * The widget layer must stay logic-free. A TextFormField cannot know about
///   timers, pauses or telemetry - it only renders.
/// * The logger owns observation plumbing instead: the screen calls
///   [track], the logger attaches its own listeners to the provided
///   [FocusNode] and [TextEditingController], and after that the widget does
///   NOTHING special. The wiring is invisible to the byt.
///
/// Friction rule (as specified):
/// * Timer starts when the field GAINS focus.
/// * If > 5 seconds pass without the text changing, an event is logged
///   ({fieldName, timestamp}), appended to an in-memory list and printed.
/// * The timer is RESET on every keystroke (a paused user who keeps typing is
///   not "friction", they're just slow - reset means we only flag a full idle
///   window).
/// * The timer is CANCELLED when focus is lost.
///
/// The class is a [ChangeNotifier] so the screen can show a live friction
/// counter without the widgets holding any state themselves.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

/// A single recorded friction event (assessment: `{fieldName, timestamp}`).
class FrictionEvent {
  const FrictionEvent({required this.fieldName, required this.timestamp});

  final String fieldName;
  final DateTime timestamp;

  @override
  String toString() =>
      'FrictionEvent(fieldName: $fieldName, timestamp: ${timestamp.toIso8601String()})';
}

class FrictionLogger extends ChangeNotifier {
  FrictionLogger({
    Duration window = const Duration(seconds: 5),
    DateTime Function()? now,
  })  : _window = window,
        _now = now ?? DateTime.now;

  /// Idle window before we flag friction. Injectable so tests can shrink it.
  final Duration _window;

  /// Injectable clock so unit tests can assert timestamps deterministically.
  final DateTime Function() _now;

  final List<FrictionEvent> _events = <FrictionEvent>[];

  Timer? _timer;
  String? _watchedFieldName;

  /// Immutable view of everything logged (assessment: in-memory list).
  List<FrictionEvent> get events => List<FrictionEvent>.unmodifiable(_events);

  /// Binds observation to one field. Called once from the screen's State
  /// (pure wiring, no business logic):
  ///  - focus listener: starts the window on focus-in, cancels on focus-out;
  ///  - controller listener: every keystroke while focused resets the window.
  void track({
    required String fieldName,
    required FocusNode focusNode,
    required TextEditingController controller,
  }) {
    _watchedFieldName = fieldName;
    focusNode.addListener(() {
      if (focusNode.hasFocus) {
        _restartWindow();
      } else {
        _cancelWindow();
      }
    });
    // Guard `hasFocus` so programmatic text changes (e.g. autofill) that
    // happen off-screen are not misinterpreted as keystrokes.
    controller.addListener(() {
      if (focusNode.hasFocus) _restartWindow();
    });
  }

  void _restartWindow() {
    _timer?.cancel();
    _timer = Timer(_window, _emitFriction);
  }

  void _cancelWindow() {
    _timer?.cancel();
  }

  void _emitFriction() {
    final FrictionEvent event =
        FrictionEvent(fieldName: _watchedFieldName ?? 'unknown', timestamp: _now());
    _events.add(event);
    // Assessment: "print it to console/log".
    debugPrint('[FRICTION] ${event.fieldName} left idle '
        '${_window.inSeconds}s -> ${event.timestamp.toIso8601String()}');
    notifyListeners();
  }

  @override
  void dispose() {
    _cancelWindow();
    super.dispose();
  }
}