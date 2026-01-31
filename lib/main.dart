import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:audioplayers/audioplayers.dart';

void main() {
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: VinylPrototype(),
  ));
}

enum PlayerState {
  ready,
  playing,
  paused,
}

class VinylPrototype extends StatefulWidget {
  const VinylPrototype({super.key});

  @override
  State<VinylPrototype> createState() => _VinylPrototypeState();
}

class _VinylPrototypeState extends State<VinylPrototype>
    with SingleTickerProviderStateMixin {
  static const double faceDownZ = -7.0;
  static const double faceUpZ = 7.0;
  static const Duration debounceTime = Duration(milliseconds: 400);

  static const Duration needleDropDuration = Duration(seconds: 4);

  PlayerState state = PlayerState.ready;

  StreamSubscription<AccelerometerEvent>? sub;~
  Timer? debounceTimer;
  bool? pendingFaceDown;

  late final AnimationController spin;

  final AudioPlayer sfxPlayer = AudioPlayer();
  final AudioPlayer loopPlayer = AudioPlayer();

  bool loopReady = false;

  @override
  void initState() {
    super.initState();

    spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _prepareAudio();

    sub = accelerometerEvents.listen((event) {
      final z = event.z;

      bool? nextFaceDown;
      if (z < faceDownZ) {
        nextFaceDown = true;
      } else if (z > faceUpZ) {
        nextFaceDown = false;
      } else {
        nextFaceDown = null;
      }

      if (nextFaceDown == null) return;

      if (pendingFaceDown != nextFaceDown) {
        pendingFaceDown = nextFaceDown;
        debounceTimer?.cancel();
        debounceTimer = Timer(debounceTime, () {
          _applyOrientation(pendingFaceDown!);
        });
      }
    });
  }

  Future<void> _prepareAudio() async {
    await sfxPlayer.setVolume(1.0);
    await loopPlayer.setVolume(0.7);
    await loopPlayer.setReleaseMode(ReleaseMode.loop);

    try {
      await loopPlayer.setSource(AssetSource('audio/vinyl_loop.mp3'));
      loopReady = true;
    } catch (_) {
      loopReady = false;
    }
  }

  Future<void> _startPlaying() async {
    _startSpin();

    try {
      await sfxPlayer.stop();
    } catch (_) {}

    try {
      await sfxPlayer.play(AssetSource('audio/needle_drop.mp3'));
    } catch (_) {}

    await Future.delayed(needleDropDuration);

    if (!mounted || state != PlayerState.playing) return;

    try {
      if (loopReady) {
        await loopPlayer.resume();
      } else {
        await loopPlayer.play(AssetSource('audio/vinyl_loop.mp3'));
      }
    } catch (_) {}
  }

  Future<void> _pausePlaying() async {
    _stopSpin();

    try {
      await loopPlayer.pause();
    } catch (_) {}

    try {
      await sfxPlayer.stop();
    } catch (_) {}
  }

  void _applyOrientation(bool isFaceDown) {
    if (!mounted) return;

    if (isFaceDown) {
      if (state == PlayerState.ready || state == PlayerState.paused) {
        setState(() {
          state = PlayerState.playing;
        });
        _startPlaying();
      }
    } else {
      if (state == PlayerState.playing) {
        setState(() {
          state = PlayerState.paused;
        });
        _pausePlaying();
      }
    }
  }

  void _startSpin() {
    if (!spin.isAnimating) {
      spin.repeat();
    }
  }

  void _stopSpin() {
    if (spin.isAnimating) {
      spin.stop();
    }
  }

  String get _label {
    switch (state) {
      case PlayerState.ready:
        return 'READY';
      case PlayerState.playing:
        return 'PLAYING';
      case PlayerState.paused:
        return 'PAUSED';
    }
  }

  String get _hint {
    switch (state) {
      case PlayerState.ready:
        return 'Flip phone face down to drop the needle';
      case PlayerState.playing:
        return 'Keep face down to keep playing';
      case PlayerState.paused:
        return 'Flip face down to resume';
    }
  }

  @override
  void dispose() {
    debounceTimer?.cancel();
    sub?.cancel();
    spin.dispose();
    sfxPlayer.dispose();
    loopPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = state == PlayerState.playing;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RotationTransition(
                turns: spin,
                child: VinylDisc(isPlaying: isPlaying),
              ),
              const SizedBox(height: 24),
              Text(
                _label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _hint,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VinylDisc extends StatelessWidget {
  final bool isPlaying;

  const VinylDisc({super.key, required this.isPlaying});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      height: 220,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black,
        border: Border.all(color: Colors.white24, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.6),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isPlaying ? Colors.redAccent : Colors.white24,
          ),
          child: const Center(
            child: Text(
              'VINYL',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
