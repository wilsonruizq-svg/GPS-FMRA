import 'package:flutter_test/flutter_test.dart';
import 'package:gps_fmra/modules/location/location_share_service.dart';

void main() {
  setUp(LocationShareService.resetHistorySampleMemoryForTest);

  test('first sample always appends', () {
    expect(
      LocationShareService.shouldAppendHistorySample(
        lat: -0.18,
        lon: -78.46,
        nowUtc: DateTime.utc(2026, 11, 28, 12),
      ),
      isTrue,
    );
  });

  test('skips tiny jitter inside 5 min window', () {
    final t0 = DateTime.utc(2026, 11, 28, 12);
    LocationShareService.rememberHistorySampleForTest(
      lat: -0.18000,
      lon: -78.46000,
      atUtc: t0,
    );
    expect(
      LocationShareService.shouldAppendHistorySample(
        lat: -0.18001,
        lon: -78.46001,
        nowUtc: t0.add(const Duration(minutes: 2)),
      ),
      isFalse,
    );
  });

  test('significant move appends inside 5 min', () {
    final t0 = DateTime.utc(2026, 11, 28, 12);
    LocationShareService.rememberHistorySampleForTest(
      lat: -0.18000,
      lon: -78.46000,
      atUtc: t0,
    );
    // ~111 m north (0.001 deg lat).
    expect(
      LocationShareService.shouldAppendHistorySample(
        lat: -0.17900,
        lon: -78.46000,
        nowUtc: t0.add(const Duration(minutes: 1)),
      ),
      isTrue,
    );
  });

  test('after 5 min skips if still static', () {
    final t0 = DateTime.utc(2026, 11, 28, 12);
    LocationShareService.rememberHistorySampleForTest(
      lat: -0.18000,
      lon: -78.46000,
      atUtc: t0,
    );
    expect(
      LocationShareService.shouldAppendHistorySample(
        lat: -0.18000,
        lon: -78.46000,
        nowUtc: t0.add(const Duration(minutes: 6)),
      ),
      isFalse,
    );
  });

  test('after 5 min appends if moved beyond static epsilon', () {
    final t0 = DateTime.utc(2026, 11, 28, 12);
    LocationShareService.rememberHistorySampleForTest(
      lat: -0.18000,
      lon: -78.46000,
      atUtc: t0,
    );
    // ~20 m.
    expect(
      LocationShareService.shouldAppendHistorySample(
        lat: -0.18018,
        lon: -78.46000,
        nowUtc: t0.add(const Duration(minutes: 6)),
      ),
      isTrue,
    );
  });
}
