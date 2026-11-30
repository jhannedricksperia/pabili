import 'package:logger/logger.dart';
import 'package:flutter/foundation.dart';

class AppLogger {
  static late Logger _logger;
  static bool _initialized = false;

  static void init({
    Level level = Level.debug,
    LogFilter? filter,
    LogPrinter? printer,
    LogOutput? output,
  }) {
    if (_initialized) return;

    _logger = Logger(
      level: kReleaseMode ? Level.info : level,
      filter: filter ?? ProductionFilter(),
      printer: printer ?? PrettyPrinter(
        methodCount: 2,
        errorMethodCount: 5,
        lineLength: 120,
        colors: true,
        printEmojis: true,
        dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
      ),
      output: output ?? ConsoleOutput(),
    );

    _initialized = true;
  }

  static void _log(
    Level level,
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final prefix = tag != null ? '[$tag] ' : '';
    _logger.log(level, '$prefix$message', error: error, stackTrace: stackTrace);
  }

  static void trace(String message, {String? tag}) => _log(Level.trace, message, tag: tag);
  static void debug(String message, {String? tag}) => _log(Level.debug, message, tag: tag);
  static void info(String message, {String? tag}) => _log(Level.info, message, tag: tag);
  static void warning(String message, {String? tag}) => _log(Level.warning, message, tag: tag);
  static void error(String message, {String? tag, Object? error, StackTrace? stackTrace}) =>
      _log(Level.error, message, tag: tag, error: error, stackTrace: stackTrace);
  static void wtf(String message, {String? tag, Object? error, StackTrace? stackTrace}) =>
      _log(Level.wtf, message, tag: tag, error: error, stackTrace: stackTrace);

  // Convenience methods for common scenarios
  static void network(String message, {String? tag}) => info(message, tag: tag ?? 'Network');
  static void database(String message, {String? tag}) => info(message, tag: tag ?? 'Database');
  static void sync(String message, {String? tag}) => info(message, tag: tag ?? 'Sync');
  static void hardware(String message, {String? tag}) => info(message, tag: tag ?? 'Hardware');
  static void auth(String message, {String? tag}) => info(message, tag: tag ?? 'Auth');
  static void ui(String message, {String? tag}) => debug(message, tag: tag ?? 'UI');
  static void performance(String message, {String? tag}) => debug(message, tag: tag ?? 'Performance');

  // Structured logging for analytics
  static void event(String name, {Map<String, dynamic>? params, String? tag}) {
    final buffer = StringBuffer('EVENT: $name');
    if (params != null && params.isNotEmpty) {
      buffer.write(' | ');
      buffer.write(params.entries.map((e) => '${e.key}=${e.value}').join(', '));
    }
    info(buffer.toString(), tag: tag ?? 'Analytics');
  }

  static void userAction(String action, {Map<String, dynamic>? context, String? tag}) {
    event('user_action', params: {'action': action, ...?context}, tag: tag);
  }

  static void screenView(String screen, {Map<String, dynamic>? params, String? tag}) {
    event('screen_view', params: {'screen': screen, ...?params}, tag: tag);
  }

  static void timing(String name, Duration duration, {String? tag}) {
    event('timing', params: {'name': name, 'duration_ms': duration.inMilliseconds}, tag: tag);
  }
}

// Custom filter for production
class ProductionFilter extends LogFilter {
  @override
  bool shouldLog(LogEvent event) {
    if (kReleaseMode) {
      return event.level.index >= Level.info.index;
    }
    return true;
  }
}