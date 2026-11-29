import 'dart:async';

import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../model/city.dart';
import '../../providers/weather_providers.dart';

/// Search Open-Meteo's place names and add the picked city to the portfolio.
class const CitySearchPage() extends ConsumerStatefulWidget {
  @override
  ConsumerState<CitySearchPage> createState() => _CitySearchPageState();
}

class _CitySearchPageState() extends ConsumerState<CitySearchPage> {
  static const _typingPause = Duration(milliseconds: 300);

  Timer? _searchAfterTypingPause;
  String _query = '';

  @override
  void dispose() {
    _searchAfterTypingPause?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return EScaffoldShell(
      appBar: const EAppHeader(title: 'Add city'),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(ELayout.spaceLg),
              child: ETextField(
                autofocus: true,
                hintText: 'Search for a city',
                onChanged: _searchOnceTypingPauses,
              ),
            ),
            Expanded(child: _results()),
          ],
        ),
      ),
    );
  }

  Widget _results() {
    if (_query.length < 2) {
      return const EEmptyState(
        title: 'Find a city',
        message: 'Type at least two letters of a city name.',
        icon: Icons.search,
      );
    }
    return ref
        .watch(citySearchProvider(_query))
        .when(
          loading: () => const ELoadingState(message: 'Searching …'),
          error: (error, _) => EEmptyState(
            title: 'Search failed',
            message: '$error',
            icon: Icons.error_outline,
          ),
          data: (cities) => cities.isEmpty
              ? EEmptyState(
                  title: 'No matches',
                  message: 'No city matches "$_query".',
                  icon: Icons.search_off,
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ELayout.spaceLg,
                  ),
                  itemCount: cities.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: ELayout.spaceSm),
                  itemBuilder: (context, index) => _cityRow(cities[index]),
                ),
        );
  }

  Widget _cityRow(City city) {
    return EListRow(
      onActivated: () => _addCity(city),
      padding: const EdgeInsets.symmetric(
        horizontal: ELayout.spaceMd,
        vertical: ELayout.spaceSm,
      ),
      leading: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(city.name, style: EText.label.medium.semibold),
          Text(city.locationCaption, style: EText.caption),
        ],
      ),
      trailing: const Icon(Icons.add, size: 16, color: EColors.textMuted),
    );
  }

  void _searchOnceTypingPauses(String typedText) {
    _searchAfterTypingPause?.cancel();
    _searchAfterTypingPause = Timer(
      _typingPause,
      () => setState(() => _query = typedText.trim()),
    );
  }

  Future<void> _addCity(City city) async {
    await ref.read(savedCitiesProvider.notifier).addCity(city);
    if (!mounted) return;
    Navigator.of(context).pop();
  }
}
