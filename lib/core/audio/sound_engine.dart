import 'dart:async';
import 'dart:isolate';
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

enum _SfxKind {
  tap,
  mapInteract,
  selectKhan,
  swap,
  snap,
  unlock,
  starMedal,
  victory,
}

class SoundEngine implements SoundEnginePort {
  SoundEngine({bool enablePlayers = true}) : _enablePlayers = enablePlayers {
    if (_enablePlayers) {
      _musicPlayer = AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      _sfxPlayers = [
        AudioPlayer()..setReleaseMode(ReleaseMode.stop),
        AudioPlayer()..setReleaseMode(ReleaseMode.stop),
      ];
      _sfxPrewarmFuture = _prewarmAllSfx();
    }
  }

  final bool _enablePlayers;
  AudioPlayer? _musicPlayer;
  List<AudioPlayer> _sfxPlayers = const [];
  int _nextSfxPlayerIdx = 0;

  bool _disposed = false;
  bool _soundEnabled = true;
  bool _musicEnabled = true;
  double _soundVolume = 0.8;
  double _musicVolume = 0.7;
  double? _lastMusicPlayerVol;
  bool _musicStarted = false;
  Timer? _victoryTimer;

  Future<void>? _sfxPrewarmFuture;
  Future<Uint8List>? _musicSynthFuture;
  Future<void>? _musicStartInFlight;

  BytesSource? _musicSource;
  final Map<_SfxKind, BytesSource> _sfxSources = {};

  bool get soundEnabled => _soundEnabled;
  bool get musicEnabled => _musicEnabled;
  double get soundVolume => _soundVolume;
  double get musicVolume => _musicVolume;

  Future<void> _prewarmAllSfx() async {
    try {
      final wavs = await Isolate.run(PersianWavSynth.buildAllSfxWavs);
      if (_disposed) return;
      _sfxSources[_SfxKind.tap] = BytesSource(wavs.tap, mimeType: 'audio/wav');
      _sfxSources[_SfxKind.mapInteract] = BytesSource(wavs.mapInteract, mimeType: 'audio/wav');
      _sfxSources[_SfxKind.selectKhan] = BytesSource(wavs.selectKhan, mimeType: 'audio/wav');
      _sfxSources[_SfxKind.swap] = BytesSource(wavs.swap, mimeType: 'audio/wav');
      _sfxSources[_SfxKind.snap] = BytesSource(wavs.snap, mimeType: 'audio/wav');
      _sfxSources[_SfxKind.unlock] = BytesSource(wavs.unlock, mimeType: 'audio/wav');
      _sfxSources[_SfxKind.starMedal] = BytesSource(wavs.starMedal, mimeType: 'audio/wav');
      _sfxSources[_SfxKind.victory] = BytesSource(wavs.victory, mimeType: 'audio/wav');
    } catch (_) {
      // Ignore isolate failures gracefully
    }
  }

  Future<BytesSource> _getOrCreateMusicSource() async {
    if (_musicSource != null) return _musicSource!;
    _musicSynthFuture ??= Isolate.run(PersianWavSynth.buildEpicBackgroundLoopWav);
    final wav = await _musicSynthFuture!;
    _musicSource ??= BytesSource(wav, mimeType: 'audio/wav');
    return _musicSource!;
  }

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

    if (!_enablePlayers || _disposed) return;

    final targetSfxVol = _soundEnabled ? _soundVolume * 0.75 : 0.0;
    for (final player in _sfxPlayers) {
      unawaited(player.setVolume(targetSfxVol));
    }

    final targetMusicVol = _musicEnabled ? _musicVolume * 0.45 : 0.0;
    if (_lastMusicPlayerVol != targetMusicVol) {
      _lastMusicPlayerVol = targetMusicVol;
      unawaited(_musicPlayer?.setVolume(targetMusicVol));
    }

    if (!_musicEnabled) {
      _musicStarted = false;
      unawaited(_musicPlayer?.pause());
    } else if (_musicStarted) {
      unawaited(_musicPlayer?.resume());
    }
  }

  @override
  Future<void> unlockAndStartMusic() async {
    if (_disposed || !_musicEnabled || !_enablePlayers || _musicStarted) return;
    if (_musicStartInFlight != null) {
      await _musicStartInFlight;
      if (!_disposed && _musicEnabled && !_musicStarted) {
        return unlockAndStartMusic();
      }
      return;
    }

    final startFuture = () async {
      try {
        final source = await _getOrCreateMusicSource();
        if (_disposed || !_musicEnabled || !_enablePlayers || _musicStarted) return;
        final targetVol = _musicVolume * 0.45;
        _lastMusicPlayerVol = targetVol;
        _musicStarted = true;
        await _musicPlayer?.setVolume(targetVol);
        await _musicPlayer?.play(source);
      } catch (_) {
        _musicStarted = false;
      } finally {
        _musicStartInFlight = null;
      }
    }();

    _musicStartInFlight = startFuture;
    return startFuture;
  }

  @override
  void handleAppLifecyclePaused(bool paused) {
    if (_disposed || !_enablePlayers) return;
    if (paused) {
      unawaited(_musicPlayer?.pause());
    } else if (_musicEnabled) {
      if (_musicStarted) {
        unawaited(_musicPlayer?.resume());
      } else {
        unawaited(unlockAndStartMusic());
      }
    }
  }

  void _playSfx(_SfxKind kind) {
    if (_disposed || !_soundEnabled || !_enablePlayers) return;
    final cached = _sfxSources[kind];
    if (cached != null) {
      _dispatchSfxSource(cached);
      return;
    }

    final prewarm = _sfxPrewarmFuture;
    if (prewarm != null) {
      unawaited(
        prewarm.then((_) {
          if (_disposed || !_soundEnabled) return;
          final source = _sfxSources[kind];
          if (source != null) _dispatchSfxSource(source);
        }),
      );
    }
  }

  void _dispatchSfxSource(BytesSource source) {
    if (_disposed || !_soundEnabled || !_enablePlayers || _sfxPlayers.isEmpty) return;
    final player = _sfxPlayers[_nextSfxPlayerIdx];
    _nextSfxPlayerIdx = (_nextSfxPlayerIdx + 1) % _sfxPlayers.length;
    final vol = _soundVolume * 0.75;
    unawaited(() async {
      try {
        await player.stop();
        await player.setVolume(vol);
        await player.play(source);
      } catch (_) {
        // Ignore transient platform audio errors cleanly
      }
    }());
  }

  @override
  void playTap() => _playSfx(_SfxKind.tap);

  @override
  void playMapInteract() => _playSfx(_SfxKind.mapInteract);

  @override
  void playSelectKhan() => _playSfx(_SfxKind.selectKhan);

  @override
  void playSwap() => _playSfx(_SfxKind.swap);

  @override
  void playSnap() => _playSfx(_SfxKind.snap);

  @override
  void playUnlock() => _playSfx(_SfxKind.unlock);

  @override
  void playStarAndMedal() => _playSfx(_SfxKind.starMedal);

  @override
  void playVictory() {
    if (_disposed || !_soundEnabled) return;
    _victoryTimer?.cancel();
    _playSfx(_SfxKind.victory);
    _victoryTimer = Timer(const Duration(milliseconds: 520), () {
      _victoryTimer = null;
      playStarAndMedal();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _victoryTimer?.cancel();
    _victoryTimer = null;
    unawaited(_musicPlayer?.dispose());
    for (final p in _sfxPlayers) {
      unawaited(p.dispose());
    }
  }
}
