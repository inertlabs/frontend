import 'package:flutter/foundation.dart';
import 'package:heliumapp/core/dio_client.dart';
import 'package:heliumapp/data/models/auth/request/update_settings_request_model.dart';
import 'package:logging/logging.dart';

final _log = Logger('core');

/// A What's New item and the What's New version it was added in, newest first.
enum WhatsNewItem {
  resources(19),
  sharing(18),
  homeScreenWidgets(17);

  const WhatsNewItem(this.addedIn);

  final int addedIn;
}

class WhatsNewService {
  // Bump this number, and add the item with it, to show the "What's New" dialog to users again
  static const int currentWhatsNewVersion = 19;

  /// The items a student who last saw [seenVersion] hasn't seen, newest first
  /// and at most three. A new account, which has seen none, gets none.
  @visibleForTesting
  static List<WhatsNewItem> unseenItems(int seenVersion) {
    if (seenVersion == 0) return const [];
    return WhatsNewItem.values.where((item) => item.addedIn > seenVersion).take(3).toList();
  }

  static final WhatsNewService _instance = WhatsNewService._internal();

  factory WhatsNewService() => _instance;

  WhatsNewService._internal();

  final DioClient _dioClient = DioClient();

  /// The items to show, or null when the dialog isn't due.
  Future<List<WhatsNewItem>?> dueItems() async {
    try {
      final settings = await _dioClient.getSettings();
      if (settings == null || settings.whatsNewVersionSeen >= currentWhatsNewVersion) {
        return null;
      }
      return unseenItems(settings.whatsNewVersionSeen);
    } catch (e) {
      _log.warning('Failed to evaluate What\'s New visibility: $e');
      return null;
    }
  }

  Future<void> markWhatsNewAsSeen() async {
    try {
      await _dioClient.updateSettings(UpdateSettingsRequestModel(whatsNewVersionSeen: currentWhatsNewVersion));
    } catch (e) {
      _log.warning('Failed to mark What\'s New as seen: $e');
    }
  }
}
