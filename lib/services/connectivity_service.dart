import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectivityService {
  final Connectivity _connectivity;
  final StreamController<bool> _statusController =
      StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isDisposed = false;

  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity() {
    _subscription = _connectivity.onConnectivityChanged.listen(
      (results) {
        if (!_isDisposed && !_statusController.isClosed) {
          _statusController.add(_hasConnection(results));
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!_isDisposed && !_statusController.isClosed) {
          _statusController.addError(error, stackTrace);
        }
      },
    );
  }

  static bool _hasConnection(List<ConnectivityResult> results) {
    if (results.isEmpty) return false;
    return results.any((result) => result != ConnectivityResult.none);
  }

  Stream<bool> get onStatusChanged => _statusController.stream;

  Future<bool> hasInternet() async {
    final results = await _connectivity.checkConnectivity();
    return _hasConnection(results);
  }

  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    unawaited(_subscription?.cancel());
    _subscription = null;
    if (!_statusController.isClosed) {
      unawaited(_statusController.close());
    }
  }
}
