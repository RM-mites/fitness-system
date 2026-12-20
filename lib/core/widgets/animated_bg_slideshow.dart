import 'dart:async';

import 'package:flutter/material.dart';

class AnimatedBgSlideshow extends StatefulWidget {
  final List<String> imagePaths;
  final Duration interval;

  const AnimatedBgSlideshow({
    super.key,
    required this.imagePaths,
    this.interval = const Duration(seconds: 4),
  });

  @override
  State<AnimatedBgSlideshow> createState() => _AnimatedBgSlideshowState();
}

class _AnimatedBgSlideshowState extends State<AnimatedBgSlideshow> {
  int _currentIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (mounted && widget.imagePaths.length > 1) {
        setState(() {
          _currentIndex = (_currentIndex + 1) % widget.imagePaths.length;
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 1200),
          switchInCurve: Curves.easeInOut,
          switchOutCurve: Curves.easeInOut,
          child: SizedBox.expand(
            key: ValueKey<int>(_currentIndex),
            child: Image.asset(
              widget.imagePaths[_currentIndex],
              fit: BoxFit.cover,
            ),
          ),
        ),
        // Dark gradient overlay so your login form and text stay easy to read
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.45),
                const Color(0xFF141422).withValues(alpha: 0.92),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
