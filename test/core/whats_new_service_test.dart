import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/core/whats_new_service.dart';

void main() {
  group('WhatsNewService.unseenItems', () {
    test('shows only the items added after the version a student last saw, newest first', () {
      // GIVEN
      const seenSharing = 18;
      const seenWidgets = 17;

      // WHEN
      final sinceSharing = WhatsNewService.unseenItems(seenSharing);
      final sinceWidgets = WhatsNewService.unseenItems(seenWidgets);

      // THEN
      expect(sinceSharing, [WhatsNewItem.resources]);
      expect(sinceWidgets, [WhatsNewItem.resources, WhatsNewItem.sharing]);
    });

    test('caps a long gap at the three newest items, in list order', () {
      // GIVEN
      const seenLongAgo = 16;

      // WHEN
      final items = WhatsNewService.unseenItems(seenLongAgo);

      // THEN
      expect(items, [WhatsNewItem.resources, WhatsNewItem.sharing, WhatsNewItem.homeScreenWidgets]);
    });

    test('shows nothing to a new account or a student who has seen the current version', () {
      // GIVEN
      const newAccount = 0;

      // WHEN
      final forNewAccount = WhatsNewService.unseenItems(newAccount);
      final forCurrent = WhatsNewService.unseenItems(WhatsNewService.currentWhatsNewVersion);

      // THEN
      expect(forNewAccount, isEmpty);
      expect(forCurrent, isEmpty);
    });
  });
}
