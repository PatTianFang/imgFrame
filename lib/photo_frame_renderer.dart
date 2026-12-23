import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

enum LogoDisplayMode { none, text, icon, textAndIcon }

enum LogoColorMode { monochrome, brandColor }

class FrameRenderConfig {
  const FrameRenderConfig({
    required this.kind,
    required this.brand,
    required this.brandIcon,
    required this.logoMode,
    required this.logoColorMode,
    required this.brandLine,
    required this.dataLine,
    required this.username,
    required this.logoColor,
    required this.metaColor,
    required this.shadowColor,
    required this.borderColor,
    required this.radius,
    required this.logoSize,
    required this.metaSize,
    required this.blur,
    required this.border,
    required this.bottom,
    required this.shadowSize,
    required this.shadowDeep,
    required this.colorCount,
    required this.palette,
  });

  final String kind;
  final String brand;
  final IconData brandIcon;
  final LogoDisplayMode logoMode;
  final LogoColorMode logoColorMode;
  final String brandLine;
  final String dataLine;
  final String username;
  final Color logoColor;
  final Color metaColor;
  final Color shadowColor;
  final Color borderColor;
  final double radius;
  final double logoSize;
  final double metaSize;
  final double blur;
  final double border;
  final double bottom;
  final double shadowSize;
  final double shadowDeep;
  final double colorCount;
  final List<Color> palette;

  String get displayBrand => brand.isEmpty ? 'Nikon' : brand;
  String get displayUsername => username.isEmpty ? 'PatFang' : username;
}

class FrameMetrics {
  const FrameMetrics({
    required this.canvasWidth,
    required this.canvasHeight,
    required this.targetWidth,
    required this.targetHeight,
    required this.ratio,
  });

  final double canvasWidth;
  final double canvasHeight;
  final double targetWidth;
  final double targetHeight;
  final double ratio;

  double get aspectRatio => canvasWidth / canvasHeight;
}

class PhotoFrameRenderer extends CustomPainter {
  static const double previewMaxDimension = 500.0;
  static const double minimumExportPixelRatio = 3.0;

  PhotoFrameRenderer({
    required this.image,
    required this.avatar,
    this.dragon,
    this.brandLogo,
    this.brandLogoSize,
    required this.config,
  });

  final ui.Image image;
  final ui.Image? avatar;
  final ui.Image? dragon;
  final ui.Picture? brandLogo;
  final Size? brandLogoSize;
  final FrameRenderConfig config;

  static double exportPixelRatioFor(ui.Image image) {
    final sourceRatio =
        math.max(image.width, image.height) / previewMaxDimension;
    return math.max(minimumExportPixelRatio, sourceRatio);
  }

  static FrameMetrics metricsFor(ui.Image image, FrameRenderConfig config) {
    final maxDimension = math.max(image.width, image.height).toDouble();
    final ratio = maxDimension / previewMaxDimension;
    final targetWidth = image.width / ratio;
    final targetHeight = image.height / ratio;
    double canvasWidth = targetWidth;
    double canvasHeight = targetHeight;
    switch (config.kind) {
      case 'blur':
        canvasWidth += config.border;
        canvasHeight += config.border;
      case 'watermarkBlur':
      case 'bottom':
      case 'doubleBottom':
      case 'colorCard':
      case 'watermark':
      case 'logo':
      case 'avatar':
      case 'vivo':
        canvasWidth += config.border;
        canvasHeight += config.border + config.bottom;
      case 'internalAvatar':
        canvasWidth += config.border;
        canvasHeight += config.border;
      case 'inGraph':
        break;
    }
    return FrameMetrics(
      canvasWidth: canvasWidth,
      canvasHeight: canvasHeight,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      ratio: ratio,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final metrics = metricsFor(image, config);
    final scale = math.min(
      size.width / metrics.canvasWidth,
      size.height / metrics.canvasHeight,
    );
    final offsetX = (size.width - metrics.canvasWidth * scale) / 2;
    final offsetY = (size.height - metrics.canvasHeight * scale) / 2;
    canvas.save();
    canvas.translate(offsetX, offsetY);
    canvas.scale(scale);
    switch (config.kind) {
      case 'blur':
        _paintBlur(canvas, metrics);
      case 'watermarkBlur':
        _paintWatermarkBlur(canvas, metrics);
      case 'inGraph':
        _paintInGraph(canvas, metrics);
      case 'bottom':
      case 'doubleBottom':
      case 'watermark':
        _paintBottom(canvas, metrics);
      case 'colorCard':
        _paintColorCard(canvas, metrics);
      case 'logo':
        _paintLogo(canvas, metrics);
      case 'avatar':
        _paintAvatar(canvas, metrics);
      case 'internalAvatar':
        _paintInternalAvatar(canvas, metrics);
      case 'vivo':
        _paintVivo(canvas, metrics);
    }
    canvas.restore();
  }

  void _paintBlur(Canvas canvas, FrameMetrics m) {
    final photo = Rect.fromLTWH(
      (m.canvasWidth - m.targetWidth) / 2,
      config.border / 4,
      m.targetWidth,
      m.targetHeight,
    );
    _drawBlurredBackground(canvas, m, config.blur);
    _drawPhoto(canvas, photo, shadow: true);
    _drawExifRows(
      canvas,
      Rect.fromLTRB(
        photo.left,
        photo.bottom + 3,
        photo.right,
        m.canvasHeight - 3,
      ),
      brandColor: config.logoColor,
      dataColor: config.logoColor,
    );
  }

  void _paintWatermarkBlur(Canvas canvas, FrameMetrics m) {
    final photo = Rect.fromLTWH(
      (m.canvasWidth - m.targetWidth) / 2,
      config.border / 2,
      m.targetWidth,
      m.targetHeight,
    );
    _drawBlurredBackground(canvas, m, config.blur);
    _drawPhoto(canvas, photo, shadow: true);
    _drawExifRows(
      canvas,
      Rect.fromLTRB(
        photo.left,
        photo.bottom + 4,
        photo.right,
        m.canvasHeight - 4,
      ),
      brandColor: config.logoColor,
      dataColor: config.logoColor,
      align: TextAlign.left,
    );
  }

  void _paintInGraph(Canvas canvas, FrameMetrics m) {
    final photo = Rect.fromLTWH(0, 0, m.targetWidth, m.targetHeight);
    _drawSolidBackground(canvas, m.canvasWidth, m.canvasHeight);
    _drawPhoto(canvas, photo, shadow: true);
    _drawExifRows(
      canvas,
      Rect.fromLTWH(
        12,
        photo.bottom - config.logoSize - config.metaSize - 26,
        photo.width - 24,
        config.logoSize + config.metaSize + 12,
      ),
      brandColor: config.logoColor,
      dataColor: config.metaColor,
    );
  }

  void _paintBottom(Canvas canvas, FrameMetrics m) {
    final watermark = config.kind == 'watermark';
    final inset = watermark ? 3.0 : 4.0;
    final photo = Rect.fromLTWH(
      (m.canvasWidth - m.targetWidth) / 2,
      config.border / 4,
      m.targetWidth,
      m.targetHeight,
    );
    _drawSolidBackground(canvas, m.canvasWidth, m.canvasHeight);
    _drawPhoto(canvas, photo, shadow: true);
    _drawExifRows(
      canvas,
      Rect.fromLTRB(
        photo.left,
        photo.bottom + inset,
        photo.right,
        m.canvasHeight - inset,
      ),
      brandColor: Colors.black,
      dataColor: watermark ? const Color(0xFF666666) : Colors.black87,
      align: watermark ? TextAlign.right : TextAlign.center,
      logoSize: config.kind == 'bottom' ? config.metaSize : config.logoSize,
    );
  }

  void _paintColorCard(Canvas canvas, FrameMetrics m) {
    final photo = Rect.fromLTWH(
      (m.canvasWidth - m.targetWidth) / 2,
      config.border / 4,
      m.targetWidth,
      m.targetHeight,
    );
    _drawSolidBackground(canvas, m.canvasWidth, m.canvasHeight);
    _drawPhoto(canvas, photo, shadow: true);
    final count = config.colorCount.round().clamp(1, 5);
    final radius = 20.0;
    final centerY = config.border + m.targetHeight + config.bottom / 5;
    final colors = config.palette.take(count).toList();
    final positions = _palettePositions(
      count,
      m.canvasWidth,
      config.border,
      radius,
    );
    for (var i = 0; i < colors.length; i++) {
      final center = Offset(positions[i], centerY);
      canvas.drawCircle(center, radius, Paint()..color = colors[i]);
      _drawText(
        canvas,
        _hex(colors[i]),
        center.dx,
        centerY + radius + config.metaSize,
        fontSize: config.metaSize,
        color: config.logoColor,
        family: 'DingTalk',
        align: TextAlign.center,
      );
    }
  }

  void _paintLogo(Canvas canvas, FrameMetrics m) {
    final photo = Rect.fromLTWH(
      (m.canvasWidth - m.targetWidth) / 2,
      config.border / 4,
      m.targetWidth,
      m.targetHeight,
    );
    _drawSolidBackground(canvas, m.canvasWidth, m.canvasHeight);
    _drawPhoto(canvas, photo, shadow: true);
    _drawExifRows(
      canvas,
      Rect.fromLTRB(
        photo.left,
        photo.bottom + 4,
        photo.right,
        m.canvasHeight - 4,
      ),
      brandColor: Colors.black,
      dataColor: Colors.black87,
    );
  }

  void _paintAvatar(Canvas canvas, FrameMetrics m) {
    final photo = Rect.fromLTWH(
      (m.canvasWidth - m.targetWidth) / 2,
      config.border + 10,
      m.targetWidth,
      m.targetHeight,
    );
    _drawSolidBackground(canvas, m.canvasWidth, m.canvasHeight);
    final username = config.displayUsername;
    final usernameWidth = _measure(username, 10, 'DingTalk');
    final avatarRadius = 10.0;
    final avatarCenter = Offset(
      m.canvasWidth / 2 - usernameWidth / 2 - avatarRadius,
      26,
    );
    _drawText(
      canvas,
      username,
      m.canvasWidth / 2 - usernameWidth / 2 + avatarRadius,
      31,
      fontSize: 10,
      color: Colors.black,
      family: 'DingTalk',
    );
    _drawAvatar(canvas, avatarCenter, avatarRadius);
    _drawPhoto(canvas, photo, shadow: true);
    _drawExifRows(
      canvas,
      Rect.fromLTRB(
        photo.left,
        photo.bottom + 4,
        photo.right,
        photo.bottom + config.bottom / 2 - 2,
      ),
      brandColor: Colors.black,
      dataColor: Colors.black87,
    );
    _drawText(
      canvas,
      'copyright @ $username All Rights Reserved',
      m.canvasWidth / 2,
      photo.bottom + config.bottom / 2 + 8,
      fontSize: 7,
      color: Colors.black,
      family: 'DingTalk',
      align: TextAlign.center,
    );
  }

  void _paintInternalAvatar(Canvas canvas, FrameMetrics m) {
    final photo = Rect.fromLTWH(
      (m.canvasWidth - m.targetWidth) / 2,
      (m.canvasHeight - m.targetHeight) / 2,
      m.targetWidth,
      m.targetHeight,
    );
    _drawSolidBackground(canvas, m.canvasWidth, m.canvasHeight);
    _drawPhoto(canvas, photo, shadow: true);
    final username = config.displayUsername;
    final width = _measure(
      username,
      image.height >= image.width ? 10 : 12,
      'DingTalk',
    );
    final radius = image.height >= image.width ? 8.0 : 10.0;
    final center = Offset(
      m.canvasWidth / 2 - width / 2 - radius / 2,
      photo.top + 30,
    );
    _drawText(
      canvas,
      username,
      m.canvasWidth / 2 - width / 2 + radius * 2,
      photo.top + (image.height >= image.width ? 33 : 35),
      fontSize: image.height >= image.width ? 10 : 12,
      color: Colors.white,
      family: 'DingTalk',
    );
    _drawAvatar(canvas, center, radius);
    _drawExifRows(
      canvas,
      Rect.fromLTWH(
        photo.left + 10,
        photo.bottom - config.logoSize - config.metaSize - 30,
        photo.width - 20,
        config.logoSize + config.metaSize + 12,
      ),
      brandColor: Colors.white,
      dataColor: _alpha(Colors.white, .65),
    );
  }

  void _paintVivo(Canvas canvas, FrameMetrics m) {
    final photo = Rect.fromLTWH(
      (m.canvasWidth - m.targetWidth) / 2,
      config.border / 2,
      m.targetWidth,
      m.targetHeight,
    );
    final frameHeight = config.border + config.bottom;
    final fullRect = Rect.fromLTWH(
      photo.left,
      photo.top,
      photo.width,
      photo.height + config.bottom,
    );
    _drawSolidBackground(
      canvas,
      m.canvasWidth,
      m.canvasHeight,
      color: config.borderColor,
    );
    _drawVivoPhoto(canvas, photo, fullRect);

    _drawBrandLogo(
      canvas,
      photo.left + 20,
      m.targetHeight + frameHeight / 2 + config.metaSize / 4,
      fontSize: config.metaSize,
      color: config.logoColor,
      family: 'DingTalk',
      align: TextAlign.left,
    );

    final decorationSize = 25.0;
    final decorationX = photo.width >= photo.height
        ? photo.right - photo.width / 2.5
        : photo.right - photo.width / 1.8;
    final decorationY =
        photo.bottom + config.border / 4 + config.bottom / 2 + 8;
    if (dragon != null) {
      final source = Rect.fromLTWH(
        0,
        0,
        dragon!.width.toDouble(),
        dragon!.height.toDouble(),
      );
      canvas.drawImageRect(
        dragon!,
        source,
        Rect.fromLTWH(decorationX, decorationY, decorationSize, decorationSize),
        Paint()..filterQuality = FilterQuality.high,
      );
    }
    final messageX = decorationX + decorationSize + 5;
    final messageY = photo.bottom + frameHeight / 2 + 2;
    _drawText(
      canvas,
      '龙纹献瑞 事业有成',
      messageX,
      messageY,
      fontSize: math.max(6, config.metaSize - 4),
      color: config.logoColor,
      family: 'DingTalk',
    );
    canvas.drawRect(
      Rect.fromLTWH(decorationX + decorationSize, messageY - 5, 1, 10),
      Paint()..color = config.logoColor,
    );
  }

  void _drawVivoPhoto(Canvas canvas, Rect photo, Rect fullRect) {
    final radius = math.min(
      config.radius,
      math.min(fullRect.width, fullRect.height) / 2,
    );
    final rrect = RRect.fromRectAndRadius(fullRect, Radius.circular(radius));
    if (config.shadowSize > 0 && config.shadowDeep > 0) {
      final shadow = Paint()
        ..color = _alpha(config.shadowColor, config.shadowDeep / 100)
        ..maskFilter = ui.MaskFilter.blur(
          ui.BlurStyle.normal,
          config.shadowSize,
        );
      canvas.save();
      canvas.translate(0, 10);
      canvas.drawRRect(rrect, shadow);
      canvas.restore();
    }
    canvas.save();
    canvas.clipRRect(rrect);
    _drawImage(canvas, photo);
    canvas.drawRect(
      Rect.fromLTWH(photo.left, photo.bottom, photo.width, config.bottom),
      Paint()..color = const Color(0xFF8B0100),
    );
    canvas.restore();
  }

  void _drawSolidBackground(
    Canvas canvas,
    double width,
    double height, {
    Color color = Colors.white,
  }) {
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), Paint()..color = color);
  }

  void _drawBlurredBackground(Canvas canvas, FrameMetrics m, double blur) {
    final rect = Rect.fromLTWH(0, 0, m.canvasWidth, m.canvasHeight);
    // Render one expanded image layer so the blur kernel always has opaque
    // edge pixels to sample. This avoids both transparent white edges and a
    // second sharp background layer underneath the blur.
    final bleed = math.max(blur * 3, 12).toDouble();
    final expanded = rect.inflate(bleed);
    canvas.save();
    canvas.clipRect(rect);
    canvas.saveLayer(
      expanded,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: blur,
          sigmaY: blur,
          tileMode: TileMode.clamp,
        ),
    );
    _drawImage(canvas, expanded);
    canvas.restore();
    canvas.restore();
  }

  void _drawPhoto(Canvas canvas, Rect rect, {required bool shadow}) {
    final radius = math.min(
      config.radius,
      math.min(rect.width, rect.height) / 2,
    );
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    if (shadow && config.shadowSize > 0 && config.shadowDeep > 0) {
      final shadow = Paint()
        ..color = _alpha(config.shadowColor, config.shadowDeep / 100)
        ..maskFilter = ui.MaskFilter.blur(
          ui.BlurStyle.normal,
          config.shadowSize,
        );
      canvas.drawRRect(rrect.deflate(3), shadow);
    }
    canvas.save();
    canvas.clipRRect(rrect);
    _drawImage(canvas, rect);
    canvas.restore();
  }

  void _drawImage(Canvas canvas, Rect destination) {
    final source = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    canvas.drawImageRect(
      image,
      source,
      destination,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  void _drawAvatar(Canvas canvas, Offset center, double radius) {
    final circle = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    canvas.save();
    canvas.clipPath(circle);
    if (avatar != null) {
      final rect = Rect.fromCenter(center: center, width: 30, height: 30);
      final source = Rect.fromLTWH(
        0,
        0,
        avatar!.width.toDouble(),
        avatar!.height.toDouble(),
      );
      canvas.drawImageRect(
        avatar!,
        source,
        rect,
        Paint()..filterQuality = FilterQuality.high,
      );
    } else {
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = const Color(0xFFB7C1D6),
      );
    }
    canvas.restore();
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white,
    );
  }

  void _drawExifRows(
    Canvas canvas,
    Rect area, {
    required Color brandColor,
    required Color dataColor,
    TextAlign align = TextAlign.center,
    double? logoSize,
  }) {
    if (area.width <= 0 || area.height <= 0) return;
    final markSize = config.logoMode != LogoDisplayMode.none
        ? (logoSize ?? config.logoSize)
        : 0.0;
    final textSize = config.metaSize;
    final markWidth = markSize <= 0 ? 0.0 : _brandLogoWidth(markSize);
    final brandTextWidth = _measure(config.brandLine, textSize, 'DingTalk');
    final gap = markWidth > 0 && brandTextWidth > 0 ? 8.0 : 0.0;
    final brandWidth = markWidth + gap + brandTextWidth;
    final dataWidth = _measure(config.dataLine, textSize, 'DingTalk');
    final brandScale = brandWidth > 0
        ? math.min(1.0, area.width / brandWidth)
        : 1.0;
    final dataScale = dataWidth > 0
        ? math.min(1.0, area.width / dataWidth)
        : 1.0;
    final brandHeight = brandWidth > 0
        ? math.max(markSize, textSize) * 1.35 * brandScale
        : 0.0;
    final dataHeight = dataWidth > 0 ? textSize * 1.35 * dataScale : 0.0;
    final rowGap = brandHeight > 0 && dataHeight > 0 ? 4.0 : 0.0;
    final height = brandHeight + rowGap + dataHeight;
    if (height <= 0) return;
    final scale = math.min(1.0, area.height / height);
    final top = area.top + (area.height - height * scale) / 2;

    double leftFor(double width) => switch (align) {
      TextAlign.left => area.left,
      TextAlign.right => area.right - width,
      _ => area.center.dx - width / 2,
    };

    if (brandHeight > 0) {
      canvas.save();
      canvas.translate(leftFor(brandWidth * brandScale * scale), top);
      canvas.scale(brandScale * scale);
      final baseline = math.max(markSize, textSize) * 1.15;
      if (markWidth > 0) {
        _drawBrandLogo(
          canvas,
          0,
          baseline,
          fontSize: markSize,
          color: brandColor,
          family: 'DingTalk',
        );
      }
      _drawText(
        canvas,
        config.brandLine,
        markWidth + gap,
        baseline,
        fontSize: textSize,
        color: brandColor,
        family: 'DingTalk',
      );
      canvas.restore();
    }
    if (dataHeight > 0) {
      canvas.save();
      canvas.translate(
        leftFor(dataWidth * dataScale * scale),
        top + (brandHeight + rowGap) * scale,
      );
      canvas.scale(dataScale * scale);
      _drawText(
        canvas,
        config.dataLine,
        0,
        textSize * 1.15,
        fontSize: textSize,
        color: dataColor,
        family: 'DingTalk',
      );
      canvas.restore();
    }
  }

  double _brandLogoWidth(double fontSize) {
    if (config.logoMode == LogoDisplayMode.none) return 0;
    final textWidth = config.logoMode == LogoDisplayMode.icon
        ? 0.0
        : _measure(config.displayBrand, fontSize, 'DingTalk');
    final iconWidth = config.logoMode == LogoDisplayMode.text
        ? 0.0
        : _brandMarkWidth(fontSize * .95);
    final gap = config.logoMode == LogoDisplayMode.textAndIcon ? 5.0 : 0.0;
    return textWidth + iconWidth + gap;
  }

  void _drawBrandLogo(
    Canvas canvas,
    double x,
    double baseline, {
    required double fontSize,
    required Color color,
    required String family,
    TextAlign align = TextAlign.left,
    bool bold = false,
    bool italic = false,
  }) {
    if (config.logoMode == LogoDisplayMode.none) return;
    final text = config.displayBrand;
    final textWidth = config.logoMode == LogoDisplayMode.icon
        ? 0.0
        : _measure(text, fontSize, family, bold: bold);
    final iconSize = fontSize * .95;
    final gap = config.logoMode == LogoDisplayMode.textAndIcon ? 5.0 : 0.0;
    final iconWidth = config.logoMode == LogoDisplayMode.text
        ? 0.0
        : _brandMarkWidth(iconSize);
    final totalWidth = textWidth + iconWidth + gap;
    final left = switch (align) {
      TextAlign.center => x - totalWidth / 2,
      TextAlign.right => x - totalWidth,
      _ => x,
    };
    var cursor = left;
    if (config.logoMode != LogoDisplayMode.text) {
      _drawIconGlyph(
        canvas,
        cursor + iconWidth / 2,
        baseline,
        iconSize: iconSize,
        color: color,
      );
      cursor += iconWidth + gap;
    }
    if (config.logoMode != LogoDisplayMode.icon) {
      _drawText(
        canvas,
        text,
        cursor,
        baseline,
        fontSize: fontSize,
        color: color,
        family: family,
        bold: bold,
        italic: italic,
      );
    }
  }

  double _brandMarkWidth(double size) {
    final intrinsic = brandLogoSize;
    if (brandLogo != null && intrinsic != null && intrinsic.height > 0) {
      return size * intrinsic.width / intrinsic.height;
    }
    switch (config.displayBrand.toLowerCase()) {
      case 'nikon':
      case 'fujifilm':
      case 'samsung':
        return size * 1.9;
      case 'canon':
      case 'sony':
      case 'vivo':
        return size * 1.65;
      case 'huawei':
        return size * 1.25;
      case 'xiaomi':
      case 'apple':
      case 'leica':
        return size;
      default:
        return size * 1.35;
    }
  }

  void _drawIconGlyph(
    Canvas canvas,
    double centerX,
    double baseline, {
    required double iconSize,
    required Color color,
  }) {
    final brand = config.displayBrand.toLowerCase();
    final width = _brandMarkWidth(iconSize);
    final top = baseline - iconSize * .9;
    final left = centerX - width / 2;
    final paint = Paint()..isAntiAlias = true;

    if (brandLogo != null && brandLogoSize != null) {
      final rect = Rect.fromLTWH(left, top, width, iconSize);
      canvas.save();
      if (config.logoColorMode == LogoColorMode.monochrome) {
        canvas.saveLayer(
          rect,
          Paint()
            ..isAntiAlias = true
            ..colorFilter = ColorFilter.mode(color, BlendMode.srcIn),
        );
      }
      canvas.translate(left, top);
      canvas.scale(
        width / brandLogoSize!.width,
        iconSize / brandLogoSize!.height,
      );
      canvas.drawPicture(brandLogo!);
      if (config.logoColorMode == LogoColorMode.monochrome) {
        canvas.restore();
      }
      canvas.restore();
      return;
    }

    switch (brand) {
      case 'nikon':
        paint.color = const Color(0xFFFFD400);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, top + iconSize * .15, width, iconSize * .62),
            Radius.circular(iconSize * .08),
          ),
          paint,
        );
        _drawText(
          canvas,
          'Nikon',
          centerX,
          top + iconSize * .61,
          fontSize: iconSize * .28,
          color: Colors.black,
          family: 'Arial',
          bold: true,
          align: TextAlign.center,
        );
      case 'canon':
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = iconSize * .12
          ..color = const Color(0xFFE21C2A);
        canvas.drawOval(
          Rect.fromLTWH(
            left + iconSize * .08,
            top + iconSize * .08,
            width - iconSize * .16,
            iconSize * .72,
          ),
          paint,
        );
        _drawText(
          canvas,
          'Canon',
          centerX,
          top + iconSize * .61,
          fontSize: iconSize * .27,
          color: const Color(0xFFE21C2A),
          family: 'Arial',
          bold: true,
          italic: true,
          align: TextAlign.center,
        );
      case 'sony':
        _drawText(
          canvas,
          'SONY',
          centerX,
          top + iconSize * .63,
          fontSize: iconSize * .42,
          color: color,
          family: 'Arial',
          bold: true,
          align: TextAlign.center,
        );
      case 'fujifilm':
        paint.color = const Color(0xFF005B9A);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, top + iconSize * .13, width, iconSize * .66),
            Radius.circular(iconSize * .06),
          ),
          paint,
        );
        paint.color = const Color(0xFFE7472C);
        canvas.drawRect(
          Rect.fromLTWH(
            left,
            top + iconSize * .13,
            iconSize * .23,
            iconSize * .66,
          ),
          paint,
        );
        _drawText(
          canvas,
          'FUJIFILM',
          left + width * .58,
          top + iconSize * .61,
          fontSize: iconSize * .22,
          color: Colors.white,
          family: 'Arial',
          bold: true,
          align: TextAlign.center,
        );
      case 'leica':
        paint.color = const Color(0xFFE1261C);
        canvas.drawCircle(
          Offset(centerX, top + iconSize * .46),
          iconSize * .42,
          paint,
        );
        _drawText(
          canvas,
          'LEICA',
          centerX,
          top + iconSize * .56,
          fontSize: iconSize * .22,
          color: Colors.white,
          family: 'Arial',
          bold: true,
          align: TextAlign.center,
        );
      case 'vivo':
        _drawText(
          canvas,
          'vivo',
          centerX,
          top + iconSize * .63,
          fontSize: iconSize * .45,
          color: const Color(0xFF2B72D8),
          family: 'Arial',
          bold: true,
          align: TextAlign.center,
        );
      case 'xiaomi':
        paint.color = const Color(0xFFFF6900);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              left + iconSize * .08,
              top + iconSize * .04,
              iconSize * .84,
              iconSize * .84,
            ),
            Radius.circular(iconSize * .16),
          ),
          paint,
        );
        _drawText(
          canvas,
          'MI',
          centerX,
          top + iconSize * .62,
          fontSize: iconSize * .34,
          color: Colors.white,
          family: 'Arial',
          bold: true,
          align: TextAlign.center,
        );
      case 'huawei':
        paint.color = const Color(0xFFD71920);
        final flowerCenter = Offset(centerX, top + iconSize * .48);
        for (var i = 0; i < 6; i++) {
          final angle = (math.pi * 2 * i / 6) - math.pi / 2;
          final petalCenter =
              flowerCenter +
              Offset(
                math.cos(angle) * iconSize * .19,
                math.sin(angle) * iconSize * .19,
              );
          canvas.save();
          canvas.translate(petalCenter.dx, petalCenter.dy);
          canvas.rotate(angle);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: iconSize * .18,
              height: iconSize * .38,
            ),
            paint,
          );
          canvas.restore();
        }
        canvas.drawCircle(flowerCenter, iconSize * .08, paint);
      case 'apple':
        final painter = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(Icons.apple_rounded.codePoint),
            style: TextStyle(
              color: color,
              fontFamily: Icons.apple_rounded.fontFamily,
              fontSize: iconSize * .9,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(
          canvas,
          Offset(centerX - painter.width / 2, top - painter.height * .02),
        );
      case 'samsung':
        paint.color = const Color(0xFF1428A0);
        canvas.drawOval(
          Rect.fromLTWH(left, top + iconSize * .12, width, iconSize * .62),
          paint,
        );
        _drawText(
          canvas,
          'SAMSUNG',
          centerX,
          top + iconSize * .58,
          fontSize: iconSize * .2,
          color: Colors.white,
          family: 'Arial',
          bold: true,
          align: TextAlign.center,
        );
      default:
        final painter = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(config.brandIcon.codePoint),
            style: TextStyle(
              color: color,
              fontFamily: config.brandIcon.fontFamily ?? 'Material Icons',
              package: config.brandIcon.fontPackage,
              fontSize: iconSize,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(canvas, Offset(centerX - painter.width / 2, top));
    }
  }

  void _drawText(
    Canvas canvas,
    String value,
    double x,
    double baseline, {
    required double fontSize,
    required Color color,
    required String family,
    TextAlign align = TextAlign.left,
    bool bold = false,
    bool italic = false,
  }) {
    if (value.isEmpty) return;
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          color: color,
          fontFamily: family,
          fontFamilyFallback: const ['NotoSansSC'],
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = switch (align) {
      TextAlign.center => x - painter.width / 2,
      TextAlign.right => x - painter.width,
      _ => x,
    };
    painter.paint(canvas, Offset(dx, baseline - painter.height * .82));
  }

  double _measure(
    String value,
    double fontSize,
    String family, {
    bool bold = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontFamily: family,
          fontFamilyFallback: const ['NotoSansSC'],
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.width;
  }

  List<double> _palettePositions(
    int count,
    double width,
    double border,
    double radius,
  ) {
    if (count == 1) return [width / 2];
    if (count == 2) return [width / 3, width * 2 / 3];
    if (count == 3) return [width / 4, width / 2, width * 3 / 4];
    if (count == 4)
      return [width / 5, width * 2 / 5, width * 3 / 5, width * 4 / 5];
    final first = border / 2 + radius;
    final center = width / 2;
    final last = width - border / 2 - radius;
    return [first, (first + center) / 2, center, (center + last) / 2, last];
  }

  String _hex(Color color) {
    final rgb =
        (color.r * 255)
            .round()
            .clamp(0, 255)
            .toRadixString(16)
            .padLeft(2, '0') +
        (color.g * 255)
            .round()
            .clamp(0, 255)
            .toRadixString(16)
            .padLeft(2, '0') +
        (color.b * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    return '#${rgb.toUpperCase()}';
  }

  Color _alpha(Color color, double alpha) =>
      color.withValues(alpha: alpha.clamp(0, 1));

  @override
  bool shouldRepaint(covariant PhotoFrameRenderer oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.avatar != avatar ||
        oldDelegate.config != config;
  }
}
