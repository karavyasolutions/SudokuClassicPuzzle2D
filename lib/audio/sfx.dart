import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Quiet, satisfying feedback (PDF section 7). Every sound is synthesised here
/// so the app ships with 100% original audio and no external files.
class Sfx {
  Sfx._();
  static final Sfx instance = Sfx._();

  static const _rate = 22050;
  final Map<String, String> _files = {};
  final List<AudioPlayer> _pool = [];
  int _next = 0;
  AudioPlayer? _music;
  bool _ready = false;

  bool soundOn = true;
  bool musicOn = true;
  bool hapticsOn = true;
  bool _musicWanted = false;
  bool _ducked = false;

  Future<void> init() async {
    if (_ready) return;
    try {
      final dir = await getTemporaryDirectory();
      Future<void> write(String name, Float64List samples) async {
        final f = File('${dir.path}/sfx_$name.wav');
        await f.writeAsBytes(_wav(samples), flush: true);
        _files[name] = f.path;
      }

      await write('tick', _tone([1800], 0.025, vol: 0.18));
      for (var d = 1; d <= 9; d++) {
        await write('pop$d', _pop(520 + d * 28.0));
      }
      await write('bup', _tone([196, 160], 0.16, vol: 0.35));
      await write('chime', _arp([659.3, 784.0, 987.8], 0.09, 0.35));
      await write('sparkle', _arp([1568, 2093, 1760, 2349], 0.045, 0.22, vol: 0.18));
      await write('jingle', _arp([523.3, 659.3, 784.0, 1046.5, 784.0, 1046.5], 0.11, 0.5));
      await write('star', _arp([880, 1318.5], 0.07, 0.25));
      await write('coin', _arp([1318.5, 1975.5], 0.055, 0.2, vol: 0.2));
      await write('reward', _arp([784.0, 987.8, 1174.7, 1568.0, 1975.5, 2349.3], 0.07, 0.55, vol: 0.22));
      await write('whoosh', _whoosh());
      await write('adopen', _arp([523.3, 784.0], 0.08, 0.2, vol: 0.18));
      await write('music', _music32());
      for (var i = 0; i < 6; i++) {
        final p = AudioPlayer();
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        _pool.add(p);
      }
      _ready = true;
      if (_musicWanted) await startMusic();
    } catch (_) {
      // Audio is optional; the game works silently if the device refuses.
    }
  }

  // ------------------------------------------------------------------ playback

  Future<void> _play(String name, {double volume = 1}) async {
    if (!soundOn || !_ready) return;
    final path = _files[name];
    if (path == null) return;
    final p = _pool[_next];
    _next = (_next + 1) % _pool.length;
    try {
      await p.stop();
      await p.play(DeviceFileSource(path), volume: volume);
    } catch (_) {}
  }

  void tick() => _play('tick', volume: 0.6);
  void place(int digit) => _play('pop$digit');
  void chime() => _play('chime');
  void sparkle() => _play('sparkle');
  void jingle() => _play('jingle');
  void star() => _play('star');

  /// One coin landing in the wallet.
  void coin() => _play('coin', volume: 0.8);

  /// Fanfare when a reward (such as the 10 ad coins) is granted.
  void reward() {
    _play('reward');
    if (hapticsOn) HapticFeedback.mediumImpact();
  }

  /// Coins bursting out before they fly to the wallet.
  void whoosh() => _play('whoosh', volume: 0.7);

  /// Soft cue before a rewarded ad opens.
  void adOpen() => _play('adopen');

  void mistake() {
    _play('bup');
    if (hapticsOn) HapticFeedback.vibrate();
  }

  void tap() {
    if (hapticsOn) HapticFeedback.selectionClick();
  }

  void press() {
    if (hapticsOn) HapticFeedback.lightImpact();
  }

  Future<void> startMusic() async {
    _musicWanted = true;
    if (!_ready || !musicOn) return;
    try {
      _music ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      if (_music!.state == PlayerState.playing) return;
      await _music!.setVolume(0);
      await _music!.play(DeviceFileSource(_files['music']!));
      // Fade in.
      for (var i = 1; i <= 10; i++) {
        await Future.delayed(const Duration(milliseconds: 120));
        await _music?.setVolume((_ducked ? 0.06 : 0.22) * i / 10);
      }
    } catch (_) {}
  }

  Future<void> stopMusic() async {
    _musicWanted = false;
    try {
      await _music?.pause();
    } catch (_) {}
  }

  void setMusic(bool on) {
    musicOn = on;
    if (on) {
      _musicWanted = true;
      startMusic();
    } else {
      _music?.pause();
    }
  }

  /// Ducks music while the game is paused.
  void duck(bool d) {
    _ducked = d;
    _music?.setVolume(d ? 0.06 : 0.22);
  }

  void appPaused() => _music?.pause();

  void appResumed() {
    if (_musicWanted && musicOn) _music?.resume();
  }

  // ---------------------------------------------------------------- synthesis

  static Float64List _tone(List<double> freqs, double dur, {double vol = 0.4}) {
    final n = (dur * _rate).round();
    final out = Float64List(n);
    for (var i = 0; i < n; i++) {
      final t = i / _rate;
      final f = freqs.length == 1 ? freqs[0] : freqs[0] + (freqs[1] - freqs[0]) * (i / n);
      final env = min(1.0, i / 60) * pow(1 - i / n, 2);
      out[i] = sin(2 * pi * f * t) * env * vol;
    }
    return out;
  }

  static Float64List _pop(double f) {
    const dur = 0.09;
    final n = (dur * _rate).round();
    final out = Float64List(n);
    for (var i = 0; i < n; i++) {
      final t = i / _rate;
      final env = min(1.0, i / 40) * exp(-t * 38);
      final freq = f * (1 + 0.6 * exp(-t * 60));
      out[i] = (sin(2 * pi * freq * t) + 0.25 * sin(4 * pi * freq * t)) * env * 0.45;
    }
    return out;
  }

  static Float64List _arp(List<double> notes, double step, double tail, {double vol = 0.3}) {
    final total = notes.length * step + tail;
    final n = (total * _rate).round();
    final out = Float64List(n);
    for (var k = 0; k < notes.length; k++) {
      final start = (k * step * _rate).round();
      for (var i = start; i < n; i++) {
        final t = (i - start) / _rate;
        final env = min(1.0, (i - start) / 50) * exp(-t * 6);
        out[i] += (sin(2 * pi * notes[k] * t) + 0.3 * sin(4 * pi * notes[k] * t)) * env * vol;
      }
    }
    return out;
  }

  /// Short airy noise sweep (coins taking off).
  static Float64List _whoosh() {
    const dur = 0.32;
    final n = (dur * _rate).round();
    final out = Float64List(n);
    final rng = Random(3);
    var lp = 0.0;
    for (var i = 0; i < n; i++) {
      final x = i / n;
      final cutoff = 0.04 + 0.30 * sin(pi * x); // rises then falls
      lp += cutoff * ((rng.nextDouble() * 2 - 1) - lp);
      out[i] = lp * sin(pi * x) * 0.5;
    }
    return out;
  }

  /// A calm 70 BPM pentatonic music-box loop (about 27 s).
  static Float64List _music32() {
    const bpm = 70.0;
    const beat = 60 / bpm;
    const scale = [261.6, 293.7, 329.6, 392.0, 440.0, 523.3, 587.3, 659.3];
    const melody = [
      0, 2, 4, 3, 2, 4, 5, 4, 3, 2, 1, 2, 4, 2, 1, 0, //
      2, 4, 5, 7, 6, 5, 4, 2, 3, 4, 2, 1, 0, 1, 2, 0,
    ];
    const bass = [130.8, 110.0, 98.0, 130.8, 110.0, 87.3, 98.0, 130.8];
    final total = melody.length * beat;
    final n = (total * _rate).round();
    final out = Float64List(n);
    void note(double f, double at, double len, double vol) {
      final s = (at * _rate).round();
      final e = min(n, s + (len * _rate).round());
      for (var i = s; i < e; i++) {
        final t = (i - s) / _rate;
        final env = min(1.0, (i - s) / 200) * exp(-t * 2.2);
        out[i] += (sin(2 * pi * f * t) + 0.2 * sin(4 * pi * f * t) + 0.08 * sin(6 * pi * f * t)) * env * vol;
      }
    }

    for (var k = 0; k < melody.length; k++) {
      note(scale[melody[k]], k * beat, beat * 2.5, 0.22);
    }
    for (var k = 0; k < bass.length; k++) {
      note(bass[k], k * beat * 4, beat * 4, 0.16);
    }
    // Soft fade at the loop seam.
    for (var i = 0; i < 2000 && i < n; i++) {
      out[n - 1 - i] *= i / 2000;
      out[i] *= i / 2000;
    }
    return out;
  }

  static Uint8List _wav(Float64List s) {
    final data = ByteData(44 + s.length * 2);
    void str(int o, String v) {
      for (var i = 0; i < v.length; i++) {
        data.setUint8(o + i, v.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    data.setUint32(4, 36 + s.length * 2, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, 1, Endian.little);
    data.setUint32(24, _rate, Endian.little);
    data.setUint32(28, _rate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    str(36, 'data');
    data.setUint32(40, s.length * 2, Endian.little);
    for (var i = 0; i < s.length; i++) {
      data.setInt16(44 + i * 2, (s[i].clamp(-1.0, 1.0) * 32000).round(), Endian.little);
    }
    return data.buffer.asUint8List();
  }
}
