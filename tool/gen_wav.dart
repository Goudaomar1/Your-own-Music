import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

void makeWav(String path, double freq, int seconds) {
  const rate = 22050;
  final samples = rate * seconds;
  final data = ByteData(44 + samples * 2);
  final bytes = data.buffer.asUint8List();
  void str(int offset, String s) => bytes.setRange(offset, offset + s.length, ascii.encode(s));
  str(0, 'RIFF');
  data.setUint32(4, 36 + samples * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, samples * 2, Endian.little);
  for (var i = 0; i < samples; i++) {
    final amp = 12000 * min(1.0, (samples - i) / (rate * 0.2));
    final v = amp * sin(2 * pi * freq * i / rate);
    data.setInt16(44 + i * 2, v.round(), Endian.little);
  }
  File(path).writeAsBytesSync(bytes);
}

void main() {
  final dir = Platform.environment['TEMP']! + r'\opencode\testmusic';
  Directory(dir).createSync(recursive: true);
  makeWav('$dir\\Neon Skyline.mp3.wav', 440, 6);
  makeWav('$dir\\Midnight Drive.mp3.wav', 550, 6);
  makeWav('$dir\\Solar Wind.mp3.wav', 660, 6);
  stdout.writeln('done');
}
