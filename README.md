# Weather

Personal weather app for **macOS and iPhone**, in the spirit of Apple Weather: keep a portfolio of cities, mark one as current, and open any city for its forecast, history, and current readings.

## What it does

- **Portfolio of cities** — search any place by name, save it, and see each city's temperature and high/low at a glance. The current city is pinned first.
- **Current conditions** — temperature, feels-like, humidity, wind and gusts, pressure, UV index, visibility, dew point, cloud cover, precipitation, sunrise and sunset.
- **Forecast** — the next 24 hours and a 10-day outlook with each day's low-to-high span.
- **History** — daily highs and lows over the past 5 years (1M / 3M / 1Y / 5Y), with average high, average low, and total precipitation for the range.

Cities are stored on the device only. Units are US (°F, mph, inches).

## Data

[Open-Meteo](https://open-meteo.com): free for non-commercial use, no API key. Data is licensed [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

| Need | Endpoint |
|------|----------|
| City search | `geocoding-api.open-meteo.com/v1/search` |
| Current, hourly, daily forecast | `api.open-meteo.com/v1/forecast` |
| History (ERA5 reanalysis, lags a few days) | `archive-api.open-meteo.com/v1/archive` |

History is modeled grid data rather than station readings, so it can differ from a nearby station by a degree or two.

## Code layout

| Path | Role |
|------|------|
| `lib/model/` | `City`, `CityForecast` (current, hourly, daily), `HistoricalDay`, `WeatherCondition` |
| `lib/services/` | `OpenMeteoClient` and `SavedCitiesStore` (shared preferences) |
| `lib/providers/` | Riverpod providers for the portfolio, forecasts, history, and search |
| `lib/ui/pages/` | `CitiesPage` (portfolio), `CitySearchPage`, `CityWeatherPage` |
| `lib/ui/` | City screen sections: hero, hourly strip, 10-day list, metrics grid, history chart |

## Setup

Sibling path packages:

- `../ethan_utils`
- `../ethan_ui`

```bash
flutter pub get
flutter run -d macos
# or
flutter run -d iphone
```

```bash
flutter test
```
