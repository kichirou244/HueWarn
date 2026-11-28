import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../widgets/zoomable_video.dart';

@JS('Hls')
extension type _Hls(JSObject _) implements JSObject {
  external factory _Hls.fromConfig(_HlsConfig config);
  external void loadSource(String source);
  external void attachMedia(web.HTMLVideoElement media);
  external void destroy();
}

extension type _HlsConfig(JSObject _) implements JSObject {
  external factory _HlsConfig.fromValues({
    required bool enableWorker,
    required bool lowLatencyMode,
    required bool capLevelToPlayerSize,
  });
}

@JS('Hls.isSupported')
external bool get _hlsSupported;

/// Web live player using hls.js. Chrome/Edge cannot play .m3u8 in a plain
/// <video src>, so video_player's initialize() never completes there.
Widget buildHlsPlayer({
  required String url,
  required VideoZoomController zoomController,
  required void Function(String message) onError,
}) {
  return WebHlsPlayer(
    url: url,
    zoomController: zoomController,
    onError: onError,
  );
}

class WebHlsPlayer extends StatefulWidget {
  const WebHlsPlayer({
    super.key,
    required this.url,
    required this.zoomController,
    required this.onError,
  });

  final String url;
  final VideoZoomController zoomController;
  final void Function(String message) onError;

  @override
  State<WebHlsPlayer> createState() => _WebHlsPlayerState();
}

class _WebHlsPlayerState extends State<WebHlsPlayer> {
  static int _nextId = 0;

  late final String _viewType = 'huewarn-hls-${_nextId++}';
  late final web.HTMLVideoElement _video;
  _Hls? _hls;
  Timer? _timeout;
  bool _ready = false;
  bool _buffering = true;
  bool _muted = true;

  @override
  void initState() {
    super.initState();

    _video = web.HTMLVideoElement()
      ..autoplay = true
      ..controls = false
      ..playsInline = true
      ..muted = _muted;

    _video.onCanPlay.listen((_) {
      if (mounted) setState(() => _ready = true);
    });
    _video.onPlaying.listen((_) {
      if (mounted) setState(() => _buffering = false);
    });
    _video.onWaiting.listen((_) {
      if (mounted) setState(() => _buffering = true);
    });
    _video.onError.listen((_) {
      widget.onError('Không thể phát luồng HLS');
    });

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _video,
    );

    try {
      if (!_hlsSupported) {
        widget.onError('Trình duyệt không hỗ trợ phát HLS');
        return;
      }
      _hls = _Hls.fromConfig(
        _HlsConfig.fromValues(
          enableWorker: true,
          lowLatencyMode: true,
          capLevelToPlayerSize: true,
        ),
      );
      _hls!.loadSource(widget.url);
      _hls!.attachMedia(_video);
      _video.play();
    } catch (error) {
      widget.onError(error.toString());
      return;
    }

    // Never leave the user on an endless spinner.
    _timeout = Timer(const Duration(seconds: 15), () {
      if (!_ready) widget.onError('Không thể tải luồng camera sau 15 giây');
    });
  }

  web.TimeRanges get _seekable => _video.seekable;

  void _seek(Duration delta) {
    final ranges = _seekable;
    if (ranges.length == 0) {
      _showBufferLimit();
      return;
    }
    final min = ranges.start(0);
    final max = ranges.end(ranges.length - 1);
    final requested = _video.currentTime + delta.inMilliseconds / 1000;
    var target = requested;
    if (target < min) target = min;
    if (target > max) target = max;
    _video.currentTime = target;
    if ((target - requested).abs() > 0.5) {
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
    final ranges = _seekable;
    if (ranges.length == 0) return;
    _video.currentTime = ranges.end(ranges.length - 1);
  }

  void _toggleMute() {
    setState(() {
      _muted = !_muted;
      _video.muted = _muted;
    });
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _hls?.destroy();
    _video.pause();
    _video.src = '';
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        ZoomableVideo(
          controller: widget.zoomController,
          child: HtmlElementView(viewType: _viewType),
        ),
        Positioned(
          top: 12,
          right: 12,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _button(Icons.zoom_out, '-', widget.zoomController.zoomOut),
              const SizedBox(width: 6),
              _button(Icons.zoom_in, '+', widget.zoomController.zoomIn),
              const SizedBox(width: 6),
              _button(Icons.center_focus_strong, '1x',
                  widget.zoomController.reset),
            ],
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _button(Icons.replay_10, '-10s',
                  () => _seek(const Duration(seconds: -10))),
              _button(Icons.live_tv, 'LIVE', _goLive),
              _button(Icons.forward_10, '+10s',
                  () => _seek(const Duration(seconds: 10))),
            ],
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: _button(
            _muted ? Icons.volume_off : Icons.volume_up,
            _muted ? 'Mute' : 'Sound',
            _toggleMute,
          ),
        ),
        if (_buffering && !_ready)
          const CircularProgressIndicator(color: Colors.white),
        if (!_ready)
          const Positioned(
            bottom: 110,
            child: Text(
              'Đang kết nối camera...',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
      ],
    );
  }

  Widget _button(IconData icon, String label, VoidCallback onPressed) {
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
}
