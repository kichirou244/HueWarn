import 'package:flutter/widgets.dart';

import '../widgets/zoomable_video.dart';

/// Non-web stub. Mobile uses video_player instead.
Widget buildHlsPlayer({
  required String url,
  required VideoZoomController zoomController,
  required void Function(String message) onError,
}) {
  return const SizedBox.shrink();
}
