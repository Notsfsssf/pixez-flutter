# Pixez Flutter plugins

The app uses the `pixez_*` packages as local path dependencies. Each package
owns its platform implementation, supported platform declarations, and Dart
entry point. Flutter generates the plugin registrants from these declarations.

For plugins with Pigeon APIs, edit `pigeons/messages.dart` in the relevant
package and regenerate its Dart and native bindings from that package directory.

```sh
flutter pub get
dart run pigeon --input pigeons/messages.dart
```

`pixez_single_instance` forwards desktop launch arguments over an event stream.
`pixez_paths` supplies the desktop application support directory to the document
and Win32 plugins.

`pixez_app_widget` owns the Pigeon API for widget settings. The Android widget
providers and iOS WidgetKit extension live in the app targets.
