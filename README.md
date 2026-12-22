# Tugnaw

How cold is it up there? Pull the zipper from Cagayan de Oro (9 m) up to the summit of Mt. Kitanglad (2,899 m) and see the temperature, what to wear, and whether rain is likely, for 5 am, noon or 9 pm over the next seven days.

*Tugnaw* is Cebuano for cold.

**[Open it in your browser](https://ninoredoble.github.io/tugnaw/)**

![A man in a pink puffer jacket zipped up to the summit: 8 degrees at 5 am on Mt. Kitanglad](docs/preview.png)

Built with Flutter. The same code runs on Android and in the browser.

## How it works

- One request to [Open-Meteo](https://open-meteo.com/) brings hourly forecasts for every place on the zipper. Each place's height is sent with it, because forecast grids flatten mountain peaks.
- Between two places, the app estimates in a straight line from the nearest ones above and below.
- The advice uses the feels-like temperature, not the plain one. The rules are in `lib/wear.dart`.
- The last forecast is saved on the device and shown with its age when there is no signal.
- You can search for any town or peak in the Philippines and add it to the zipper.
- The person and the jacket are drawn in code. The quilting is painted once and then clipped as the zip moves, so dragging stays smooth.

## Limits

This is a model forecast, not a reading from a weather station, and an exposed summit can be colder. Do not use it to decide whether a climb is safe: check [PAGASA](https://www.pagasa.dost.gov.ph/) and your guide.

## Run it

```sh
flutter pub get
flutter test
flutter run -d chrome   # or an Android device
```

It replaces ClimaPocket, an earlier study with sample data, which is still in this repository's history.

## Credits

Weather data by [Open-Meteo.com](https://open-meteo.com/), CC BY 4.0. Typefaces: Bagel Fat One and Gabarito, both under the SIL Open Font License (`fonts/`).
