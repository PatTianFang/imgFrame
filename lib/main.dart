import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'photo_frame_renderer.dart';
import 'photo_metadata.dart';

const _androidGalleryChannel = MethodChannel('framestudio/gallery');
const _authorUrl = 'https://github.com/PatTianFang';

void main() => runApp(const FrameStudioApp());

class FrameStudioApp extends StatelessWidget {
  const FrameStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF3F51B5));
    return MaterialApp(
      title: 'FrameStudio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF6F7FB),
        fontFamily: 'NotoSansSC',
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF4F5F9),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
        ),
      ),
      home: const EditorPage(),
    );
  }
}

enum TemplateKind {
  blur,
  watermarkBlur,
  inGraph,
  bottom,
  doubleBottom,
  colorCard,
  watermark,
  logo,
  avatar,
  internalAvatar,
  vivo,
}

const _bottomStyles = {
  TemplateKind.bottom: '经典',
  TemplateKind.doubleBottom: '双参数',
  TemplateKind.watermark: '水印',
};

enum BrandMark {
  nikon,
  canon,
  sony,
  fujifilm,
  leica,
  vivo,
  xiaomi,
  huawei,
  apple,
  samsung,
}

class BrandOption {
  const BrandOption(
    this.mark,
    this.label,
    this.shortLabel,
    this.icon,
    this.monochromeLogoAsset,
    this.brandColorLogoAsset,
  );
  final BrandMark mark;
  final String label;
  final String shortLabel;
  final IconData icon;
  final String monochromeLogoAsset;
  final String brandColorLogoAsset;
}

const _brands = <BrandOption>[
  BrandOption(
    BrandMark.nikon,
    'Nikon',
    'N',
    Icons.camera_alt_rounded,
    'assets/brand_logos/Nikon_White.svg',
    'assets/brand_logos/Nikon_Color.svg',
  ),
  BrandOption(
    BrandMark.canon,
    'Canon',
    'C',
    Icons.camera_rounded,
    'assets/brand_logos/Canon_White.svg',
    'assets/brand_logos/Canon_Color.svg',
  ),
  BrandOption(
    BrandMark.sony,
    'Sony',
    'SONY',
    Icons.photo_camera_front_rounded,
    'assets/brand_logos/SONY_White.svg',
    'assets/brand_logos/SONY_Black.svg',
  ),
  BrandOption(
    BrandMark.fujifilm,
    'Fujifilm',
    'FUJI',
    Icons.camera_outdoor_rounded,
    'assets/brand_logos/Fujifilm_White.svg',
    'assets/brand_logos/Fujifilm_Color.svg',
  ),
  BrandOption(
    BrandMark.leica,
    'Leica',
    'LEICA',
    Icons.camera_enhance_rounded,
    'assets/brand_logos/Leica_Monochrome.svg',
    'assets/brand_logos/Leica_Color.svg',
  ),
  BrandOption(
    BrandMark.vivo,
    'vivo',
    'vivo',
    Icons.phone_android_rounded,
    'assets/brand_logos/VIvo_White.svg',
    'assets/brand_logos/VIvo_Color.svg',
  ),
  BrandOption(
    BrandMark.xiaomi,
    'Xiaomi',
    'MI',
    Icons.smartphone_rounded,
    'assets/brand_logos/Xiaomi_Monochrome.svg',
    'assets/brand_logos/Xiaomi.svg',
  ),
  BrandOption(
    BrandMark.huawei,
    'HUAWEI',
    'HUA',
    Icons.phone_iphone_rounded,
    'assets/brand_logos/Huawei_White.svg',
    'assets/brand_logos/Huawei_Color.svg',
  ),
  BrandOption(
    BrandMark.apple,
    'Apple',
    'APPLE',
    Icons.apple_rounded,
    'assets/brand_logos/Apple_White.svg',
    'assets/brand_logos/Apple_Black.svg',
  ),
  BrandOption(
    BrandMark.samsung,
    'Samsung',
    'SAMSUNG',
    Icons.devices_other_rounded,
    'assets/brand_logos/Samsung_White.svg',
    'assets/brand_logos/Samsung_black-1.svg',
  ),
];

class ParameterDef {
  const ParameterDef(
    this.id,
    this.label,
    this.initial, {
    this.min = 0,
    this.max = 100,
  });
  final String id;
  final String label;
  final double initial;
  final double min;
  final double max;
}

class TemplateSpec {
  const TemplateSpec({
    required this.title,
    required this.subtitle,
    required this.asset,
    required this.kind,
    required this.parameters,
    this.hasLogoColor = false,
    this.hasMetaColor = true,
    this.hasShadowColor = false,
    this.hasAvatar = false,
  });
  final String title;
  final String subtitle;
  final String asset;
  final TemplateKind kind;
  final List<ParameterDef> parameters;
  final bool hasLogoColor;
  final bool hasMetaColor;
  final bool hasShadowColor;
  final bool hasAvatar;

  TemplateKind get category =>
      _bottomStyles.containsKey(kind) ? TemplateKind.bottom : kind;
}

const _exampleThumbnailAssets = <String>[
  'assets/examples/方添拍摄-20261002-2-10.jpg',
  'assets/examples/方添拍摄-20261002-2-45.jpg',
  'assets/examples/方添拍摄-20261002-2-48.jpg',
  'assets/examples/方添拍摄-20261002-2-71.jpg',
];

const _templates = <TemplateSpec>[
  TemplateSpec(
    title: '背景模糊',
    subtitle: '柔和背景 · 徕卡参数',
    asset: 'assets/Blurred background.jpg',
    kind: TemplateKind.blur,
    hasLogoColor: true,
    hasShadowColor: true,
    parameters: [
      ParameterDef('radius', '图片圆角', 30),
      ParameterDef('logoSize', 'Logo 大小', 19),
      ParameterDef('metaSize', '参数大小', 10),
      ParameterDef('blur', '背景模糊', 7),
      ParameterDef('border', '边框大小', 60),
      ParameterDef('shadowSize', '阴影大小', 20),
      ParameterDef('shadowDeep', '阴影深度', 60),
    ],
  ),
  TemplateSpec(
    title: '水印模糊',
    subtitle: '水印叠加 · 柔焦背景',
    asset: 'assets/shuiyinmohu.jpg',
    kind: TemplateKind.watermarkBlur,
    hasLogoColor: true,
    hasShadowColor: true,
    parameters: [
      ParameterDef('radius', '图片圆角', 30),
      ParameterDef('logoSize', 'Logo 大小', 19),
      ParameterDef('metaSize', '参数大小', 6),
      ParameterDef('blur', '背景模糊', 7),
      ParameterDef('border', '边框大小', 60),
      ParameterDef('bottom', '底框大小', 22),
      ParameterDef('shadowSize', '阴影大小', 20),
      ParameterDef('shadowDeep', '阴影深度', 60),
    ],
  ),
  TemplateSpec(
    title: '图中参数',
    subtitle: '将参数融入照片',
    asset: 'assets/Ingraphparameters.jpg',
    kind: TemplateKind.inGraph,
    hasLogoColor: true,
    parameters: [
      ParameterDef('logoSize', 'Logo 大小', 17),
      ParameterDef('metaSize', '参数大小', 12),
    ],
  ),
  TemplateSpec(
    title: '底框',
    subtitle: '经典底部留白',
    asset: 'assets/dikuang.jpg',
    kind: TemplateKind.bottom,
    hasShadowColor: true,
    parameters: [
      ParameterDef('radius', '图片圆角', 2),
      ParameterDef('metaSize', '参数大小', 12),
      ParameterDef('border', '边框大小', 30),
      ParameterDef('bottom', '底框大小', 75),
      ParameterDef('shadowSize', '阴影大小', 0),
      ParameterDef('shadowDeep', '阴影深度', 0),
    ],
  ),
  TemplateSpec(
    title: '底框双参数',
    subtitle: '双行摄影信息',
    asset: 'assets/Dikuangdouble.jpg',
    kind: TemplateKind.doubleBottom,
    hasShadowColor: true,
    parameters: [
      ParameterDef('radius', '图片圆角', 2),
      ParameterDef('logoSize', 'Logo 大小', 17),
      ParameterDef('metaSize', '参数大小', 12),
      ParameterDef('border', '边框大小', 0),
      ParameterDef('bottom', '底框大小', 45),
      ParameterDef('shadowSize', '阴影大小', 0),
      ParameterDef('shadowDeep', '阴影深度', 0),
    ],
  ),
  TemplateSpec(
    title: '色采',
    subtitle: '提取照片主色',
    asset: 'assets/secai.jpg',
    kind: TemplateKind.colorCard,
    hasShadowColor: true,
    parameters: [
      ParameterDef('radius', '图片圆角', 8),
      ParameterDef('colors', '色值数量', 5, min: 1, max: 5),
      ParameterDef('border', '边框大小', 31),
      ParameterDef('bottom', '底框大小', 83),
      ParameterDef('shadowSize', '阴影大小', 12),
      ParameterDef('shadowDeep', '阴影深度', 39),
    ],
  ),
  TemplateSpec(
    title: '水印边框',
    subtitle: '边框水印 · 纯净留白',
    asset: 'assets/Watermark border.jpg',
    hasShadowColor: true,
    kind: TemplateKind.watermark,
    parameters: [
      ParameterDef('radius', '图片圆角', 2),
      ParameterDef('logoSize', 'Logo 大小', 15),
      ParameterDef('metaSize', '参数大小', 13),
      ParameterDef('border', '边框大小', 13),
      ParameterDef('bottom', '底框大小', 34),
      ParameterDef('shadowSize', '阴影大小', 0),
      ParameterDef('shadowDeep', '阴影深度', 0),
    ],
  ),
  TemplateSpec(
    title: 'Logo 边框',
    subtitle: '品牌 Logo · 摄影卡片',
    asset: 'assets/logoborder.jpg',
    hasShadowColor: true,
    kind: TemplateKind.logo,
    parameters: [
      ParameterDef('radius', '图片圆角', 2),
      ParameterDef('logoSize', 'Logo 大小', 17),
      ParameterDef('metaSize', '参数大小', 12),
      ParameterDef('border', '边框大小', 30),
      ParameterDef('bottom', '底框大小', 75),
      ParameterDef('shadowSize', '阴影大小', 0),
      ParameterDef('shadowDeep', '阴影深度', 0),
    ],
  ),
  TemplateSpec(
    title: '头像边框',
    subtitle: '头像 + 昵称 + 参数',
    asset: 'assets/Avatarborder.jpg',
    hasShadowColor: true,
    kind: TemplateKind.avatar,
    hasAvatar: true,
    parameters: [
      ParameterDef('radius', '图片圆角', 2),
      ParameterDef('logoSize', 'Logo 大小', 17),
      ParameterDef('metaSize', '参数大小', 12),
      ParameterDef('border', '边框大小', 30),
      ParameterDef('bottom', '底框大小', 75),
      ParameterDef('shadowSize', '阴影大小', 0),
      ParameterDef('shadowDeep', '阴影深度', 0),
    ],
  ),
  TemplateSpec(
    title: '内部头像',
    subtitle: '头像置于照片内部',
    asset: 'assets/Internalavatar.jpg',
    hasShadowColor: true,
    kind: TemplateKind.internalAvatar,
    hasAvatar: true,
    parameters: [
      ParameterDef('radius', '图片圆角', 3),
      ParameterDef('logoSize', 'Logo 大小', 13),
      ParameterDef('metaSize', '参数大小', 10),
      ParameterDef('border', '边框大小', 29),
      ParameterDef('bottom', '底框大小', 0),
      ParameterDef('shadowSize', '阴影大小', 12),
      ParameterDef('shadowDeep', '阴影深度', 100),
    ],
  ),
];

final _railTemplates = _templates.where((t) => t.kind == t.category).toList();

class _PreviewData {
  const _PreviewData({
    required this.image,
    required this.avatar,
    required this.palette,
    required this.metadata,
    required this.dragon,
    required this.brandLogo,
    required this.brandLogoSize,
  });
  final ui.Image image;
  final ui.Image? avatar;
  final ui.Image dragon;
  final ui.Picture brandLogo;
  final Size brandLogoSize;
  final List<Color> palette;
  final PhotoMetadata metadata;
}

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});
  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  TemplateSpec _template = _templates.first;
  final _previewKey = GlobalKey();
  final _nameController = TextEditingController(text: 'PatFang');
  final _values = <String, double>{};
  final List<Uint8List> _images = [];
  final _metadataByIndex = <int, PhotoMetadata>{};
  final _exampleMetadata = <String, PhotoMetadata>{};
  Future<_PreviewData>? _previewDataFuture;
  String? _previewDataKey;
  int _activeImage = 0;
  Color _logoColor = Colors.white;
  LogoColorMode _logoColorMode = LogoColorMode.monochrome;
  Color _metaColor = Colors.white;
  Color _shadowColor = Colors.black;
  Color _borderColor = const Color(0xFFF7F8FA);
  BrandMark _brand = BrandMark.leica;
  LogoDisplayMode _logoDisplayMode = LogoDisplayMode.text;
  Uint8List? _avatarBytes;
  bool _brandManuallySelected = false;
  String? _lastAutoBrandSource;
  final _exifLayouts = <String, ExifLayout>{};
  final _exifControllers =
      <String, Map<ExifDisplayField, TextEditingController>>{};

  ExifLayout get _exifLayout =>
      _exifLayouts.putIfAbsent(_brandSourceKey, ExifLayout.new);

  int get _selectedIndex =>
      _railTemplates.indexWhere((t) => t.kind == _template.category);

  String get _exampleAsset =>
      _exampleThumbnailAssets[_selectedIndex % _exampleThumbnailAssets.length];

  @override
  void initState() {
    super.initState();
    _resetTemplateValues();
  }

  @override
  void dispose() {
    _nameController.dispose();
    for (final controllers in _exifControllers.values) {
      for (final controller in controllers.values) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  void _resetTemplateValues() {
    _values
      ..clear()
      ..addEntries(_template.parameters.map((p) => MapEntry(p.id, p.initial)));
  }

  double _value(String id) => _values[id] ?? 0;

  BrandOption get _selectedBrand =>
      _brands.firstWhere((brand) => brand.mark == _brand);

  BrandMark? _brandFromMetadata(PhotoMetadata metadata) {
    final name = metadata.normalizedMake.toLowerCase();
    for (final option in _brands) {
      if (name == option.label.toLowerCase() ||
          name.contains(option.label.toLowerCase())) {
        return option.mark;
      }
    }
    return null;
  }

  BrandMark _defaultBrandFor(PhotoMetadata metadata) =>
      _brandFromMetadata(metadata) ?? BrandMark.leica;

  String get _brandSourceKey => _images.isNotEmpty
      ? 'image:$_activeImage:${_images[_activeImage].length}:${_images[_activeImage].first}'
      : 'example:$_exampleAsset';

  PhotoMetadata get _activeMetadata => _images.isEmpty
      ? (_exampleMetadata[_exampleAsset] ?? const PhotoMetadata())
      : (_metadataByIndex[_activeImage] ?? const PhotoMetadata());

  void _syncExifControllers() {
    final controllers = _exifControllers[_brandSourceKey];
    if (controllers == null) return;
    final layout = _exifLayout;
    final metadata = _activeMetadata;
    controllers.forEach((field, controller) {
      final value = layout.valueFor(field, metadata);
      if (controller.text != value) controller.text = value;
    });
  }

  FrameRenderConfig _renderConfig({
    required List<Color> palette,
    PhotoMetadata? metadata,
  }) {
    metadata ??= _activeMetadata;
    final effectiveBrand = _selectedBrand;
    final brand = effectiveBrand.label;
    return FrameRenderConfig(
      kind: _template.kind.name,
      brand: brand,
      brandIcon: effectiveBrand.icon,
      logoMode: _logoDisplayMode,
      logoColorMode: _logoColorMode,
      brandLine: _exifLayout.textFor(ExifRow.brand, metadata),
      dataLine: _exifLayout.textFor(ExifRow.data, metadata),
      username: _nameController.text,
      logoColor: _logoColor,
      metaColor: _metaColor,
      shadowColor: _shadowColor,
      borderColor: _borderColor,
      radius: _value('radius'),
      logoSize: _value('logoSize'),
      metaSize: _value('metaSize'),
      blur: _value('blur'),
      border: _value('border'),
      bottom: _value('bottom'),
      shadowSize: _value('shadowSize'),
      shadowDeep: _value('shadowDeep'),
      colorCount: _value('colors'),
      palette: palette,
    );
  }

  String _previewKeyValue() {
    final avatar = _avatarBytes == null
        ? 'default-avatar'
        : 'avatar:${_avatarBytes!.length}:${_avatarBytes!.first}';
    return '$_brandSourceKey|$avatar|hasAvatar:${_template.hasAvatar}|'
        'palette:${_template.kind == TemplateKind.colorCard}|brand:${_brand.name}|'
        'logo:${_logoDisplayMode.name}|logoColor:${_logoColorMode.name}';
  }

  Future<_PreviewData> _getPreviewData() {
    final key = _previewKeyValue();
    if (_previewDataFuture == null || _previewDataKey != key) {
      _previewDataKey = key;
      _previewDataFuture = _loadPreviewData();
    }
    return _previewDataFuture!;
  }

  Future<_PreviewData> _loadPreviewData() async {
    final brandSource = _brandSourceKey;
    final Uint8List sourceBytes;
    final PhotoMetadata metadata;
    if (_images.isNotEmpty) {
      sourceBytes = _images[_activeImage];
      metadata = _activeMetadata;
    } else {
      final asset = _exampleAsset;
      final data = await rootBundle.load(asset);
      sourceBytes = data.buffer.asUint8List();
      metadata = _exampleMetadata.putIfAbsent(
        asset,
        () => PhotoMetadata.fromBytes(sourceBytes),
      );
      if (mounted && _brandSourceKey == brandSource) _syncExifControllers();
    }
    if (mounted &&
        _brandSourceKey == brandSource &&
        !_brandManuallySelected &&
        _lastAutoBrandSource != brandSource) {
      final detectedBrand = _defaultBrandFor(metadata);
      _lastAutoBrandSource = brandSource;
      if (_brand != detectedBrand) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              _brandSourceKey != brandSource ||
              _brandManuallySelected ||
              _lastAutoBrandSource != brandSource) {
            return;
          }
          setState(() => _brand = detectedBrand);
        });
      }
    }
    final image = await _decodeImage(sourceBytes);
    ui.Image? avatar;
    if (_template.hasAvatar) {
      final avatarBytes =
          _avatarBytes ?? (await _assetBytes('assets/branding/logo.png'));
      avatar = await _decodeImage(avatarBytes);
    }
    final palette = _template.kind == TemplateKind.colorCard
        ? await _extractPalette(image)
        : _fallbackPalette;
    final dragon = await _decodeImage(await _assetBytes('assets/dragon.png'));
    final brandOption = _selectedBrand;
    final brandLogoAsset = _logoColorMode == LogoColorMode.brandColor
        ? brandOption.brandColorLogoAsset
        : brandOption.monochromeLogoAsset;
    final brandLogoInfo = await vg.loadPicture(
      SvgAssetLoader(brandLogoAsset),
      null,
    );
    return _PreviewData(
      image: image,
      avatar: avatar,
      palette: palette,
      metadata: metadata,
      dragon: dragon,
      brandLogo: brandLogoInfo.picture,
      brandLogoSize: brandLogoInfo.size,
    );
  }

  Future<Uint8List> _assetBytes(String path) async {
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List();
  }

  Future<ui.Image> _decodeImage(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  Future<List<Color>> _extractPalette(ui.Image image) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return _fallbackPalette;
    final width = image.width;
    final height = image.height;
    final step = math.max(1, math.sqrt((width * height) / 2500).floor());
    final buckets = <int, List<int>>{};
    for (var y = 0; y < height; y += step) {
      for (var x = 0; x < width; x += step) {
        final offset = (y * width + x) * 4;
        if (offset + 3 >= data.lengthInBytes) continue;
        final r = data.getUint8(offset);
        final g = data.getUint8(offset + 1);
        final b = data.getUint8(offset + 2);
        final key = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
        final bucket = buckets.putIfAbsent(key, () => [0, 0, 0, 0]);
        bucket[0]++;
        bucket[1] += r;
        bucket[2] += g;
        bucket[3] += b;
      }
    }
    final entries = buckets.entries.toList()
      ..sort((a, b) => b.value[0].compareTo(a.value[0]));
    final palette = <Color>[];
    for (final entry in entries.take(5)) {
      final count = entry.value[0];
      palette.add(
        Color.fromARGB(
          255,
          (entry.value[1] / count).round(),
          (entry.value[2] / count).round(),
          (entry.value[3] / count).round(),
        ),
      );
    }
    return palette.length >= 5
        ? palette
        : [...palette, ..._fallbackPalette].take(5).toList();
  }

  static const _fallbackPalette = <Color>[
    Color(0xFF2F6D70),
    Color(0xFF57A8A5),
    Color(0xFFE2B670),
    Color(0xFFD8664B),
    Color(0xFF242E37),
  ];

  Future<void> _pickImages() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      allowMultiple: true,
      withData: true,
    );
    if (result == null) return;
    final bytes = result.files
        .map((f) => f.bytes)
        .whereType<Uint8List>()
        .toList();
    if (bytes.isEmpty) return;
    final startIndex = _images.length;
    setState(() {
      _images.addAll(bytes);
      for (var i = 0; i < bytes.length; i++) {
        _metadataByIndex[startIndex + i] = PhotoMetadata.fromBytes(bytes[i]);
      }
      _activeImage = startIndex;
      _brandManuallySelected = false;
      _lastAutoBrandSource = null;
      _brand = _defaultBrandFor(_metadataByIndex[startIndex]!);
      _previewDataFuture = null;
      _previewDataKey = null;
    });
  }

  Future<void> _pickAvatar() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      withData: true,
    );
    final bytes = result?.files.single.bytes;
    if (bytes != null) {
      setState(() {
        _avatarBytes = bytes;
        _previewDataFuture = null;
        _previewDataKey = null;
      });
    }
  }

  Future<void> _exportPreview() async {
    try {
      final data = await _getPreviewData();
      final config = _renderConfig(
        palette: data.palette,
        metadata: data.metadata,
      );
      final metrics = PhotoFrameRenderer.metricsFor(data.image, config);
      final pixelRatio = PhotoFrameRenderer.exportPixelRatioFor(data.image);
      final recorder = ui.PictureRecorder();
      final outputWidth = (metrics.canvasWidth * pixelRatio).round();
      final outputHeight = (metrics.canvasHeight * pixelRatio).round();
      final canvas = Canvas(recorder);
      canvas.scale(
        outputWidth / metrics.canvasWidth,
        outputHeight / metrics.canvasHeight,
      );
      PhotoFrameRenderer(
        image: data.image,
        avatar: data.avatar,
        dragon: data.dragon,
        brandLogo: data.brandLogo,
        brandLogoSize: data.brandLogoSize,
        config: config,
      ).paint(canvas, Size(metrics.canvasWidth, metrics.canvasHeight));
      final picture = recorder.endRecording();
      final image = await picture.toImage(outputWidth, outputHeight);
      picture.dispose();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (png == null) return;
      final bytes = png.buffer.asUint8List();
      final fileName =
          'FrameStudio_${_template.title}_${DateTime.now().millisecondsSinceEpoch}';

      if (Platform.isAndroid) {
        final uri = await _androidGalleryChannel.invokeMethod<String>(
          'saveImageToGallery',
          <String, Object>{'fileName': fileName, 'bytes': bytes},
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(uri == null ? '图片已保存到图库' : '图片已保存到图库：$uri')),
        );
        return;
      }

      final path = await FileSaver.instance.saveFile(
        name: fileName,
        bytes: bytes,
        fileExtension: 'png',
        mimeType: MimeType.png,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('图片已导出${path.isEmpty ? '' : '：$path'}')),
      );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('导出失败：$error')));
    }
  }

  Map<String, dynamic> _configurationJson() {
    final layout = _exifLayout;
    return {
      'schemaVersion': 1,
      'template': _template.kind.name,
      'values': Map<String, double>.from(_values),
      'brand': _brand.name,
      'brandManuallySelected': _brandManuallySelected,
      'logoDisplayMode': _logoDisplayMode.name,
      'logoColorMode': _logoColorMode.name,
      'logoColor': _logoColor.toARGB32(),
      'metaColor': _metaColor.toARGB32(),
      'shadowColor': _shadowColor.toARGB32(),
      'borderColor': _borderColor.toARGB32(),
      'username': _nameController.text,
      'exif': {
        'visible': layout.visible.map((field) => field.name).toList(),
        'order': layout.order.map((field) => field.name).toList(),
        'rows': layout.rows.map((field, row) => MapEntry(field.name, row.name)),
        'overrides': layout.overrides.map(
          (field, value) => MapEntry(field.name, value),
        ),
      },
    };
  }

  Future<void> _exportConfiguration() async {
    try {
      final bytes = Uint8List.fromList(
        utf8.encode(
          const JsonEncoder.withIndent('  ').convert(_configurationJson()),
        ),
      );
      final path = await FileSaver.instance.saveAs(
        name: 'FrameStudio_${_template.kind.name}_config',
        bytes: bytes,
        fileExtension: 'json',
        mimeType: MimeType.json,
      );
      if (!mounted || path == null || path.isEmpty) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('配置已导出：$path')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('配置导出失败：$error')));
      }
    }
  }

  Future<void> _importConfiguration() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      final bytes = result?.files.single.bytes;
      if (!mounted || bytes == null) return;
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic> || decoded['schemaVersion'] != 1) {
        throw const FormatException('不支持的配置版本');
      }
      final legacySimple = decoded['template'] == 'simple';
      final templateName = legacySimple ? 'inGraph' : decoded['template'];
      final templateIndex = _templates.indexWhere(
        (template) => template.kind.name == templateName,
      );
      final values = decoded['values'];
      final exif = decoded['exif'];
      if (templateIndex < 0 || values is! Map || exif is! Map) {
        throw const FormatException('配置内容不完整');
      }
      T enumValue<T extends Enum>(Object? value, List<T> choices) {
        for (final choice in choices) {
          if (choice.name == value) return choice;
        }
        throw const FormatException('配置包含无效选项');
      }

      Color colorValue(String key) {
        final value = decoded[key];
        if (value is! int || value < 0 || value > 0xFFFFFFFF) {
          throw FormatException('无效颜色：$key');
        }
        return Color(value);
      }

      final importedValues = <String, double>{};
      for (final parameter in _templates[templateIndex].parameters) {
        final value = values[parameter.id] ?? parameter.initial;
        if (value is! num || !value.isFinite) {
          throw FormatException('无效参数：${parameter.label}');
        }
        importedValues[parameter.id] = value
            .clamp(parameter.min, parameter.max)
            .toDouble();
      }
      if (exif['visible'] is! List ||
          exif['order'] is! List ||
          exif['rows'] is! Map ||
          exif['overrides'] is! Map) {
        throw const FormatException('EXIF 配置不完整');
      }
      final visible = (exif['visible'] as List)
          .map((value) => enumValue(value, ExifDisplayField.values))
          .toList();
      final order = (exif['order'] as List)
          .map((value) => enumValue(value, ExifDisplayField.values))
          .toList();
      if (visible.toSet().length != visible.length ||
          order.toSet().length != order.length) {
        throw const FormatException('EXIF 配置包含重复项目');
      }
      final layout = ExifLayout();
      layout.visible
        ..clear()
        ..addAll(visible);
      layout.order
        ..clear()
        ..addAll(order);
      for (final field in ExifDisplayField.values) {
        if (!layout.order.contains(field)) layout.order.add(field);
      }
      for (final entry in (exif['rows'] as Map).entries) {
        final field = enumValue(entry.key, ExifDisplayField.values);
        layout.rows[field] = enumValue(entry.value, ExifRow.values);
      }
      for (final entry in (exif['overrides'] as Map).entries) {
        final field = enumValue(entry.key, ExifDisplayField.values);
        if (entry.value is! String) {
          throw const FormatException('EXIF 显示文字必须为文本');
        }
        layout.overrides[field] = entry.value as String;
      }
      final brand = enumValue(decoded['brand'], BrandMark.values);
      final manualBrand = decoded['brandManuallySelected'] ?? true;
      final username = decoded['username'];
      if (manualBrand is! bool || username is! String) {
        throw const FormatException('品牌或昵称配置无效');
      }
      final logoMode = enumValue(
        decoded['logoDisplayMode'],
        LogoDisplayMode.values,
      );
      final colorMode = enumValue(
        decoded['logoColorMode'],
        LogoColorMode.values,
      );
      final logoColor = colorValue('logoColor');
      final metaColor = colorValue('metaColor');
      final shadowColor = colorValue('shadowColor');
      final borderColor = colorValue('borderColor');
      setState(() {
        _template = _templates[templateIndex];
        _exifLayouts[_brandSourceKey] = layout;
        _syncExifControllers();
        _values
          ..clear()
          ..addAll(importedValues);
        _brand = brand;
        _brandManuallySelected = manualBrand;
        _lastAutoBrandSource = null;
        _logoDisplayMode = legacySimple ? LogoDisplayMode.none : logoMode;
        _logoColorMode = colorMode;
        _logoColor = legacySimple ? metaColor : logoColor;
        _metaColor = metaColor;
        _shadowColor = shadowColor;
        _borderColor = borderColor;
        _nameController.text = username;
        _previewDataFuture = null;
        _previewDataKey = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('配置已导入')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('配置导入失败：$error')));
      }
    }
  }

  void _chooseTemplate(TemplateSpec template) => setState(() {
    _template = template;
    _resetTemplateValues();
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => constraints.maxWidth < 920
                    ? _buildCompactLayout()
                    : _buildWideLayout(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAbout() {
    var linkUnavailable = false;
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(16),
        constraints: const BoxConstraints(maxWidth: 360),
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircleAvatar(
                      radius: 42,
                      backgroundImage: AssetImage('assets/branding/logo.png'),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      '作者',
                      style: TextStyle(fontSize: 13, color: Color(0xFF68718A)),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '埃及猪肉',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    StatefulBuilder(
                      builder: (context, update) {
                        if (linkUnavailable) {
                          return const SelectableText(_authorUrl);
                        }
                        return FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: const Text(
                            _authorUrl,
                            style: TextStyle(fontSize: 13, letterSpacing: 0),
                            textAlign: TextAlign.center,
                          ),
                          onPressed: () async {
                            try {
                              if (await launchUrl(
                                Uri.parse(_authorUrl),
                                mode: LaunchMode.externalApplication,
                              )) {
                                return;
                              }
                            } on PlatformException {
                              // Leave the address selectable if no app can open it.
                            }
                            if (context.mounted) {
                              update(() => linkUnavailable = true);
                            }
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: '关闭',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < 600;
    final compact = width < 860;
    return Container(
      height: phone ? 60 : 72,
      padding: EdgeInsets.symmetric(horizontal: phone ? 12 : 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE8EAF0))),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(phone ? 9 : 11),
            child: Image.asset(
              'assets/branding/logo.png',
              width: phone ? 32 : 38,
              height: phone ? 32 : 38,
              fit: BoxFit.cover,
            ),
          ),
          SizedBox(width: phone ? 9 : 12),
          if (!phone)
            const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FrameStudio',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ],
            )
          else
            const Text(
              'FrameStudio',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          if (!compact) const SizedBox(width: 16),
          const Spacer(),
          if (phone)
            PopupMenuButton<String>(
              tooltip: '更多操作',
              onSelected: (value) {
                if (value == 'export') _exportPreview();
                if (value == 'exportConfig') _exportConfiguration();
                if (value == 'importConfig') _importConfiguration();
                if (value == 'about') _showAbout();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'export', child: Text('导出 PNG')),
                PopupMenuItem(value: 'exportConfig', child: Text('导出配置')),
                PopupMenuItem(value: 'importConfig', child: Text('导入配置')),
                PopupMenuItem(value: 'about', child: Text('关于')),
              ],
            )
          else ...[
            IconButton(
              tooltip: '关于',
              onPressed: _showAbout,
              icon: const Icon(Icons.info_outline_rounded),
            ),
            IconButton(
              tooltip: '导出配置',
              onPressed: _exportConfiguration,
              icon: const Icon(Icons.file_upload_outlined),
            ),
            IconButton(
              tooltip: '导入配置',
              onPressed: _importConfiguration,
              icon: const Icon(Icons.file_download_outlined),
            ),
            FilledButton.icon(
              onPressed: _exportPreview,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('导出 PNG'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWideLayout() => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(width: 235, child: _buildTemplateRail()),
      Expanded(child: _buildEditorBody()),
    ],
  );

  Widget _buildCompactLayout() {
    final phone = MediaQuery.sizeOf(context).width < 600;
    return Column(
      children: [
        SizedBox(
          height: phone ? 96 : 112,
          child: _buildTemplateRail(horizontal: true),
        ),
        Expanded(child: _buildEditorBody()),
      ],
    );
  }

  Widget _buildTemplateRail({bool horizontal = false}) {
    final phone = MediaQuery.sizeOf(context).width < 600;
    final list = ListView.separated(
      padding: EdgeInsets.symmetric(
        horizontal: horizontal ? 16 : 14,
        vertical: horizontal ? 12 : 18,
      ),
      scrollDirection: horizontal ? Axis.horizontal : Axis.vertical,
      itemCount: _railTemplates.length,
      separatorBuilder: (_, __) =>
          SizedBox(height: horizontal ? 0 : 8, width: horizontal ? 8 : 0),
      itemBuilder: (context, index) {
        final spec = _railTemplates[index];
        final selected = _selectedIndex == index;
        return InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _chooseTemplate(spec),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: horizontal ? (phone ? 174 : 230) : null,
            padding: EdgeInsets.all(phone ? 7 : 9),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFE9ECFF) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected
                    ? const Color(0xFF6073DF)
                    : const Color(0xFFE9EAF0),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    _exampleThumbnailAssets[index %
                        _exampleThumbnailAssets.length],
                    width: phone ? 42 : 52,
                    height: phone ? 42 : 52,
                    fit: BoxFit.cover,
                  ),
                ),
                SizedBox(width: phone ? 7 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        spec.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: phone ? 13 : 14,
                          color: selected
                              ? const Color(0xFF283B9C)
                              : const Color(0xFF292D3D),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        spec.kind == TemplateKind.bottom
                            ? '底部留白与水印'
                            : spec.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: phone ? 10.0 : 11.0,
                          color: Color(0xFF777C8F),
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_circle_rounded,
                    size: phone ? 16.0 : 19.0,
                    color: Color(0xFF4A5FD2),
                  ),
              ],
            ),
          ),
        );
      },
    );
    return Container(color: const Color(0xFFF6F7FB), child: list);
  }

  Widget _buildEditorBody() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 760;
        final phone = constraints.maxWidth < 600;
        final preview = _buildPreviewColumn();
        final inset = phone ? 12.0 : 16.0;
        final controls = CustomScrollView(
          key: const ValueKey('controls-scroll'),
          primary: false,
          // Keep the seven editors available during a drag across the viewport.
          scrollCacheExtent: const ScrollCacheExtent.pixels(900),
          slivers: [
            if (stacked)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(inset, inset, inset, 0),
                  child: preview,
                ),
              ),
            SliverPadding(
              padding: stacked ? EdgeInsets.all(inset) : EdgeInsets.zero,
              sliver: _buildControlsPanel(),
            ),
          ],
        );
        if (stacked) return controls;
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 24, 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: SingleChildScrollView(
                  key: const ValueKey('preview-scroll'),
                  primary: false,
                  child: preview,
                ),
              ),
              const SizedBox(width: 18),
              Expanded(flex: 4, child: controls),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPreviewColumn() {
    final phone = MediaQuery.sizeOf(context).width < 600;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (phone)
          Row(
            children: [
              Expanded(child: _buildPreviewHeading(phone: true)),
              IconButton.filledTonal(
                tooltip: '添加图片',
                onPressed: _pickImages,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(child: _buildPreviewHeading()),
              OutlinedButton.icon(
                onPressed: _pickImages,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: const Text('添加图片'),
              ),
            ],
          ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final maxHeight =
                MediaQuery.sizeOf(context).height * (phone ? .58 : .68);
            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: SizedBox(
                width: double.infinity,
                child: _buildRenderedPreview(),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        _buildGallery(),
      ],
    );
  }

  Widget _buildPreviewHeading({bool phone = false}) {
    final category = _railTemplates[_selectedIndex];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          category.title,
          style: TextStyle(
            fontSize: phone ? 19 : 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          _template.subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: phone ? 12 : 14,
            color: const Color(0xFF74798A),
          ),
        ),
      ],
    );
  }

  Widget _buildRenderedPreview() {
    return FutureBuilder<_PreviewData>(
      key: ValueKey(_brandSourceKey),
      future: _getPreviewData(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return AspectRatio(
            aspectRatio: .78,
            child: const Center(child: Text('预览加载失败')),
          );
        }
        if (!snapshot.hasData) {
          return AspectRatio(
            aspectRatio: .78,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFF0F1F7),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Center(
                child: Icon(
                  Icons.photo_size_select_actual_outlined,
                  size: 30,
                  color: Color(0xFF8B93AA),
                ),
              ),
            ),
          );
        }
        final data = snapshot.data!;
        final config = _renderConfig(
          palette: data.palette,
          metadata: data.metadata,
        );
        final metrics = PhotoFrameRenderer.metricsFor(data.image, config);
        return RepaintBoundary(
          key: _previewKey,
          child: AspectRatio(
            aspectRatio: metrics.aspectRatio,
            child: CustomPaint(
              painter: PhotoFrameRenderer(
                image: data.image,
                avatar: data.avatar,
                dragon: data.dragon,
                brandLogo: data.brandLogo,
                brandLogoSize: data.brandLogoSize,
                config: config,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGallery() {
    return Container(
      height: 86,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6E8F0)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _images.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index == 0)
            return InkWell(
              onTap: _pickImages,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 64,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F1F7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.add_rounded, color: Color(0xFF67708A)),
              ),
            );
          final imageIndex = index - 1;
          final selected = _activeImage == imageIndex;
          return InkWell(
            onTap: () => setState(() {
              _activeImage = imageIndex;
              _brandManuallySelected = false;
              _lastAutoBrandSource = null;
              _brand = _defaultBrandFor(_activeMetadata);
              _previewDataFuture = null;
              _previewDataKey = null;
            }),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: EdgeInsets.all(selected ? 3 : 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected
                      ? const Color(0xFF5267D4)
                      : Colors.transparent,
                  width: 2,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Image.memory(
                  _images[imageIndex],
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildControlsPanel() {
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE6E8F0)),
      ),
      sliver: SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(child: _buildControlsHeader()),
            _buildExifPanel(),
            SliverToBoxAdapter(child: _buildFrameControls()),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '调整参数',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const Spacer(),
            IconButton(
              tooltip: '重置当前模板',
              onPressed: () => setState(_resetTemplateValues),
              icon: const Icon(Icons.restart_alt_rounded),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          '拖动滑杆，预览会实时更新',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
        ),
        const SizedBox(height: 18),
        if (_template.category == TemplateKind.bottom) ...[
          const Text('底框样式', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<TemplateKind>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(padding: EdgeInsets.zero),
              segments: [
                for (final style in _bottomStyles.entries)
                  ButtonSegment(value: style.key, label: Text(style.value)),
              ],
              selected: {_template.kind},
              onSelectionChanged: (selection) => _chooseTemplate(
                _templates.firstWhere((t) => t.kind == selection.single),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (_template.hasAvatar) ...[
          _buildAvatarInputs(),
          const Divider(height: 26),
        ],
        _buildBrandControl(),
        const Text(
          '照片信息（EXIF）',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        if (_template.kind == TemplateKind.colorCard)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('色采模板仅显示取色结果；EXIF 设置在其他模板中生效。'),
          ),
        _buildExifHeading(ExifRow.brand),
      ],
    );
  }

  Widget _buildFrameControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        _buildLogoColorModeControl(),
        _buildLogoDisplayModeControl(),
        ..._template.parameters.map(_buildSlider),
        if (_template.hasLogoColor &&
            _logoColorMode == LogoColorMode.monochrome)
          _buildColorControl(
            '单色 Logo 颜色',
            _logoColor,
            (color) => setState(() => _logoColor = color),
          ),
        if (_template.hasMetaColor)
          _buildColorControl(
            '参数颜色',
            _metaColor,
            (color) => setState(() => _metaColor = color),
          ),
        if (_template.hasShadowColor)
          _buildColorControl(
            '阴影颜色',
            _shadowColor,
            (color) => setState(() => _shadowColor = color),
          ),
        if (_template.kind == TemplateKind.vivo)
          _buildColorControl(
            '边框颜色',
            _borderColor,
            (color) => setState(() => _borderColor = color),
          ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _exportPreview,
            icon: const Icon(Icons.save_alt_rounded),
            label: const Text('保存当前图片'),
          ),
        ),
      ],
    );
  }

  Widget _buildBrandControl() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<BrandMark>(
        key: ValueKey(_brand),
        initialValue: _brand,
        decoration: const InputDecoration(
          labelText: '相机 / 手机品牌 Logo',
          prefixIcon: Icon(Icons.branding_watermark_outlined),
        ),
        selectedItemBuilder: (context) => _brands
            .map(
              (brand) => Align(
                alignment: Alignment.centerLeft,
                child: Text(brand.label, overflow: TextOverflow.ellipsis),
              ),
            )
            .toList(),
        items: _brands
            .map(
              (brand) => DropdownMenuItem(
                value: brand.mark,
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      height: 22,
                      child: SvgPicture.asset(
                        brand.monochromeLogoAsset,
                        fit: BoxFit.contain,
                        colorFilter: const ColorFilter.mode(
                          Color(0xFF202124),
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(brand.label),
                  ],
                ),
              ),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) {
            setState(() {
              _brand = value;
              _brandManuallySelected = true;
            });
          }
        },
      ),
    );
  }

  Widget _buildExifHeading(ExifRow row) {
    return Padding(
      key: ValueKey('exif-row-target-${row.name}'),
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Row(
        children: [
          Text(
            row == ExifRow.brand ? '品牌行' : '数据行',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Divider(height: 1)),
        ],
      ),
    );
  }

  Widget _buildExifPanel() {
    final layout = _exifLayout;
    final controllers = _exifControllers.putIfAbsent(_brandSourceKey, () => {});
    // The data heading marks the split, including when either group is empty.
    final fields = <ExifDisplayField?>[
      ...layout.fieldsFor(ExifRow.brand),
      null,
      ...layout.fieldsFor(ExifRow.data),
    ];
    return SliverReorderableList(
      key: ObjectKey(layout),
      itemCount: fields.length,
      onReorderStart: (_) => FocusScope.of(context).unfocus(),
      onReorderItem: (from, to) {
        final field = fields[from];
        if (field == null) return;
        final remaining = fields.toList()..removeAt(from);
        final split = remaining.indexOf(null);
        setState(() {
          if (to <= split) {
            layout.moveTo(field, ExifRow.brand, to);
          } else {
            layout.moveTo(field, ExifRow.data, to - split - 1);
          }
        });
      },
      proxyDecorator: (child, index, animation) => AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          final lift = Curves.easeOut.transform(animation.value);
          return Transform.scale(
            scale: 1 + .018 * lift,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(
                      0xFF26396C,
                    ).withValues(alpha: .22 * lift),
                    blurRadius: 14 * lift,
                    spreadRadius: -3,
                    offset: Offset(0, 4 * lift),
                  ),
                ],
              ),
              child: child,
            ),
          );
        },
      ),
      itemBuilder: (context, index) {
        final field = fields[index];
        if (field == null) return _buildExifHeading(ExifRow.data);
        final controller = controllers.putIfAbsent(
          field,
          () => TextEditingController(
            text: layout.valueFor(field, _activeMetadata),
          ),
        );
        return _buildExifFieldEditor(layout, index, field, controller);
      },
    );
  }

  Widget _buildExifFieldEditor(
    ExifLayout layout,
    int index,
    ExifDisplayField field,
    TextEditingController controller,
  ) {
    return Padding(
      key: ValueKey(field),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: const Color(0xFFF4F5F9),
        borderRadius: BorderRadius.circular(12),
        child: Row(
          children: [
            ReorderableDragStartListener(
              key: ValueKey('exif-drag-${field.name}'),
              index: index,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: SizedBox(
                  width: 48,
                  height: 56,
                  child: Icon(
                    Icons.drag_indicator_rounded,
                    color: const Color(0xFF68718A),
                    semanticLabel: '拖动${field.label}调整行和顺序',
                  ),
                ),
              ),
            ),
            Checkbox(
              key: ValueKey('exif-field-${field.name}'),
              semanticLabel: '显示${field.label}',
              value: layout.visible.contains(field),
              onChanged: (selected) => setState(() {
                if (selected == true) {
                  layout.visible.add(field);
                } else {
                  layout.visible.remove(field);
                }
              }),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      field.label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF515A72),
                      ),
                    ),
                    const SizedBox(height: 2),
                    TextField(
                      key: ValueKey('exif-value-${field.name}'),
                      controller: controller,
                      minLines: 1,
                      maxLines: 2,
                      inputFormatters: [
                        FilteringTextInputFormatter.singleLineFormatter,
                      ],
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(fontSize: 14),
                      decoration: const InputDecoration.collapsed(
                        hintText: '手动填写',
                        filled: false,
                      ),
                      onChanged: (text) => setState(() {
                        layout.overrides[field] = text;
                      }),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: '恢复读取的${field.label}',
              onPressed: layout.overrides.containsKey(field)
                  ? () => setState(() {
                      layout.overrides.remove(field);
                      controller.text = _activeMetadata.displayValue(field);
                    })
                  : null,
              icon: const Icon(Icons.restore_rounded, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoColorModeControl() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Logo 颜色',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<LogoColorMode>(
              segments: const [
                ButtonSegment(
                  value: LogoColorMode.monochrome,
                  icon: Icon(Icons.filter_b_and_w_outlined, size: 16),
                  label: Text('单色'),
                ),
                ButtonSegment(
                  value: LogoColorMode.brandColor,
                  icon: Icon(Icons.palette_outlined, size: 16),
                  label: Text('品牌色'),
                ),
              ],
              selected: {_logoColorMode},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  setState(() => _logoColorMode = selection.first);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoDisplayModeControl() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Logo 显示方式',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final option in const {
                LogoDisplayMode.none: '隐藏',
                LogoDisplayMode.text: '文字',
                LogoDisplayMode.icon: '图标',
                LogoDisplayMode.textAndIcon: '组合',
              }.entries)
                ChoiceChip(
                  key: ValueKey('logo-mode-${option.key.name}'),
                  label: Text(option.value),
                  selected: _logoDisplayMode == option.key,
                  onSelected: (_) =>
                      setState(() => _logoDisplayMode = option.key),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarInputs() {
    return Column(
      children: [
        Row(
          children: [
            InkWell(
              onTap: _pickAvatar,
              borderRadius: BorderRadius.circular(30),
              child: CircleAvatar(
                radius: 24,
                backgroundImage: _avatarBytes == null
                    ? const AssetImage('assets/branding/logo.png')
                    : MemoryImage(_avatarBytes!),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _nameController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: '用户名',
                  hintText: '请输入你的昵称',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _pickAvatar,
            icon: const Icon(Icons.upload_rounded, size: 16),
            label: const Text('更换头像'),
          ),
        ),
      ],
    );
  }

  Widget _buildSlider(ParameterDef parameter) {
    final current = _value(parameter.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                parameter.label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F1F7),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  current.round().toString(),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF5D6480),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
            ),
            child: Slider(
              value: current.clamp(parameter.min, parameter.max),
              min: parameter.min,
              max: parameter.max,
              onChanged: (value) =>
                  setState(() => _values[parameter.id] = value),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColorControl(
    String label,
    Color color,
    ValueChanged<Color> onChanged,
  ) {
    const options = [
      Colors.white,
      Colors.black,
      Color(0xFF5B6EE1),
      Color(0xFFE65A4F),
      Color(0xFF41A67A),
      Color(0xFFFFB300),
      Color(0xFF808080),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const Spacer(),
          Flexible(
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(label),
                  content: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: options
                        .map(
                          (option) => InkWell(
                            onTap: () {
                              onChanged(option);
                              Navigator.pop(context);
                            },
                            child: CircleAvatar(
                              backgroundColor: option,
                              radius: 18,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
              child: Container(
                width: double.infinity,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F5F9),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.black12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '#${color.value.toRadixString(16).substring(2).toUpperCase()}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
