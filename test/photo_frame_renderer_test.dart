import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framestudio/photo_frame_renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'hidden logos omit brand text and graphics while preserving EXIF',
    () async {
      final sourceRecorder = ui.PictureRecorder();
      Canvas(sourceRecorder).drawColor(Colors.blue, BlendMode.src);
      final sourcePicture = sourceRecorder.endRecording();
      final source = await sourcePicture.toImage(500, 300);
      sourcePicture.dispose();
      addTearDown(source.dispose);
      final logoRecorder = ui.PictureRecorder();
      Canvas(logoRecorder).drawColor(Colors.green, BlendMode.src);
      final logo = logoRecorder.endRecording();
      addTearDown(logo.dispose);

      for (final kind in [
        'blur',
        'watermarkBlur',
        'inGraph',
        'bottom',
        'doubleBottom',
        'watermark',
        'logo',
        'avatar',
        'internalAvatar',
        'vivo',
      ]) {
        Future<int> render(
          LogoDisplayMode mode,
          String brand,
          String row,
        ) async {
          final config = FrameRenderConfig(
            kind: kind,
            brand: brand,
            brandIcon: Icons.camera_alt,
            logoMode: mode,
            logoColorMode: LogoColorMode.brandColor,
            brandLine: row,
            dataLine: 'ISO800',
            username: 'PatFang',
            logoColor: Colors.black,
            metaColor: Colors.black,
            shadowColor: Colors.black,
            borderColor: Colors.white,
            radius: 0,
            logoSize: 36,
            metaSize: 14,
            blur: 7,
            border: 60,
            bottom: 80,
            shadowSize: 0,
            shadowDeep: 0,
            colorCount: 1,
            palette: const [Colors.blue],
          );
          final metrics = PhotoFrameRenderer.metricsFor(source, config);
          final recorder = ui.PictureRecorder();
          PhotoFrameRenderer(
            image: source,
            avatar: source,
            brandLogo: logo,
            brandLogoSize: const Size(20, 20),
            config: config,
          ).paint(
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
          output.dispose();
          return Object.hashAll(rgba!.buffer.asUint8List());
        }

        final hidden = await render(LogoDisplayMode.none, 'Sony', 'MODEL');
        expect(
          hidden,
          await render(LogoDisplayMode.none, 'Canon', 'MODEL'),
          reason: '$kind must hide brand text',
        );
        for (final mode in [
          LogoDisplayMode.text,
          LogoDisplayMode.icon,
          LogoDisplayMode.textAndIcon,
        ]) {
          expect(
            hidden,
            isNot(await render(mode, 'Sony', 'MODEL')),
            reason: '$kind must remove the $mode logo',
          );
        }
        if (kind != 'vivo') {
          expect(
            hidden,
            isNot(await render(LogoDisplayMode.none, 'Sony', '')),
            reason: '$kind must keep EXIF visible with the logo hidden',
          );
        }
      }
    },
  );

  test('export pixel ratio preserves source long-edge resolution', () async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 2000, 1000),
      Paint()..color = Colors.black,
    );
    final picture = recorder.endRecording();
    final source = await picture.toImage(2000, 1000);
    picture.dispose();
    addTearDown(source.dispose);

    expect(PhotoFrameRenderer.exportPixelRatioFor(source), 4.0);
  });

  for (final kind in ['blur', 'watermarkBlur']) {
    test('$kind PNG edges retain photo color and full opacity', () async {
      const color = Color(0xFF2060A0);
      final sourceRecorder = ui.PictureRecorder();
      Canvas(
        sourceRecorder,
      ).drawRect(const Rect.fromLTWH(0, 0, 97, 71), Paint()..color = color);
      final sourcePicture = sourceRecorder.endRecording();
      final source = await sourcePicture.toImage(97, 71);
      sourcePicture.dispose();
      addTearDown(source.dispose);

      final config = FrameRenderConfig(
        kind: kind,
        brand: 'Nikon',
        brandIcon: Icons.camera_alt_rounded,
        logoMode: LogoDisplayMode.text,
        logoColorMode: LogoColorMode.monochrome,
        brandLine: '',
        dataLine: '',
        username: '',
        logoColor: color,
        metaColor: color,
        shadowColor: Colors.black,
        borderColor: Colors.white,
        radius: 30,
        logoSize: 0,
        metaSize: 0,
        blur: 7,
        border: 60,
        bottom: 22,
        shadowSize: 0,
        shadowDeep: 0,
        colorCount: 1,
        palette: const [color],
      );
      final metrics = PhotoFrameRenderer.metricsFor(source, config);
      final width = (metrics.canvasWidth * 3).round();
      final height = (metrics.canvasHeight * 3).round();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(3.0, 3.0);
      PhotoFrameRenderer(
        image: source,
        avatar: null,
        config: config,
      ).paint(canvas, Size(metrics.canvasWidth, metrics.canvasHeight));
      final picture = recorder.endRecording();
      final rendered = await picture.toImage(width, height);
      picture.dispose();
      addTearDown(rendered.dispose);
      final png = await rendered.toByteData(format: ui.ImageByteFormat.png);
      final codec = await ui.instantiateImageCodec(png!.buffer.asUint8List());
      final decoded = (await codec.getNextFrame()).image;
      codec.dispose();
      addTearDown(decoded.dispose);
      final rgba = await decoded.toByteData(format: ui.ImageByteFormat.rawRgba);

      void check(int x, int y) {
        final offset = (y * width + x) * 4;
        expect(
          rgba!.getUint8(offset + 3),
          255,
          reason: '$kind alpha at ($x,$y)',
        );
        for (final (channel, expected) in [(0, 32), (1, 96), (2, 160)]) {
          expect(
            rgba.getUint8(offset + channel),
            closeTo(expected, 1),
            reason: '$kind color at ($x,$y)',
          );
        }
      }

      for (var x = 0; x < width; x += 7) {
        check(x, 0);
      }
      for (var y = 0; y < (height * .8).round(); y += 7) {
        check(0, y);
        check(width - 1, y);
      }
    });
  }
}
