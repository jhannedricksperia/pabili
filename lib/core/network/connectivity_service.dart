import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:rxdart/rxdart.dart';
import '../logging/app_logger.dart';

class ConnectivityService {
  ConnectivityService._();
  static final ConnectivityService instance = ConnectivityService._();

  final Connectivity _connectivity = Connectivity();
  final BehaviorSubject<bool> _connectivityController = BehaviorSubject<bool>.seeded(true);
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _initialized = false;

  Stream<bool> get connectivityStream => _connectivityController.stream;
  bool get isOnline => _connectivityController.valueOrNull ?? true;

  Future<void> initialize() async {
    if (_initialized) return;

    // Initial check
    final results = await _connectivity.checkConnectivity();
    _updateConnectivity(results);

    // Listen for changes
    _subscription = _connectivity.onConnectivityChanged.listen(_updateConnectivity);

    _initialized = true;
    AppLogger.info('Connectivity service initialized', tag: 'Connectivity');
  }

  void _updateConnectivity(List<ConnectivityResult> results) {
    final wasOnline = isOnline;
    final nowOnline = results.any((r) => r != ConnectivityResult.none);

    if (wasOnline != nowOnline) {
      _connectivityController.add(nowOnline);
      AppLogger.network(
        nowOnline ? 'Connection restored' : 'Connection lost',
        tag: 'Connectivity',
      );
    }
  }

  Future<bool> checkConnection() async {
    final results = await _connectivity.checkConnectivity();
    final online = results.any((r) => r != ConnectivityResult.none);
    _connectivityController.add(online);
    return online;
  }

  void dispose() {
    _subscription?.cancel();
    _connectivityController.close();
    _initialized = false;
  }
}

// Extension for easy access in widgets
extension ConnectivityExt on ConnectivityService {
  Future<T> withConnection<T>({
    required Future<T> Function() onlineAction,
    required T Function() offlineFallback,
  }) async {
    if (isOnline) {
      try {
        return await onlineAction();
      } catch (e) {
        AppLogger.error('Online action failed, using fallback', error: e, tag: 'Connectivity');
        return offlineFallback();
      }
    }
    return offlineFallback();
  }
}