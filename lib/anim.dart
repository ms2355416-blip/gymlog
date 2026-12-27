import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'ui.dart';

/// فيديو التمرين المحلي. بيتحمّل لما تفتح التفاصيل بس، وبيتقفل معاها.
class LocalAnim extends StatefulWidget {
  final String asset;
  const LocalAnim(this.asset, {super.key});
  @override
  State<LocalAnim> createState() => _LA();
}

class _LA extends State<LocalAnim> {
  late final VideoPlayerController v = VideoPlayerController.asset(widget.asset);
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await v.initialize();
      await v.setLooping(true);
      await v.setVolume(0);
      await v.play();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    v.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Column(children: [
        Container(
            height: 290,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: failed ? c.c2 : Colors.white, borderRadius: BorderRadius.circular(14)),
            child: failed
                ? Text('ملف الأنيميشن مش متاح', style: TextStyle(color: c.mu))
                : v.value.isInitialized
                    ? AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v))
                    : const CircularProgressIndicator()),
        const SizedBox(height: 8),
        if (v.value.isInitialized)
          btn(c, v.value.isPlaying ? 'إيقاف' : 'تشغيل', () async {
            v.value.isPlaying ? await v.pause() : await v.play();
            if (mounted) setState(() {});
          }, ghost: true, i: v.value.isPlaying ? Icons.pause : Icons.play_arrow),
      ]);
}
