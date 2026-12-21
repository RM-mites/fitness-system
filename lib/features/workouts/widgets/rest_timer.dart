import 'dart:async';

import 'package:flutter/material.dart';

class RestTimer extends StatefulWidget {
  final int initialSeconds;
  final VoidCallback? onFinished;
  final VoidCallback? onInteraction;
  final bool autoStart;
  final VoidCallback? onAutoStartTriggered;

  const RestTimer({
    super.key,
    required this.initialSeconds,
    this.onFinished,
    this.onInteraction,
    this.autoStart = false,
    this.onAutoStartTriggered,
  });

  @override
  State<RestTimer> createState() => _RestTimerState();
}

class _RestTimerState extends State<RestTimer> {
  Timer? _timer;
  late int _remainingSeconds;
  bool _isRunning = false;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = _sanitizeSeconds(widget.initialSeconds);
    if (widget.autoStart) _scheduleAutoStart();
  }

  @override
  void didUpdateWidget(covariant RestTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSeconds != widget.initialSeconds) {
      _timer?.cancel();
      _isRunning = false;
      _remainingSeconds = _sanitizeSeconds(widget.initialSeconds);
    }
    if (!oldWidget.autoStart && widget.autoStart) {
      _scheduleAutoStart();
    }
  }

  int _sanitizeSeconds(int seconds) => seconds < 0 ? 0 : seconds;

  void _scheduleAutoStart() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _start();
      widget.onAutoStartTriggered?.call();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    if (_isRunning || _remainingSeconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
        });
        widget.onFinished?.call();
      } else {
        setState(() {
          _remainingSeconds--;
        });
      }
    });
    setState(() {
      _isRunning = true;
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
    });
    widget.onInteraction?.call();
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _remainingSeconds = widget.initialSeconds;
      _isRunning = false;
    });
    widget.onInteraction?.call();
  }

  void _skip() {
    _timer?.cancel();
    setState(() {
      _remainingSeconds = 0;
      _isRunning = false;
    });
    widget.onFinished?.call();
  }

  void _adjust(int seconds) {
    final wasRunning = _isRunning;
    _timer?.cancel();
    final adjusted = _sanitizeSeconds(_remainingSeconds + seconds);
    setState(() {
      _remainingSeconds = adjusted;
      _isRunning = false;
    });
    if (wasRunning && adjusted > 0) _start();
    widget.onInteraction?.call();
  }

  String _formatTime(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    final secondsText = seconds.toString().padLeft(2, '0');
    return '$minutes:$secondsText';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 2,
      shadowColor: Colors.black26,
      surfaceTintColor: Colors.transparent,
      color: colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Rest Timer',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  _formatTime(_remainingSeconds),
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: _isRunning ? _pause : _start,
                  child: Text(_isRunning ? 'Pause' : 'Start'),
                ),
                OutlinedButton(onPressed: _reset, child: const Text('Reset')),
                OutlinedButton(onPressed: _skip, child: const Text('Skip')),
                OutlinedButton(
                  onPressed: () => _adjust(-15),
                  child: const Text('-15s'),
                ),
                OutlinedButton(
                  onPressed: () => _adjust(15),
                  child: const Text('+15s'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
