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

  test('Real Loss and Protected tiers behave as expected', () {
    final realLossItem = CleanItem(
      id: 'ollama',
      name: 'Ollama Local AI Models',
      path: r'C:\Users\dev\.ollama\models',
      category: 'AI Models',
      tier: CleanTier.realLoss,
      sizeBytes: 7 * 1024 * 1024 * 1024,
      isSelected: false,
      isDeletable: true,
    );
    final protectedItem = CleanItem(
      id: 'pub-cache',
      name: 'Dart Pub Cache',
      path: r'C:\Users\dev\AppData\Local\Pub\Cache',
      category: 'Protected',
      tier: CleanTier.protected,
      sizeBytes: 2 * 1024 * 1024 * 1024,
      isSelected: false,
      isDeletable: false,
    );

    expect(realLossItem.tier, CleanTier.realLoss);
    expect(realLossItem.isSelected, isFalse);
    expect(realLossItem.formattedSize, '7.0 GB');
    expect(protectedItem.isDeletable, isFalse);
  });
}
