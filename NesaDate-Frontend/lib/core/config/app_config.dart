/// Runtime configuration supplied at build/run time.
///
/// Provide the backend base URL with:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
///
/// The default targets the Android emulator host loopback so local
/// development against `php artisan serve` works out of the box. Production
/// builds must pass the real HTTPS API URL; never hardcode it.
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api',
  );
}
