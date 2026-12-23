import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framestudio/photo_frame_renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all text templates render both configured EXIF rows', () async {
    final font = FontLoader('DingTalk')
      ..addFont(rootBundle.load('assets/fonts/DingTalkJinBuTi.ttf'));
    await font.load();
    final bytes = await rootBundle.load(
      'assets/examples/方添拍摄-20261002-2-10.jpg',
    );
    final codec = await ui.instantiateImageCodec(
      bytes.buffer.asUint8List(),
      targetWidth: 500,
    );
    final source = (await codec.getNextFrame()).image;
    codec.dispose();
    addTearDown(source.dispose);
    final sheetRecorder = ui.PictureRecorder();
    final sheet = Canvas(sheetRecorder);
    final kinds = [
      'blur',
      'watermarkBlur',
      'inGraph',
      'bottom',
      'doubleBottom',
      'watermark',
      'logo',
      'avatar',
      'internalAvatar',
    ];
    for (var index = 0; index < kinds.length; index++) {
      final kind = kinds[index];
      final hashes = <int>[];
      for (var variant = 0; variant < 3; variant++) {
        final config = FrameRenderConfig(
          kind: kind,
          brand: 'Sony',
          brandIcon: Icons.camera_alt,
          logoMode: LogoDisplayMode.text,
          logoColorMode: LogoColorMode.monochrome,
          brandLine: variant == 1 ? '' : 'ILCE-6500   E 28-200mm F2.8-5.6',
          dataLine: variant == 2
              ? ''
              : '42mm   f4   1/80s   ISO100   2026/10/15 12:34:56',
          username: 'PatFang',
          logoColor: Colors.white,
          metaColor: Colors.white,
          shadowColor: Colors.black,
          borderColor: Colors.white,
          radius: 2,
          logoSize: 17,
          metaSize: 12,
          blur: 7,
          border: 60,
          bottom: 75,
          shadowSize: 0,
          shadowDeep: 0,
          colorCount: 1,
          palette: const [Colors.blue],
        );
        final metrics = PhotoFrameRenderer.metricsFor(source, config);
        final recorder = ui.PictureRecorder();
        PhotoFrameRenderer(image: source, avatar: source, config: config).paint(
          Canvas(recorder),
          Size(metrics.canvasWidth, metrics.canvasHeight),
        );
        final picture = recorder.endRecording();
        final output = await picture.toImage(
          metrics.canvasWidth.ceil(),
          metrics.canvasHeight.ceil(),
        );
        picture.dispose();
        final rgba = await output.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        hashes.add(Object.hashAll(rgba!.buffer.asUint8List()));
        if (variant == 0) {
          sheet.drawImage(
            output,
            Offset((index % 2) * 580.0, (index ~/ 2) * 530.0),
            Paint(),
          );
        }
        output.dispose();
      }
      expect(
        hashes[0],
        isNot(hashes[1]),
        reason: '$kind must render brand-row fields',
      );
      expect(
        hashes[0],
        isNot(hashes[2]),
        reason: '$kind must render data-row fields',
      );
    }
    final picture = sheetRecorder.endRecording();
    if (Platform.environment['FRAMESTUDIO_RENDER_QA'] == '1') {
      final output = await picture.toImage(1160, 2650);
      final png = await output.toByteData(format: ui.ImageByteFormat.png);
      File(
        'Problems/exif_render_qa.png',
      ).writeAsBytesSync(png!.buffer.asUint8List());
      output.dispose();
    }
    picture.dispose();
  });
}
