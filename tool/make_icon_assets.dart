import 'dart:io';

import 'package:image/image.dart' as img;

const navyR = 2, navyG = 22, navyB = 75;

void main() {
  final bytes = File('assets/icon/app_icon.png').readAsBytesSync();
  final src = img.decodePng(bytes);
  if (src == null) {
    stderr.writeln('Failed to decode assets/icon/app_icon.png');
    exit(1);
  }

  final fg = img.Image(width: 1024, height: 1024, numChannels: 4);
  img.fill(fg, color: img.ColorRgba8(0, 0, 0, 0));
  final fgArt = img.copyResize(
    src,
    width: 660,
    height: 660,
    interpolation: img.Interpolation.cubic,
  );
  img.compositeImage(fg, fgArt, dstX: (1024 - 660) ~/ 2, dstY: (1024 - 660) ~/ 2);
  File('assets/icon/app_icon_foreground.png')
      .writeAsBytesSync(img.encodePng(fg));

  final legacy = img.Image(width: 1024, height: 1024, numChannels: 4);
  img.fill(legacy, color: img.ColorRgb8(navyR, navyG, navyB));
  final legacyArt = img.copyResize(
    src,
    width: 820,
    height: 820,
    interpolation: img.Interpolation.cubic,
  );
  img.compositeImage(
      legacy, legacyArt, dstX: (1024 - 820) ~/ 2, dstY: (1024 - 820) ~/ 2);
  File('assets/icon/app_icon_legacy.png').writeAsBytesSync(img.encodePng(legacy));

  stdout.writeln('foreground: 1024x1024 padded transparent');
  stdout.writeln('legacy: 1024x1024 navy #02164B full bleed');
}
