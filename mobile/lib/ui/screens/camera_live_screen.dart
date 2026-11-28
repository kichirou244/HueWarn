import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/constants/app_colors.dart';
import '../../models/camera.dart';
import '../widgets/zoomable_video.dart';
import 'hls_player_stub.dart'
    if (dart.library.html) 'hls_player_web.dart';

/// Full-screen live HLS view for a single camera.
class CameraLiveScreen extends StatefulWidget {
  const CameraLiveScreen({super.key, required this.camera});

  final CameraInfo camera;

  @override
  State<CameraLiveScreen> createState() => _CameraLiveScreenState();
}

class _CameraLiveScreenState extends State<CameraLiveScreen> {
  VideoPlayerController? _controller;
  final VideoZoomController _zoom = VideoZoomController();
  bool _initializing = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _openStream();
  }

  Future<void> _openStream() async {
    // Web uses hls.js; video_player cannot play HLS in Chrome/Edge.
    if (kIsWeb) return;

    _controller?.dispose();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.camera.lienket),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false),
    );
    _controller = controller;
    if (mounted) {
      setState(() {
        _initializing = true;
        _error = null;
      });
    }

    try {
      await controller.initialize().timeout(
            const Duration(seconds: 15),
            onTimeout: () => throw TimeoutException('Camera stream timeout'),
          );
      // Looping + a pre-buffered player keeps the live view smooth.
      await controller.setLooping(true);
      await controller.play();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
    if (mounted) setState(() => _initializing = false);
  }

  @override
  void dispose() {
    _controller?.dispose();
    _zoom.dispose();
    super.dispose();
  }

  /// Seek within the live buffer. Live HLS only keeps a short DVR window.
  void _seek(Duration delta) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final requested = controller.value.position + delta;
    var target = requested;

    // Live HLS only exposes a short DVR window; clamp to it so seeking past
    // the edge lands on the first/last available segment instead of failing.
    final buffered = controller.value.buffered;
    if (buffered.isNotEmpty) {
      final min = buffered.first.start;
      final max = buffered.last.end;
      if (target < min) target = min;
      if (target > max) target = max;
    } else {
      final duration = controller.value.duration;
      if (target < Duration.zero) target = Duration.zero;
      if (duration > Duration.zero && target > duration) target = duration;
    }

    controller.seekTo(target);
    if ((target - requested).inMilliseconds.abs() > 500) {
      _showBufferLimit();
    }
  }

  void _showBufferLimit() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Live stream chỉ tua được trong đoạn đệm (~10 giây)'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _goLive() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    var target = controller.value.duration;
    if (target <= Duration.zero && controller.value.buffered.isNotEmpty) {
      target = controller.value.buffered.last.end;
    }
    if (target > Duration.zero) controller.seekTo(target);
  }

  void _togglePlayback() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      controller.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final appBar = AppBar(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,
      title: Text(
        widget.camera.tieude,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
    );

    if (kIsWeb) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: appBar,
        body: _error != null
            ? Center(child: _buildError())
            : buildHlsPlayer(
                url: widget.camera.lienket,
                zoomController: _zoom,
                onError: (message) {
                  if (mounted) setState(() => _error = message);
                },
              ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: appBar,
      body: Center(
        child: _error != null
            ? _buildError()
            : _initializing || _controller == null || !_controller!.value.isInitialized
                ? const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppColors.primary),
                      SizedBox(height: 14),
                      Text(
                        'Đang kết nối camera...',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  )
                : _buildPlayer(_controller!),
      ),
    );
  }

  Widget _buildPlayer(VideoPlayerController controller) {
    return Stack(
      alignment: Alignment.center,
      children: [
        ZoomableVideo(
          controller: _zoom,
          onTap: _togglePlayback,
          child: AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: VideoPlayer(controller),
          ),
        ),
        if (controller.value.isBuffering)
          const CircularProgressIndicator(color: Colors.white),
        if (!controller.value.isPlaying && !controller.value.isBuffering)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Color(0x88000000),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.play_arrow, color: Colors.white, size: 36),
          ),
        Positioned(
          top: 12,
          right: 12,
          child: _zoomControls(),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 46,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _controlButton(
                icon: Icons.replay_10,
                label: '-10s',
                onPressed: () => _seek(const Duration(seconds: -10)),
              ),
              _controlButton(
                icon: Icons.live_tv,
                label: 'LIVE',
                onPressed: _goLive,
              ),
              _controlButton(
                icon: Icons.forward_10,
                label: '+10s',
                onPressed: () => _seek(const Duration(seconds: 10)),
              ),
            ],
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            padding: const EdgeInsets.symmetric(vertical: 8),
            colors: const VideoProgressColors(
              playedColor: AppColors.primary,
              bufferedColor: Colors.white54,
              backgroundColor: Colors.white24,
            ),
          ),
        ),
      ],
    );
  }

  Widget _zoomControls() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _controlButton(
            icon: Icons.zoom_out, label: '-', onPressed: _zoom.zoomOut),
        const SizedBox(width: 6),
        _controlButton(
            icon: Icons.zoom_in, label: '+', onPressed: _zoom.zoomIn),
        const SizedBox(width: 6),
        _controlButton(
            icon: Icons.center_focus_strong,
            label: '1x',
            onPressed: _zoom.reset),
      ],
    );
  }

  Widget _controlButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0x88000000),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 4),
            Text(label,
                style: const TextStyle(color: Colors.white, fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.videocam_off_outlined, color: Colors.white70, size: 44),
          const SizedBox(height: 14),
          const Text(
            'Không thể phát luồng camera',
            style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            _error ?? '',
            style: const TextStyle(color: Colors.white54, fontSize: 11),
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: _openStream,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }
}
