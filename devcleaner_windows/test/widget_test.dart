import 'package:flutter_test/flutter_test.dart';
import 'package:devcleaner_windows/models/clean_models.dart';

void main() {
  test('formatBytes formats sizes accurately', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(1024), '1.0 KB');
    expect(formatBytes(1024 * 1024), '1.0 MB');
    expect(formatBytes(1024 * 1024 * 1024), '1.0 GB');
    expect(formatBytes(5368709120), '5.0 GB');
    expect(formatBytes(524288000), '500 MB');
  });

  test('CleanItem model properties and tier assignments', () {
    final item = CleanItem(
      id: 'test-1',
      name: 'Gradle Caches',
      path: r'C:\Users\dev\.gradle\caches',
      category: 'Android / Gradle',
      tier: CleanTier.free,
      sizeBytes: 1024 * 1024 * 500,
      isSelected: true,
    );

    expect(item.name, 'Gradle Caches');
    expect(item.tier, CleanTier.free);
    expect(item.formattedSize, '500 MB');
    expect(item.isDeletable, isTrue);
  });
}
