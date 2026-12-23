import 'dart:typed_data';

enum ExifDisplayField {
  model,
  lens,
  focalLength,
  aperture,
  exposure,
  iso,
  time,
}

enum ExifRow { brand, data }

extension ExifFieldLabel on ExifDisplayField {
  String get label => switch (this) {
    ExifDisplayField.model => '型号',
    ExifDisplayField.lens => '镜头',
    ExifDisplayField.focalLength => '焦距',
    ExifDisplayField.aperture => '光圈',
    ExifDisplayField.exposure => '快门',
    ExifDisplayField.iso => 'ISO',
    ExifDisplayField.time => '拍摄时间',
  };
}

/// One photo's editing session. Missing overrides follow the original metadata;
/// an explicit empty override intentionally displays nothing.
class ExifLayout {
  final overrides = <ExifDisplayField, String>{};
  final visible = ExifDisplayField.values.toSet();
  final order = ExifDisplayField.values.toList();
  final rows = <ExifDisplayField, ExifRow>{};

  ExifRow rowFor(ExifDisplayField field) =>
      rows[field] ??
      (field == ExifDisplayField.model || field == ExifDisplayField.lens
          ? ExifRow.brand
          : ExifRow.data);

  String valueFor(ExifDisplayField field, PhotoMetadata metadata) =>
      overrides[field] ?? metadata.displayValue(field);

  List<ExifDisplayField> fieldsFor(ExifRow row) =>
      order.where((field) => rowFor(field) == row).toList();

  String textFor(ExifRow row, PhotoMetadata metadata) => fieldsFor(row)
      .where(visible.contains)
      .map((field) => valueFor(field, metadata).trim())
      .where((value) => value.isNotEmpty)
      .join('   ');

  void move(ExifDisplayField field, int direction) {
    final siblings = fieldsFor(rowFor(field));
    final target = siblings.indexOf(field) + direction;
    if (target < 0 || target >= siblings.length) return;
    final fromIndex = order.indexOf(field);
    final toIndex = order.indexOf(siblings[target]);
    order[fromIndex] = siblings[target];
    order[toIndex] = field;
  }

  void moveTo(ExifDisplayField field, ExifRow targetRow, int targetIndex) {
    final oldIndex = order.indexOf(field);
    if (oldIndex < 0) return;
    order.removeAt(oldIndex);
    rows[field] = targetRow;
    final targets = fieldsFor(targetRow);
    if (targets.isEmpty || targetIndex >= targets.length) {
      order.add(field);
      return;
    }
    final before = targets[targetIndex.clamp(0, targets.length - 1)];
    order.insert(order.indexOf(before), field);
  }
}

class PhotoMetadata {
  const PhotoMetadata({
    this.make = '',
    this.model = '',
    this.lens = '',
    this.focalLength,
    this.fNumber,
    this.exposureTime,
    this.iso,
    this.time = '',
  });

  final String make;
  final String model;
  final String lens;
  final double? focalLength;
  final double? fNumber;
  final double? exposureTime;
  final int? iso;
  final String time;

  String displayValue(ExifDisplayField field) => switch (field) {
    ExifDisplayField.model => model,
    ExifDisplayField.lens => lens,
    ExifDisplayField.focalLength =>
      focalLength == null ? '' : '${formattedFocalLength}mm',
    ExifDisplayField.aperture => fNumber == null ? '' : 'f$formattedFNumber',
    ExifDisplayField.exposure => formattedExposure,
    ExifDisplayField.iso => iso == null ? '' : 'ISO$formattedIso',
    ExifDisplayField.time => time.replaceFirstMapped(
      RegExp(r'^(\d{4}):(\d{2}):(\d{2})'),
      (match) => '${match[1]}/${match[2]}/${match[3]}',
    ),
  };

  factory PhotoMetadata.fromBytes(Uint8List bytes) {
    return _JpegExifParser(bytes).parse();
  }

  String get normalizedMake {
    final value = make.trim();
    if (value.isEmpty) return '';
    if (value.toUpperCase().contains('SONY')) return 'Sony';
    if (value.toUpperCase().contains('NIKON')) return 'Nikon';
    if (value.toUpperCase().contains('CANON')) return 'Canon';
    if (value.toUpperCase().contains('FUJIFILM')) return 'Fujifilm';
    if (value.toUpperCase().contains('LEICA')) return 'Leica';
    if (value.toUpperCase().contains('HUAWEI')) return 'HUAWEI';
    if (value.toUpperCase().contains('SAMSUNG')) return 'Samsung';
    if (value.toUpperCase().contains('APPLE')) return 'Apple';
    if (value.toUpperCase().contains('XIAOMI')) return 'Xiaomi';
    if (value.toUpperCase().contains('VIVO')) return 'vivo';
    return value;
  }

  String get formattedFocalLength =>
      focalLength == null ? '' : _formatNumber(focalLength!);
  String get formattedFNumber => fNumber == null ? '' : _formatNumber(fNumber!);
  String get formattedExposure {
    final value = exposureTime;
    if (value == null || value <= 0) return '';
    if (value >= 1) return '${_formatNumber(value)}s';
    final denominator = (1 / value).round();
    return '1/${denominator}s';
  }

  String get formattedIso => iso == null ? '' : iso.toString();

  String get exif {
    final parts = <String>[];
    if (formattedFocalLength.isNotEmpty) parts.add('${formattedFocalLength}mm');
    if (formattedFNumber.isNotEmpty) parts.add('f$formattedFNumber');
    if (formattedExposure.isNotEmpty) parts.add(formattedExposure);
    if (formattedIso.isNotEmpty) parts.add('ISO$formattedIso');
    return parts.join('   ');
  }

  String get shortExif {
    final parts = <String>[];
    if (formattedFocalLength.isNotEmpty) parts.add('${formattedFocalLength}mm');
    if (formattedFNumber.isNotEmpty) parts.add('f$formattedFNumber');
    if (formattedIso.isNotEmpty) parts.add('ISO$formattedIso');
    return parts.join(' ');
  }

  String exifFor(Set<ExifDisplayField> fields) {
    final parts = <String>[];
    if (fields.contains(ExifDisplayField.focalLength) &&
        formattedFocalLength.isNotEmpty) {
      parts.add('${formattedFocalLength}mm');
    }
    if (fields.contains(ExifDisplayField.aperture) &&
        formattedFNumber.isNotEmpty) {
      parts.add('f$formattedFNumber');
    }
    if (fields.contains(ExifDisplayField.exposure) &&
        formattedExposure.isNotEmpty) {
      parts.add(formattedExposure);
    }
    if (fields.contains(ExifDisplayField.iso) && formattedIso.isNotEmpty) {
      parts.add('ISO$formattedIso');
    }
    return parts.join('   ');
  }

  static String _formatNumber(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value
        .toStringAsFixed(1)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
}

class _JpegExifParser {
  _JpegExifParser(this.bytes);
  final Uint8List bytes;
  int _tiffStart = 0;
  bool _littleEndian = true;

  PhotoMetadata parse() {
    final exifStart = _findExifSegment();
    if (exifStart == null) return const PhotoMetadata();
    _tiffStart = exifStart;
    final byteOrder = _u16(_tiffStart);
    if (byteOrder == 0x4949) {
      _littleEndian = true;
    } else if (byteOrder == 0x4D4D) {
      _littleEndian = false;
    } else {
      return const PhotoMetadata();
    }
    if (_u16(_tiffStart + 2) != 42) return const PhotoMetadata();
    final ifd0 = _tiffStart + _u32(_tiffStart + 4);
    final tags = <int, Object?>{};
    _readIfd(ifd0, tags);
    final exifOffset = tags[0x8769];
    if (exifOffset is int) _readIfd(_tiffStart + exifOffset, tags);
    return PhotoMetadata(
      make: _string(tags[0x010F]),
      model: _cleanModel(_string(tags[0x0110])),
      lens: _string(tags[0xA434]),
      focalLength: _number(tags[0x920A]),
      fNumber: _number(tags[0x829D]),
      exposureTime: _number(tags[0x829A]),
      iso: _int(tags[0x8827]),
      time: _string(tags[0x9003]).isEmpty
          ? _string(tags[0x0132])
          : _string(tags[0x9003]),
    );
  }

  int? _findExifSegment() {
    if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
    var offset = 2;
    while (offset + 4 <= bytes.length) {
      if (bytes[offset] != 0xFF) {
        offset++;
        continue;
      }
      final marker = bytes[offset + 1];
      if (marker == 0xDA || marker == 0xD9) break;
      final length = (bytes[offset + 2] << 8) | bytes[offset + 3];
      if (marker == 0xE1 &&
          length >= 8 &&
          offset + 4 + length - 2 <= bytes.length) {
        final start = offset + 4;
        if (bytes[start] == 0x45 &&
            bytes[start + 1] == 0x78 &&
            bytes[start + 2] == 0x69 &&
            bytes[start + 3] == 0x66 &&
            bytes[start + 4] == 0x00 &&
            bytes[start + 5] == 0x00) {
          return start + 6;
        }
      }
      offset += 2 + length;
    }
    return null;
  }

  void _readIfd(int offset, Map<int, Object?> tags) {
    if (offset < 0 || offset + 2 > bytes.length) return;
    final count = _u16(offset);
    for (var i = 0; i < count; i++) {
      final entry = offset + 2 + i * 12;
      if (entry + 12 > bytes.length) break;
      final tag = _u16(entry);
      final type = _u16(entry + 2);
      final countValue = _u32(entry + 4);
      final size = _typeSize(type) * countValue;
      final valueOffset = size <= 4 ? entry + 8 : _tiffStart + _u32(entry + 8);
      if (valueOffset < 0 || valueOffset + size > bytes.length) continue;
      switch (tag) {
        case 0x010F:
        case 0x0110:
        case 0x0132:
        case 0x9003:
        case 0xA434:
          tags[tag] = _readAscii(valueOffset, size);
        case 0x8769:
          tags[tag] = _u32(valueOffset);
        case 0x8827:
          tags[tag] = _readUnsigned(type, valueOffset);
        case 0x829A:
        case 0x829D:
        case 0x920A:
          tags[tag] = _readRational(valueOffset);
      }
    }
  }

  int _typeSize(int type) {
    switch (type) {
      case 1:
      case 2:
      case 7:
        return 1;
      case 3:
        return 2;
      case 4:
      case 9:
        return 4;
      case 5:
      case 10:
        return 8;
      default:
        return 1;
    }
  }

  String _readAscii(int offset, int size) {
    final values = <int>[];
    for (var i = 0; i < size && offset + i < bytes.length; i++) {
      final value = bytes[offset + i];
      if (value == 0) break;
      values.add(value);
    }
    return String.fromCharCodes(values).trim();
  }

  int _readUnsigned(int type, int offset) =>
      type == 3 ? _u16(offset) : _u32(offset);

  double? _readRational(int offset) {
    if (offset + 8 > bytes.length) return null;
    final denominator = _u32(offset + 4);
    if (denominator == 0) return null;
    return _u32(offset) / denominator;
  }

  int _u16(int offset) {
    if (offset + 2 > bytes.length) return 0;
    if (_littleEndian) return bytes[offset] | (bytes[offset + 1] << 8);
    return (bytes[offset] << 8) | bytes[offset + 1];
  }

  int _u32(int offset) {
    if (offset + 4 > bytes.length) return 0;
    if (_littleEndian) {
      return bytes[offset] |
          (bytes[offset + 1] << 8) |
          (bytes[offset + 2] << 16) |
          (bytes[offset + 3] << 24);
    }
    return (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
  }

  String _string(Object? value) => value is String ? value : '';
  double? _number(Object? value) => value is num ? value.toDouble() : null;
  int? _int(Object? value) => value is int
      ? value
      : value is num
      ? value.toInt()
      : null;

  String _cleanModel(String value) {
    return value
        .replaceFirst(
          RegExp(r'^(NIKON CORPORATION |SONY )', caseSensitive: false),
          '',
        )
        .trim();
  }
}
