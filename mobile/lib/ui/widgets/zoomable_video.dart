import 'package:flutter/material.dart';

/// Shared pinch/double-tap zoom for both the native and web live players.
class VideoZoomController {
  final ValueNotifier<double> scale = ValueNotifier<double>(1.0);

  void zoomIn() => _set(scale.value + 0.25);
  void zoomOut() => _set(scale.value - 0.25);
  void reset() => _set(1.0);

  void _set(double value) => scale.value = value.clamp(1.0, 4.0);

  void dispose() => scale.dispose();
}

class ZoomableVideo extends StatefulWidget {
  const ZoomableVideo({
    super.key,
    required this.controller,
    required this.child,
    this.onTap,
  });

  final VideoZoomController controller;
  final Widget child;
  final VoidCallback? onTap;

  @override
  State<ZoomableVideo> createState() => _ZoomableVideoState();
}

class _ZoomableVideoState extends State<ZoomableVideo> {
  double _startScale = 1.0;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: GestureDetector(
        onScaleStart: (_) => _startScale = widget.controller.scale.value,
        onScaleUpdate: (details) {
          widget.controller.scale.value =
              (_startScale * details.scale).clamp(1.0, 4.0);
        },
        onDoubleTap: () {
          final current = widget.controller.scale.value;
          widget.controller.scale.value = current > 1.0 ? 1.0 : 2.0;
        },
        onTap: widget.onTap,
        child: ValueListenableBuilder<double>(
          valueListenable: widget.controller.scale,
          builder: (context, scale, _) {
            return Center(
              child: Transform.scale(scale: scale, child: widget.child),
            );
          },
        ),
      ),
    );
  }
}
