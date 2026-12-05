import 'package:ethan_sync/ethan_sync.dart';

import 'app_identity.dart';
import 'sync/sync_config.dart';
import 'ui/pages/cities_page.dart';

void main() {
  const SyncedAppLaunch(
    appName: AppIdentity.displayName,
    syncConfig: buildWeatherSyncConfig,
    home: CitiesPage(),
  ).launch();
}
