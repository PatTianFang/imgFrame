import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framestudio/main.dart';
import 'package:framestudio/photo_frame_renderer.dart';

void main() {
  const picker = MethodChannel('miguelruivo.flutter.plugins.filepicker');
  const saver = MethodChannel('file_saver');
  Map<String, dynamic>? exported;
  Object? importData;
  bool cancelSave = false;

  setUp(() {
    exported = null;
    importData = null;
    cancelSave = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(saver, (call) async {
      expect(call.method, 'saveAs');
      expect(call.arguments['mimeType'], 'application/json');
      exported =
          jsonDecode(utf8.decode(call.arguments['bytes'] as Uint8List))
              as Map<String, dynamic>;
      if (cancelSave) return null;
      return Platform.isWindows
          ? Int64List.fromList('C:/config.json'.codeUnits)
          : 'content://documents/config.json';
    });
    messenger.setMockMethodCallHandler(picker, (call) async {
      expect(call.method, 'custom');
      expect(call.arguments['withData'], true);
      expect(call.arguments['allowedExtensions'], ['json']);
      if (importData == null) return null;
      final bytes = Uint8List.fromList(utf8.encode(jsonEncode(importData)));
      return [
        {
          'name': 'config.json',
          'path': '/config.json',
          'size': bytes.length,
          'bytes': bytes,
        },
      ];
    });
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(saver, null);
    messenger.setMockMethodCallHandler(picker, null);
  });

  Future<void> action(WidgetTester tester, String label) async {
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold)),
    ).clearSnackBars();
    await tester.pumpAndSettle();
    if (find.byTooltip('更多操作').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('更多操作'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
    } else {
      await tester.tap(find.byTooltip(label));
    }
    await tester.pumpAndSettle();
  }

  Future<void> ready(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      if (tester
          .widgetList<CustomPaint>(
            find.byType(CustomPaint, skipOffstage: false),
          )
          .any((widget) => widget.painter is PhotoFrameRenderer)) {
        return;
      }
    }
    fail('Preview did not load');
  }

  FrameRenderConfig config(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint, skipOffstage: false))
      .map((widget) => widget.painter)
      .whereType<PhotoFrameRenderer>()
      .single
      .config;

  testWidgets('configuration round trip restores template, logo and EXIF', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const FrameStudioApp());
    await tester.pumpAndSettle();
    await ready(tester);
    final iso = find.byKey(const ValueKey('exif-value-iso'));
    await tester.ensureVisible(iso);
    await tester.enterText(iso, 'ISO800 自定义');
    final hidden = find.byKey(
      const ValueKey('logo-mode-none'),
      skipOffstage: false,
    );
    await tester.ensureVisible(hidden);
    await tester.pumpAndSettle();
    await tester.tap(hidden);
    await tester.pumpAndSettle();
    await action(tester, '导出配置');
    final saved = exported!;
    expect(saved['exif']['overrides']['iso'], 'ISO800 自定义');
    expect(saved['brandManuallySelected'], false);
    expect(saved['logoDisplayMode'], 'none');
    await tester.ensureVisible(find.text('水印模糊').first);
    await tester.tap(find.text('水印模糊').first);
    await tester.pumpAndSettle();
    await ready(tester);
    await tester.ensureVisible(iso);
    await tester.enterText(iso, 'ISO200');
    importData = saved;
    await action(tester, '导入配置');
    await ready(tester);
    expect(config(tester).kind, 'blur');
    expect(config(tester).logoMode, LogoDisplayMode.none);
    expect(config(tester).dataLine, contains('ISO800 自定义'));
    expect(tester.widget<TextField>(iso).controller!.text, 'ISO800 自定义');
    await action(tester, '导出配置');
    expect(exported, saved);

    // Reusing a file can also move fields between rows and change their order.
    final rearranged = jsonDecode(jsonEncode(saved)) as Map<String, dynamic>;
    rearranged['template'] = 'doubleBottom';
    rearranged['values'] = {'border': 10000};
    rearranged['brand'] = 'canon';
    rearranged['brandManuallySelected'] = true;
    rearranged['exif']['rows'] = {'iso': 'brand'};
    rearranged['exif']['order'] = ['iso', 'model'];
    rearranged['exif']['overrides']['model'] = '我的相机';
    importData = rearranged;
    await action(tester, '导入配置');
    await ready(tester);
    expect(config(tester).kind, 'doubleBottom');
    expect(config(tester).brand, 'Canon');
    expect(config(tester).brandLine, startsWith('ISO800 自定义   我的相机'));
    expect(config(tester).dataLine, isNot(contains('ISO800')));
    await action(tester, '导出配置');
    expect(exported!['values']['border'], 100);
    expect(exported!['values'].length, greaterThan(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'one bottom category restores each style and migrates old simple files',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const FrameStudioApp());
      await tester.pumpAndSettle();
      expect(find.text('简单参数'), findsNothing);
      expect(find.text('水印边框'), findsNothing);
      expect(find.text('底框双参数'), findsNothing);
      await tester.tap(find.text('底框'));
      await tester.pumpAndSettle();
      await ready(tester);
      final iso = find.byKey(const ValueKey('exif-value-iso'));
      await tester.enterText(iso, 'ISO500');
      await tester.pumpAndSettle();
      for (final (label, id, bottom) in [
        ('双参数', 'doubleBottom', 45),
        ('水印', 'watermark', 34),
        ('经典', 'bottom', 75),
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(config(tester).kind, id);
        expect(config(tester).bottom, bottom);
        expect(config(tester).dataLine, contains('ISO500'));
        await action(tester, '导出配置');
        expect(exported!['template'], id);
        await tester.tap(find.text('背景模糊').first);
        await tester.pumpAndSettle();
        importData = exported;
        await action(tester, '导入配置');
        await ready(tester);
        expect(config(tester).kind, id);
        expect(find.text('底框样式'), findsOneWidget);
        expect(
          tester
              .widget<SegmentedButton<TemplateKind>>(
                find.byType(SegmentedButton<TemplateKind>),
              )
              .selected
              .single
              .name,
          id,
        );
      }
      importData = {
        ...exported!,
        'template': 'simple',
        'values': {'metaSize': 19},
        'metaColor': 0xff123456,
      };
      await action(tester, '导入配置');
      await ready(tester);
      expect(config(tester).kind, 'inGraph');
      expect(config(tester).metaSize, 19);
      expect(config(tester).logoMode, LogoDisplayMode.none);
      expect(config(tester).logoColor, const Color(0xff123456));
      expect(config(tester).dataLine, contains('ISO500'));
    },
  );

  testWidgets('invalid files and cancellation preserve current configuration', (
    tester,
  ) async {
    await tester.pumpWidget(const FrameStudioApp());
    await tester.pumpAndSettle();
    await ready(tester);
    await action(tester, '导出配置');
    final saved = exported!;
    for (final change in <void Function(Map<String, dynamic>)>[
      (m) => m['logoColor'] = 'invalid',
      (m) => m['exif']['order'] = ['iso', 'iso'],
      (m) => m['values']['border'] = 'invalid',
      (m) => m['schemaVersion'] = 999,
    ]) {
      final invalid = jsonDecode(jsonEncode(saved)) as Map<String, dynamic>;
      invalid['exif']['overrides'] = {'iso': '不得应用'};
      change(invalid);
      importData = invalid;
      await action(tester, '导入配置');
      await action(tester, '导出配置');
      expect(exported, saved);
    }
    importData = null;
    await action(tester, '导入配置');
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    cancelSave = true;
    await action(tester, '导出配置');
    expect(find.textContaining('配置已导出'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('phone $width exposes config actions and logo hide', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const FrameStudioApp());
      await tester.pumpAndSettle();
      await ready(tester);
      final hidden = find.byKey(
        const ValueKey('logo-mode-none'),
        skipOffstage: false,
      );
      await tester.ensureVisible(hidden);
      await tester.pumpAndSettle();
      await tester.tap(hidden);
      await tester.pumpAndSettle();
      await ready(tester);
      expect(config(tester).logoMode, LogoDisplayMode.none);
      await action(tester, '导出配置');
      expect(exported!['logoDisplayMode'], 'none');
      importData = exported;
      await action(tester, '导入配置');
      expect(find.text('配置已导入'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
