import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('mihrabPwa')
external JSObject? get _mihrabPwa;

class WebBridgeImpl {
  static bool get isWeb => true;

  static JSObject get _api {
    final api = _mihrabPwa;
    if (api == null) {
      throw StateError('mihrabPwa is not loaded');
    }
    return api;
  }

  /// Calls `window.mihrabPwa[method](...args)` and awaits the result when the
  /// JS side returns a Promise. The value is converted to a Dart object
  /// (`String`, `num`, `bool`, `null`, ...) via [JSAnyUtilityExtension.dartify].
  static Future<Object?> _invoke(
    String method, [
    List<JSAny?> args = const [],
  ]) async {
    final result = _api.callMethodVarArgs<JSAny?>(method.toJS, args);
    if (result != null && result.isA<JSPromise>()) {
      final value = await (result as JSPromise<JSAny?>).toDart;
      return value.dartify();
    }
    return result.dartify();
  }

  static Future<String> requestNotifications() async {
    try {
      final value = await _invoke('requestNotifications');
      return value?.toString() ?? 'denied';
    } catch (_) {
      return 'unsupported';
    }
  }

  static String notificationPermission() {
    try {
      final result = _api.callMethod<JSAny?>('notificationPermission'.toJS);
      return result.dartify()?.toString() ?? 'unsupported';
    } catch (_) {
      return 'unsupported';
    }
  }

  static Future<bool> showNotification({
    required String title,
    required String body,
    String tag = 'mihrab',
  }) async {
    try {
      final value = await _invoke('showNotification', [
        title.toJS,
        body.toJS,
        tag.toJS,
      ]);
      return value == true;
    } catch (_) {
      return false;
    }
  }

  static Future<int> scheduleReminders(List<Map<String, Object?>> items) async {
    try {
      final value = await _invoke('scheduleReminders', [jsonEncode(items).toJS]);
      if (value is num) return value.toInt();
      return int.tryParse(value?.toString() ?? '') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> clearReminders() async {
    try {
      await _invoke('clearReminders');
    } catch (_) {}
  }

  /// Browser geolocation via `pwa.js`.
  ///
  /// Throws a user-facing [String] when the browser rejects the request
  /// (permission denied, timeout, not HTTPS). Any other error (bridge not
  /// loaded, malformed payload) is rethrown so callers can fall back to
  /// Geolocator.
  static Future<({double lat, double lng, double accuracy})> getPosition() async {
    final api = _api;
    Object? value;
    try {
      final result = api.callMethod<JSAny?>('getPosition'.toJS);
      value = result != null && result.isA<JSPromise>()
          ? (await (result as JSPromise<JSAny?>).toDart).dartify()
          : result.dartify();
    } catch (e) {
      throw _rejectionMessage(e);
    }
    final map = jsonDecode(value.toString()) as Map<String, dynamic>;
    return (
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 0,
    );
  }

  static String _rejectionMessage(Object error) {
    final message = error
        .toString()
        .replaceFirst('Exception: ', '')
        .replaceAll('"', '')
        .trim();
    return message.isEmpty ? 'Ошибка GPS' : message;
  }
}
