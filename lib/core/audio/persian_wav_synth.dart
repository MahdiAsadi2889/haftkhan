import 'dart:math' as math;
import 'dart:typed_data';

class SynthToneSegment {
  const SynthToneSegment({
    required this.frequencyHz,
    required this.durationSec,
    this.startOffsetSec = 0.0,
    this.amplitude = 0.25,
    this.waveform = SynthWaveform.triangle,
  });

  final double frequencyHz;
  final double durationSec;
  final double startOffsetSec;
  final double amplitude;
  final SynthWaveform waveform;
}

enum SynthWaveform { sine, triangle, sawPluck }

class PersianWavSynth {
  const PersianWavSynth._();

  static const int sampleRate = 22050;

  // Dastgah-e Chahargah / Homayoun phrase matching web SoundEngine verbatim
  static const List<double?> tanburPhrase = [
    293.66, null, 440.0, 392.0,
    369.99, 392.0, 440.0, null,
    466.16, 440.0, 392.0, 369.99,
    311.13, 369.99, 293.66, null,
    293.66, 440.0, 587.33, null,
    554.37, 466.16, 440.0, 392.0,
    369.99, 440.0, 392.0, 311.13,
    293.66, null, 293.66, null,
  ];

  static const List<double> bassRoots = [146.83, 146.83, 155.56, 146.83];

  static Uint8List synthesizeSegments(List<SynthToneSegment> segments) {
    var totalDuration = 0.1;
    for (final s in segments) {
      final end = s.startOffsetSec + s.durationSec;
      if (end > totalDuration) totalDuration = end;
    }

    final totalSamples = (totalDuration * sampleRate).ceil();
    final mix = Float64List(totalSamples);

    for (final seg in segments) {
      final startSample = (seg.startOffsetSec * sampleRate).round();
      final lenSamples = math.max(1, (seg.durationSec * sampleRate).round());
      final attackSamples = math.max(1, (0.012 * sampleRate).round());

      for (var i = 0; i < lenSamples; i++) {
        final idx = startSample + i;
        if (idx < 0 || idx >= totalSamples) continue;

        final t = i / sampleRate;
        final phase = t * seg.frequencyHz * 2 * math.pi;
        double wave;
        switch (seg.waveform) {
          case SynthWaveform.sine:
            wave = math.sin(phase);
          case SynthWaveform.triangle:
            wave = (2 / math.pi) * math.asin(math.sin(phase));
          case SynthWaveform.sawPluck:
            final norm = (t * seg.frequencyHz) % 1.0;
            final saw = 2.0 * norm - 1.0;
            final shimmer = (2 / math.pi) * math.asin(math.sin(phase * 1.003));
            wave = 0.55 * saw + 0.45 * shimmer;
        }

        final env = i < attackSamples
            ? i / attackSamples
            : math.exp(-4.2 * (i - attackSamples) / lenSamples);

        mix[idx] += wave * env * seg.amplitude;
      }
    }

    return _encodePcm16Wav(mix);
  }

  /// Pre-renders one seamless 32-step (~10.88s) Persian epic loop with Tanbur, Dohol & Drone strings.
  static Uint8List buildEpicBackgroundLoopWav() {
    const stepSec = 0.34;
    final totalDuration = tanburPhrase.length * stepSec;
    final totalSamples = (totalDuration * sampleRate).ceil();
    final mix = Float64List(totalSamples);
    final rng = math.Random(42);

    // 1. Orchestral drone & Dohol pulse every bar
    for (var step = 0; step < tanburPhrase.length; step++) {
      final stepStart = step * stepSec;
      final startIdx = (stepStart * sampleRate).round();

      if (step % 8 == 0) {
        final barIdx = (step ~/ 8) % bassRoots.length;
        final root = bassRoots[barIdx];
        final dur = stepSec * 8;
        final len = (dur * sampleRate).round();
        for (var i = 0; i < len; i++) {
          final idx = startIdx + i;
          if (idx >= totalSamples) break;
          final t = i / sampleRate;
          final env = (i < 9000 ? i / 9000 : 1.0) *
              (i > len - 11000 ? math.max(0.0, (len - i) / 11000) : 1.0);
          final pad = math.sin(2 * math.pi * root * t) * 0.10 +
              math.sin(2 * math.pi * root * 1.5 * t) * 0.055 +
              math.sin(2 * math.pi * root * 2.0 * t) * 0.04;
          mix[idx] += pad * env;
        }
      }

      // Dohol bass drum accent (beats 0, 3, 6)
      if (step % 8 == 0 || step % 8 == 3 || step % 8 == 6) {
        final accent = step % 8 == 0 ? 1.0 : 0.7;
        final durSamples = (0.26 * sampleRate).round();
        for (var i = 0; i < durSamples; i++) {
          final idx = startIdx + i;
          if (idx >= totalSamples) break;
          final t = i / sampleRate;
          final freq = 118.0 - 66.0 * math.min(1.0, t / 0.14);
          final env = math.exp(-t * 14.0) * 0.24 * accent;
          mix[idx] += math.sin(2 * math.pi * freq * t) * env;
        }
      }

      // Daf frame drum crisp transient
      if (step % 4 == 2 || step % 2 == 1) {
        final isSnap = step % 4 == 2;
        final durSamples = ((isSnap ? 0.08 : 0.11) * sampleRate).round();
        for (var i = 0; i < durSamples; i++) {
          final idx = startIdx + i;
          if (idx >= totalSamples) break;
          final t = i / sampleRate;
          final noise = (rng.nextDouble() * 2 - 1);
          final env = math.exp(-t * (isSnap ? 36.0 : 24.0)) * (isSnap ? 0.075 : 0.05);
          mix[idx] += noise * env;
        }
      }

      // Tanbur plucked melody
      final note = tanburPhrase[step];
      if (note != null) {
        final durSamples = (0.68 * sampleRate).round();
        for (var i = 0; i < durSamples; i++) {
          final idx = startIdx + i;
          if (idx >= totalSamples) break;
          final t = i / sampleRate;
          final s1 = (2 / math.pi) * math.asin(math.sin(2 * math.pi * note * t));
          final s2 = math.sin(2 * math.pi * note * 1.003 * t);
          final harmonic = math.sin(4 * math.pi * note * t) * 0.25;
          final env = (i < 250 ? i / 250 : math.exp(-t * 5.4));
          mix[idx] += (s1 * 0.55 + s2 * 0.35 + harmonic) * env * 0.16;
        }
      }
    }

    return _encodePcm16Wav(mix);
  }

  static Uint8List _encodePcm16Wav(Float64List samples) {
    final byteLength = samples.length * 2;
    final data = ByteData(44 + byteLength);

    void writeAscii(int offset, String text) {
      for (var i = 0; i < text.length; i++) {
        data.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    data.setUint32(4, 36 + byteLength, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    data.setUint32(16, 16, Endian.little); // PCM header size
    data.setUint16(20, 1, Endian.little); // PCM format
    data.setUint16(22, 1, Endian.little); // Mono
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(28, sampleRate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    data.setUint32(40, byteLength, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      final clamped = samples[i].clamp(-0.98, 0.98);
      data.setInt16(44 + i * 2, (clamped * 32767).round(), Endian.little);
    }

    return data.buffer.asUint8List();
  }
}
