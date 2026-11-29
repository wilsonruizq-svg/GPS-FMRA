import 'package:flutter_test/flutter_test.dart';
import 'package:gps_fmra/modules/quick_actions/pending_edit_store.dart';
import 'package:gps_fmra/modules/quick_actions/quick_actions_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('draft description marker round-trip', () {
    final when = DateTime.utc(2026, 11, 28, 22, 15);
    final desc = PendingEditStore.draftDescription(when);
    expect(PendingEditStore.looksPending(desc), isTrue);
    expect(PendingEditStore.stripMarker(desc), contains('2026-11-28'));
  });

  test('pending ids add/remove', () async {
    final store = PendingEditStore();
    expect(await store.hasPending, isFalse);
    await store.add('place-a');
    await store.add('place-a');
    await store.add('place-b');
    expect(await store.listIds(), ['place-a', 'place-b']);
    await store.remove('place-a');
    expect(await store.listIds(), ['place-b']);
    await store.clear();
    expect(await store.hasPending, isFalse);
  });

  test('quick action kind parse', () {
    expect(QuickActionsController.parseKind('sos'), QuickActionKind.sos);
    expect(QuickActionsController.parseKind('Captura'), QuickActionKind.capture);
    expect(
      QuickActionsController.parseKind('edit_draft'),
      QuickActionKind.editDraft,
    );
    expect(QuickActionsController.parseKind('nope'), isNull);
  });
}
