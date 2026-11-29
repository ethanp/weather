import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_identity.dart';
import 'ui/pages/cities_page.dart';

void main() {
  runApp(
    const ProviderScope(
      child: EApp(displayName: AppIdentity.displayName, home: CitiesPage()),
    ),
  );
}
