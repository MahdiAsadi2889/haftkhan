import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'persian_wav_synth.dart';

abstract class SoundEnginePort {
  void setPreferences({
    required bool soundEnabled,
    required bool musicEnabled,
    double? soundVolume,
    double? musicVolume,
  });

  Future<void> unlockAndStartMusic();
  void handleAppLifecyclePaused(bool paused);
  void playTap();
  void playMapInteract();
  void playSelectKhan();
  void playSwap();
  void playSnap();
  void playUnlock();
  void playStarAndMedal();
  void playVictory();
  void dispose();
}

class SoundEngine implements SoundEnginePort {
  SoundEngine({bool enablePlayers = true}) : _enablePlayers = enablePlayers {
    if (_enablePlayers) {
      _musicPlayer = AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      _sfxPlayer = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    }
  }

  final bool _enablePlayers;
  AudioPlayer? _musicPlayer;
  AudioPlayer? _sfxPlayer;

  bool _soundEnabled = true;
  bool _musicEnabled = true;
  double _soundVolume = 0.8;
  double _musicVolume = 0.7;
  bool _musicStarted = false;
  Timer? _victoryTimer;

  Uint8List? _musicWav;
  Uint8List? _tapWav;
  Uint8List? _mapWav;
  Uint8List? _selectKhanWav;
  Uint8List? _swapWav;
  Uint8List? _snapWav;
  Uint8List? _unlockWav;
  Uint8List? _starMedalWav;
  Uint8List? _victoryWav;

  bool get soundEnabled => _soundEnabled;
  bool get musicEnabled => _musicEnabled;
  double get soundVolume => _soundVolume;
  double get musicVolume => _musicVolume;

  @override
  void setPreferences({
    required bool soundEnabled,
    required bool musicEnabled,
    double? soundVolume,
    double? musicVolume,
  }) {
    _soundEnabled = soundEnabled;
    _musicEnabled = musicEnabled;
    if (soundVolume != null && soundVolume.isFinite) {
      _soundVolume = soundVolume.clamp(0.0, 1.0);
    }
    if (musicVolume != null && musicVolume.isFinite) {
      _musicVolume = musicVolume.clamp(0.0, 1.0);
    }

    if (!_soundEnabled) {
      _victoryTimer?.cancel();
      _victoryTimer = null;
    }

    if (!_enablePlayers) return;

    unawaited(_sfxPlayer?.setVolume(_soundEnabled ? _soundVolume * 0.75 : 0.0));
    unawaited(_musicPlayer?.setVolume(_musicEnabled ? _musicVolume * 0.45 : 0.0));

    if (!_musicEnabled) {
      _musicStarted = false;
      unawaited(_musicPlayer?.pause());
    } else if (_musicStarted) {
      unawaited(_musicPlayer?.resume());
    }
  }

  @override
  Future<void> unlockAndStartMusic() async {
    if (!_musicEnabled || !_enablePlayers || _musicStarted) return;
    _musicStarted = true;
    try {
      _musicWav ??= PersianWavSynth.buildEpicBackgroundLoopWav();
      await _musicPlayer?.setVolume(_musicVolume * 0.45);
      await _musicPlayer?.play(BytesSource(_musicWav!, mimeType: 'audio/wav'));
    } catch (_) {
      _musicStarted = false;
    }
  }

  @override
  void handleAppLifecyclePaused(bool paused) {
    if (!_enablePlayers) return;
    if (paused) {
      unawaited(_musicPlayer?.pause());
    } else if (_musicEnabled && _musicStarted) {
      unawaited(_musicPlayer?.resume());
    }
  }

  void _playSfxBytes(Uint8List wav) {
    if (!_soundEnabled || !_enablePlayers) return;
    unawaited(() async {
      try {
        await _sfxPlayer?.stop();
        await _sfxPlayer?.setVolume(_soundVolume * 0.75);
        await _sfxPlayer?.play(BytesSource(wav, mimeType: 'audio/wav'));
      } catch (_) {
        // Ignore transient platform audio errors cleanly
      }
    }());
  }

  @override
  void playTap() {
    if (!_soundEnabled) return;
    _tapWav ??= PersianWavSynth.synthesizeSegments(const [
      SynthToneSegment(frequencyHz: 587.33, durationSec: 0.09, amplitude: 0.22),
    ]);
    _playSfxBytes(_tapWav!);
  }

  @override
  void playMapInteract() {
    if (!_soundEnabled) return;
    _mapWav ??= PersianWavSynth.synthesizeSegments(const [
      SynthToneSegment(
        frequencyHz: 440.0,
        durationSec: 0.08,
        amplitude: 0.16,
        waveform: SynthWaveform.sine,
      ),
      SynthToneSegment(
        frequencyHz: 587.33,
        durationSec: 0.10,
        startOffsetSec: 0.03,
        amplitude: 0.14,
      ),
    ]);
    _playSfxBytes(_mapWav!);
  }

  @override
  void playSelectKhan() {
    if (!_soundEnabled) return;
    _selectKhanWav ??= PersianWavSynth.synthesizeSegments(const [
      SynthToneSegment(frequencyHz: 293.66, durationSec: 0.22, amplitude: 0.20),
      SynthToneSegment(
        frequencyHz: 440.0,
        durationSec: 0.26,
        startOffsetSec: 0.05,
        amplitude: 0.18,
        waveform: SynthWaveform.sine,
      ),
      SynthToneSegment(
        frequencyHz: 587.33,
        durationSec: 0.34,
        startOffsetSec: 0.10,
        amplitude: 0.16,
      ),
    ]);
    _playSfxBytes(_selectKhanWav!);
  }

  @override
  void playSwap() {
    if (!_soundEnabled) return;
    _swapWav ??= PersianWavSynth.synthesizeSegments(const [
      SynthToneSegment(
        frequencyHz: 392.0,
        durationSec: 0.10,
        amplitude: 0.18,
        waveform: SynthWaveform.sine,
      ),
      SynthToneSegment(
        frequencyHz: 523.25,
        durationSec: 0.12,
        startOffsetSec: 0.04,
        amplitude: 0.16,
      ),
    ]);
    _playSfxBytes(_swapWav!);
  }

  @override
  void playSnap() {
    if (!_soundEnabled) return;
    _snapWav ??= PersianWavSynth.synthesizeSegments(const [
      SynthToneSegment(frequencyHz: 587.33, durationSec: 0.14, amplitude: 0.24),
      SynthToneSegment(
        frequencyHz: 880.0,
        durationSec: 0.24,
        startOffsetSec: 0.05,
        amplitude: 0.20,
        waveform: SynthWaveform.sine,
      ),
    ]);
    _playSfxBytes(_snapWav!);
  }

  @override
  void playUnlock() {
    if (!_soundEnabled) return;
    _unlockWav ??= PersianWavSynth.synthesizeSegments([
      for (var i = 0; i < 5; i++)
        SynthToneSegment(
          frequencyHz: const [293.66, 369.99, 440.0, 587.33, 739.99][i],
          durationSec: 0.28,
          startOffsetSec: i * 0.065,
          amplitude: 0.18,
        ),
    ]);
    _playSfxBytes(_unlockWav!);
  }

  @override
  void playStarAndMedal() {
    if (!_soundEnabled) return;
    _starMedalWav ??= PersianWavSynth.synthesizeSegments([
      for (var i = 0; i < 4; i++)
        SynthToneSegment(
          frequencyHz: const [587.33, 739.99, 880.0, 1174.66][i],
          durationSec: 0.32,
          startOffsetSec: i * 0.08,
          amplitude: 0.18,
          waveform: SynthWaveform.sine,
        ),
    ]);
    _playSfxBytes(_starMedalWav!);
  }

  @override
  void playVictory() {
    if (!_soundEnabled) return;
    _victoryTimer?.cancel();
    const notes = [293.66, 369.99, 440.0, 587.33, 739.99, 880.0];
    _victoryWav ??= PersianWavSynth.synthesizeSegments([
      for (var i = 0; i < notes.length; i++)
        SynthToneSegment(
          frequencyHz: notes[i],
          durationSec: i == notes.length - 1 ? 0.75 : 0.24,
          startOffsetSec: i * 0.085,
          amplitude: 0.22,
          waveform: i.isEven ? SynthWaveform.triangle : SynthWaveform.sine,
        ),
    ]);
    _playSfxBytes(_victoryWav!);
    _victoryTimer = Timer(const Duration(milliseconds: 520), () {
      _victoryTimer = null;
      playStarAndMedal();
    });
  }

  @override
  void dispose() {
    _victoryTimer?.cancel();
    _victoryTimer = null;
    unawaited(_musicPlayer?.dispose());
    unawaited(_sfxPlayer?.dispose());
  }
}
