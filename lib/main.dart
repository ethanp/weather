import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';

import 'sync/powersync_schema.dart';
import 'ui/pages/cities_page.dart';

const _log = ELogger('WeatherSync');

void main() {
  SyncedAppLaunch(
    appName: 'Weather',
    syncConfig: (preferences) => DotEnvSyncBootstrap.build(
      preferences: preferences,
      appName: 'weather',
      powersyncPort: 8089,
      postgrestPort: 3012,
      schema: weatherSchema,
      upload: UploadSettings(
        strategy: TieredBatchUploadStrategy(
          dependencies: const {'saved_cities': {}},
        ),
      ),
      onSyncError: _log.warn,
    ),
    home: const CitiesPage(),
  ).launch();
}
