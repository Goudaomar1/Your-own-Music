import 'dart:io';

import 'package:image/image.dart' as img;

const _source = 'assets/icon/app_icon.png';

void main() {
  final source = img.decodePng(File(_source).readAsBytesSync());
  if (source == null || source.width != source.height) {
    stderr.writeln('Expected a square PNG at $_source');
    exit(1);
  }

  _writePng('assets/icon/app_icon_legacy.png', _resize(source, 1024));
  // flutter_launcher_icons applies another 16% inset on each side. This
  // padding keeps the rounded gold border inside Android's circular safe zone.
  _writePng(
    'assets/icon/app_icon_foreground.png',
    _inset(source, 1024, 728, img.ColorRgba8(0, 0, 0, 0)),
  );

  _writePng('web/favicon.png', _resize(source, 32));
  for (final size in [192, 512]) {
    _writePng('web/icons/Icon-$size.png', _resize(source, size));
    _writePng(
      'web/icons/Icon-maskable-$size.png',
      _inset(source, size, (size * .64).round(), source.getPixel(0, 0)),
    );
  }

  final windowsIcons = [
    for (final size in [16, 24, 32, 48, 64, 128, 256]) _resize(source, size),
  ];
  File('windows/runner/resources/app_icon.ico')
      .writeAsBytesSync(img.IcoEncoder().encodeImages(windowsIcons));
}

img.Image _resize(img.Image source, int size) => img.copyResize(
      source,
      width: size,
      height: size,
      interpolation: img.Interpolation.average,
    );

img.Image _inset(
    img.Image source, int size, int artSize, img.Color background) {
  final canvas = img.Image(width: size, height: size, numChannels: 4);
  img.fill(canvas, color: background);
  final offset = (size - artSize) ~/ 2;
  return img.compositeImage(
    canvas,
    _resize(source, artSize),
    dstX: offset,
    dstY: offset,
  );
}

void _writePng(String path, img.Image image) {
  File(path).writeAsBytesSync(img.encodePng(image));
}
