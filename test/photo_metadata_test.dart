import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framestudio/photo_metadata.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('EXIF layout defaults to metadata and preserves intentional blanks', () {
    const metadata = PhotoMetadata(
      model: 'Camera',
      lens: 'Lens',
      focalLength: 42,
      fNumber: 4,
      exposureTime: 1 / 80,
      iso: 100,
      time: '2026:10:15 12:34:56',
    );
    final layout = ExifLayout();
    expect(layout.textFor(ExifRow.brand, metadata), 'Camera   Lens');
    expect(
      layout.textFor(ExifRow.data, metadata),
      '42mm   f4   1/80s   ISO100   2026/10/15 12:34:56',
    );
    layout.overrides[ExifDisplayField.iso] = 'ISO800';
    layout.overrides[ExifDisplayField.lens] = '';
    expect(layout.textFor(ExifRow.brand, metadata), 'Camera');
    expect(layout.textFor(ExifRow.data, metadata), contains('ISO800'));
    layout.overrides.remove(ExifDisplayField.iso);
    expect(layout.valueFor(ExifDisplayField.iso, metadata), 'ISO100');
    layout.visible.clear();
    expect(layout.textFor(ExifRow.brand, metadata), isEmpty);
    expect(layout.textFor(ExifRow.data, metadata), isEmpty);
  });

  test(
    'EXIF layout moves fields between rows and reorders within each row',
    () {
      const metadata = PhotoMetadata(model: 'Camera', lens: 'Lens', iso: 100);
      final layout = ExifLayout();
      layout.rows[ExifDisplayField.iso] = ExifRow.brand;
      layout.move(ExifDisplayField.iso, -1);
      expect(layout.textFor(ExifRow.brand, metadata), 'Camera   ISO100   Lens');
      expect(layout.textFor(ExifRow.data, metadata), isEmpty);
      layout.move(ExifDisplayField.iso, -1);
      layout.move(ExifDisplayField.iso, -1);
      expect(layout.textFor(ExifRow.brand, metadata), 'ISO100   Camera   Lens');
      layout.move(ExifDisplayField.iso, 1);
      expect(layout.textFor(ExifRow.brand, metadata), 'Camera   ISO100   Lens');
      expect(ExifLayout().textFor(ExifRow.brand, metadata), 'Camera   Lens');
    },
  );

  test('EXIF layout supports drag-style target moves', () {
    const metadata = PhotoMetadata(model: 'Camera', lens: 'Lens', iso: 100);
    final layout = ExifLayout();
    layout.moveTo(ExifDisplayField.iso, ExifRow.brand, 1);
    expect(layout.textFor(ExifRow.brand, metadata), 'Camera   ISO100   Lens');
    layout.moveTo(ExifDisplayField.model, ExifRow.data, 0);
    expect(layout.textFor(ExifRow.brand, metadata), 'ISO100   Lens');
    expect(layout.textFor(ExifRow.data, metadata), 'Camera');
  });

  test('reads camera metadata from bundled example', () async {
    final data = await rootBundle.load(
      'assets/examples/方添拍摄-20261002-2-10.jpg',
    );
    final metadata = PhotoMetadata.fromBytes(data.buffer.asUint8List());

    expect(metadata.normalizedMake, 'Sony');
    expect(metadata.model, 'ILCE-6500');
    expect(metadata.formattedFocalLength, '42');
    expect(metadata.formattedFNumber, '4');
    expect(metadata.formattedExposure, '1/80s');
    expect(metadata.formattedIso, '100');
    expect(metadata.exif, '42mm   f4   1/80s   ISO100');
    expect(
      metadata.exifFor({ExifDisplayField.focalLength, ExifDisplayField.iso}),
      '42mm   ISO100',
    );
  });
}
