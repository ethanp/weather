import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_identity.dart';
import 'powersync_schema.dart';

const _log = ELogger('WeatherSync');

SyncConfig buildWeatherSyncConfig(SharedPreferences preferences) {
  return DotEnvSyncBootstrap.build(
    preferences: preferences,
    appName: AppIdentity.syncAppName,
    powersyncPort: 8089,
    postgrestPort: 3012,
    schema: weatherSchema,
    upload: UploadSettings(
      strategy: TieredBatchUploadStrategy(
        dependencies: const {'saved_cities': {}},
      ),
    ),
    onSyncError: _log.warn,
  );
}
