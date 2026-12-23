import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:framestudio/main.dart';
import 'package:framestudio/photo_frame_renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('NotoSansSC')
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC.ttf'));
    await font.load();
  });

  for (final size in [const Size(1400, 900), const Size(834, 1194)]) {
    testWidgets('preview stays visible while controls scroll at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const FrameStudioApp());
      await tester.pumpAndSettle();
      final preview = find.byKey(const ValueKey('preview-scroll'));
      final controls = find.byKey(const ValueKey('controls-scroll'));
      final heading = find.descendant(of: preview, matching: find.text('背景模糊'));
      final before = tester.getTopLeft(heading);
      final controlsState = tester.state<ScrollableState>(
        find.descendant(of: controls, matching: find.byType(Scrollable)).first,
      );
      await tester.drag(controls, const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(controlsState.position.pixels, greaterThan(0));
      expect(tester.getTopLeft(heading), before);
      await tester.ensureVisible(find.text('保存当前图片', skipOffstage: false));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(heading), before);
      expect(
        tester.getRect(preview).contains(tester.getCenter(heading)),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }

  FrameRenderConfig previewConfig(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint, skipOffstage: false))
      .map((widget) => widget.painter)
      .whereType<PhotoFrameRenderer>()
      .single
      .config;

  Future<void> waitForPreview(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      if (tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .any((widget) => widget.painter is PhotoFrameRenderer)) {
        return;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }
    fail('Preview did not load');
  }

  Future<void> loadEditor(WidgetTester tester) async {
    await tester.pumpWidget(const FrameStudioApp());
    await tester.pumpAndSettle();
    await waitForPreview(tester);
  }

  for (final (size, kind) in [
    (const Size(1400, 1000), PointerDeviceKind.mouse),
    (const Size(360, 740), PointerDeviceKind.touch),
  ]) {
    testWidgets('whole EXIF row follows $kind and reorders across groups', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await loadEditor(tester);
      Finder handle(String name) =>
          find.byKey(ValueKey('exif-drag-$name'), skipOffstage: false);
      final input = find.byKey(
        const ValueKey('exif-value-iso'),
        skipOffstage: false,
      );
      final check = find.byKey(
        const ValueKey('exif-field-iso'),
        skipOffstage: false,
      );
      await Scrollable.ensureVisible(tester.element(input), alignment: .77);
      await tester.pumpAndSettle();
      await tester.enterText(input, 'ISO640');
      await tester.pumpAndSettle();
      final start = tester.getCenter(handle('iso'));
      final target = tester.getCenter(handle('lens'));
      final textY = tester.getCenter(input).dy;
      final boxY = tester.getCenter(check).dy;
      final gesture = await tester.startGesture(start, kind: kind);
      await gesture.moveBy(const Offset(0, -25));
      await tester.pump();
      await gesture.moveTo(Offset(start.dx, target.dy + 6));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      expect(
        tester.getCenter(input).dy - textY,
        closeTo(target.dy + 6 - start.dy, 2),
      );
      expect(
        tester.getCenter(check).dy - boxY,
        closeTo(target.dy + 6 - start.dy, 2),
      );
      expect(tester.getCenter(handle('lens')).dy, greaterThan(target.dy));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(previewConfig(tester).brandLine, contains('ILCE-6500   ISO640'));
      expect(previewConfig(tester).dataLine, isNot(contains('ISO640')));
      expect(tester.widget<Checkbox>(check).value, isTrue);
      expect(tester.widget<TextField>(input).controller!.text, 'ISO640');
      final delta =
          tester.getCenter(handle('model')) - tester.getCenter(handle('iso'));
      await tester.drag(handle('iso'), delta, kind: kind);
      await tester.pumpAndSettle();
      expect(previewConfig(tester).brandLine, startsWith('ISO640   ILCE-6500'));
    });
  }

  testWidgets('phone drag scrolls to the last EXIF slot across the divider', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await loadEditor(tester);
    final handle = find.byKey(
      const ValueKey('exif-drag-model'),
      skipOffstage: false,
    );
    await Scrollable.ensureVisible(tester.element(handle), alignment: .18);
    await tester.pumpAndSettle();
    final position = Scrollable.of(tester.element(handle)).position;
    final before = position.pixels;
    final start = tester.getCenter(handle);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.moveTo(Offset(start.dx, 563));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 24));
    }
    expect(position.pixels, greaterThan(before));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(previewConfig(tester).brandLine, isNot(contains('ILCE-6500')));
    expect(previewConfig(tester).dataLine, endsWith('ILCE-6500'));
  });

  testWidgets('EXIF edits and reset reach the preview', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await loadEditor(tester);
    expect(previewConfig(tester).brandLine, contains('ILCE-6500'));
    expect(previewConfig(tester).dataLine, contains('ISO100'));
    final isoInput = find.byKey(const ValueKey('exif-value-iso'));
    await tester.ensureVisible(isoInput);
    await tester.enterText(isoInput, 'ISO800');
    await tester.pumpAndSettle();
    expect(previewConfig(tester).dataLine, contains('ISO800'));
    expect(find.byKey(const ValueKey('exif-row-iso')), findsNothing);
    expect(find.byKey(const ValueKey('exif-earlier-iso')), findsNothing);
    expect(find.byKey(const ValueKey('exif-later-iso')), findsNothing);
    expect(find.text('默认读取照片信息，可直接修改显示文字（含单位）。箭头调整同行顺序。'), findsNothing);
    expect(
      find.byKey(const ValueKey('exif-row-target-brand'), skipOffstage: false),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('exif-drag-iso')), findsOneWidget);
    final restore = find.byTooltip('恢复读取的ISO');
    await tester.ensureVisible(restore);
    await tester.pumpAndSettle();
    await tester.tap(restore);
    await tester.pumpAndSettle();
    expect(previewConfig(tester).dataLine, contains('ISO100'));
    await tester.enterText(isoInput, '');
    await tester.pumpAndSettle();
    expect(previewConfig(tester).brandLine, isNot(contains('ISO')));
    await tester.enterText(isoInput, 'ISO3200 手动');
    await tester.pumpAndSettle();
    expect(previewConfig(tester).dataLine, contains('ISO3200 手动'));
    final otherPhoto = find.text('水印模糊').first;
    await tester.ensureVisible(otherPhoto);
    await tester.pumpAndSettle();
    await tester.tap(otherPhoto);
    await tester.pumpAndSettle();
    await waitForPreview(tester);
    expect(find.text('水印模糊'), findsNWidgets(2));
    expect(tester.widget<TextField>(isoInput).controller!.text, 'ISO1600');
    final originalPhoto = find.text('背景模糊').first;
    await tester.ensureVisible(originalPhoto);
    await tester.pumpAndSettle();
    await tester.tap(originalPhoto);
    await tester.pumpAndSettle();
    await waitForPreview(tester);
    expect(tester.widget<TextField>(isoInput).controller!.text, 'ISO3200 手动');
    expect(find.byKey(const ValueKey('exif-drag-iso')), findsOneWidget);
  });

  testWidgets('editor loads with the default template', (tester) async {
    await tester.pumpWidget(const FrameStudioApp());
    await tester.pumpAndSettle();

    expect(find.text('FrameStudio'), findsOneWidget);
    expect(find.text('背景模糊'), findsWidgets);
    expect(find.text('调整参数'), findsOneWidget);
    expect(find.text('离线版 · V1.0'), findsNothing);
    expect(find.text('查看使用提示'), findsNothing);
    expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
    expect(find.text('照片信息（EXIF）'), findsOneWidget);
    expect(find.text('品牌 Sony'), findsNothing);
    expect(
      tester
          .widget<DropdownButtonFormField<BrandMark>>(
            find.byType(DropdownButtonFormField<BrandMark>),
          )
          .initialValue,
      BrandMark.sony,
    );
  });

  testWidgets('EXIF fields can be selected for frame display', (tester) async {
    await tester.pumpWidget(const FrameStudioApp());
    await tester.pumpAndSettle();

    final isoField = find.byKey(
      const ValueKey('exif-field-iso'),
      skipOffstage: false,
    );
    expect(tester.widget<Checkbox>(isoField).value, isTrue);
    await tester.ensureVisible(isoField);
    await tester.tap(isoField);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(isoField).value, isFalse);
  });

  testWidgets('manual brand selection refreshes the SVG preview', (
    tester,
  ) async {
    await tester.pumpWidget(const FrameStudioApp());
    await tester.pumpAndSettle();

    final brandControl = find.byType(DropdownButtonFormField<BrandMark>);
    await tester.ensureVisible(brandControl);
    await tester.tap(brandControl);
    await tester.pumpAndSettle();
    expect(find.text('Canon'), findsWidgets);
    await tester.tap(find.text('Canon').last);
    await tester.pumpAndSettle();

    expect(find.text('Canon'), findsWidgets);
  });

  testWidgets('logo color mode and cutout logos refresh the preview', (
    tester,
  ) async {
    await tester.pumpWidget(const FrameStudioApp());
    await tester.pumpAndSettle();

    expect(find.text('Logo 颜色', skipOffstage: false), findsWidgets);
    expect(find.text('使用反馈'), findsNothing);
    expect(find.text('联系与帮助'), findsNothing);

    final brandControl = find.byType(
      DropdownButtonFormField<BrandMark>,
      skipOffstage: false,
    );
    await tester.ensureVisible(find.text('品牌色', skipOffstage: false));
    await tester.tap(find.text('品牌色'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(brandControl);
    await tester.tap(brandControl);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xiaomi').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(brandControl);
    await tester.tap(brandControl);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leica').last);
    await tester.pumpAndSettle();
  });

  testWidgets('phone layout fits without overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const FrameStudioApp());
    await tester.pumpAndSettle();

    expect(find.text('FrameStudio'), findsOneWidget);
    expect(find.byTooltip('更多操作'), findsOneWidget);
    final isoInput = find.byKey(
      const ValueKey('exif-value-iso'),
      skipOffstage: false,
    );
    await tester.ensureVisible(isoInput);
    await tester.enterText(isoInput, 'ISO640');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(isoInput).controller!.text, 'ISO640');
    await tester.ensureVisible(
      find.byKey(const ValueKey('exif-row-target-data'), skipOffstage: false),
    );
    await tester.pumpAndSettle();
    expect(find.text('数据行'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet layout keeps the editor usable', (tester) async {
    tester.view.physicalSize = const Size(834, 1194);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const FrameStudioApp());
    await tester.pumpAndSettle();

    expect(find.text('调整参数'), findsOneWidget);
    expect(find.text('添加图片'), findsOneWidget);
  });
}
