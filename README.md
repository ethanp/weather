# Weather

Personal weather app for **macOS and iPhone**, in the spirit of Apple Weather: keep a portfolio of cities, mark one as current, and open any city for its forecast, history, and current readings.

## How it works

Weather keeps a portfolio of cities and ranks them by how pleasant their weather is: past week through next week, on each city's own clock.

![Portfolio ranked by weather score](screenshots/portfolio-ranked.png)

**The chart** plots each city's *feels-like* temperature (air temperature adjusted for humidity, wind, and sun) hour by hour, past 7 days through next 7. The current city is the gold line. Striped swells on a line mark rain, or snow in white, and a wider swell is heavier. The background is green where it feels good (70-80° from 10am to 8pm, 55-70° at night), shading to blue when cold and red when hot.

**The score** is how far each city strays from that green zone: every 10 minutes outside the zone adds 1 point per degree, summed. The **14d** score covers the past 7 days through the next 7, and cities are listed best first by it until you pick another column. The **1y** score is the same measure over the past 365 days, so it shows how a city usually feels rather than how this fortnight looks; it is worked out once a day per city and kept on the device. Both are shown in thousands of points, rounded down. Lower is better for both. The other columns, grouped in the header, show the numbers behind it: *Conditions* (feels-like now and 14-day rain), *Avg temp* (daytime 10am-8pm and overnight 8pm-10am), and *Daylight hrs* (hours that are sunny, cloudy, or rainy).

Hover a row to pick out its line: that city's line gets thicker and the others fade.

**Sorting.** Tap any column label to order the rows by it: the first tap puts the highest figure first (the lowest for a score, since lower is better), and tapping again reverses. An arrow under the label shows the way. Cities still loading wait at the end.

**On the chart.** The eye pill at the right of each row, beside the trash can, switches that city's line on or off the chart. It glows in the city's line color while the city is on the chart. Double-tapping a row does the same, which holds a single tap's open-the-city back for a moment to tell the two apart. The choice is saved with the city and syncs.

![Hovering the Seattle row](screenshots/hover-highlight.png)

### Add a city

Tap **+**, type a place name, and pick the match. The first city you add becomes the current city.

![First launch](screenshots/first-launch.png)

![Searching for a city](screenshots/add-city.png)

### Open a city

Tap a row for current conditions, the next 24 hours, a 10-day forecast, and readings like wind, UV, pressure, and sunrise and sunset. The star makes it the current city.

![A city's forecast](screenshots/city-forecast.png)

Further down, the history chart shows daily highs and lows over 1 month, 3 months, 1, 5, 10, or 20 years, or any stretch of the past 20 years dragged out on the range scrubber under those buttons, with the range's average high, average low, and total precipitation.

![A city's five-year history](screenshots/city-history.png)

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
| `lib/services/` | `OpenMeteoClient` and `SavedCitiesDao` (the synced `saved_cities` table) |
| `lib/sync/` | PowerSync schema and `ethan_sync` config; the portfolio syncs like the other apps' data |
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

### Regenerating README screenshots

The screenshots are widget-test goldens drawn from real Open-Meteo responses saved in `test/readme_scenario/` (captured 2026-11-28), so they do not change with the weather:

```bash
flutter test --update-goldens test/readme_screenshot_generator_test.dart
```
