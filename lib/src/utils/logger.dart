import 'dart:convert';
import 'dart:developer' as developer;

/// Internal logger for Credo SDK debug output.
class CredoLogger {
  static bool _enabled = false;

  static void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  static bool get isEnabled => _enabled;

  static void _log(String category, String message) {
    if (!_enabled) return;

    final timestamp = DateTime.now().toIso8601String().substring(11, 23);
    developer.log(
      '[$timestamp] $message',
      name: 'CredoSDK:$category',
    );
  }

  /// Log an info message.
  static void info(String category, String message) {
    _log(category, message);
  }

  /// Log a request with formatted details.
  static void request({
    required String method,
    required Uri url,
    required Map<String, String> headers,
    dynamic body,
  }) {
    if (!_enabled) return;

    final buffer = StringBuffer()
      ..writeln('╔══════════════════════════════════════════════════════════')
      ..writeln('║ REQUEST')
      ..writeln('╠══════════════════════════════════════════════════════════')
      ..writeln('║ $method ${url.toString()}')
      ..writeln('╠──────────────────────────────────────────────────────────')
      ..writeln('║ Headers:');

    for (final entry in headers.entries) {
      final value = entry.key.toLowerCase() == 'authorization'
          ? _maskKey(entry.value)
          : entry.value;
      buffer.writeln('║   ${entry.key}: $value');
    }

    if (body != null) {
      buffer
        ..writeln('╠──────────────────────────────────────────────────────────')
        ..writeln('║ Body:');

      final formatted = _formatJson(body);
      for (final line in formatted.split('\n')) {
        buffer.writeln('║   $line');
      }
    }

    buffer.write('╚══════════════════════════════════════════════════════════');

    _log('HTTP', buffer.toString());
  }

  /// Log a response with formatted details.
  static void response({
    required int statusCode,
    required String body,
    Duration? duration,
  }) {
    if (!_enabled) return;

    final durationStr = duration != null ? ' (${duration.inMilliseconds}ms)' : '';
    final buffer = StringBuffer()
      ..writeln('╔══════════════════════════════════════════════════════════')
      ..writeln('║ RESPONSE$durationStr')
      ..writeln('╠══════════════════════════════════════════════════════════')
      ..writeln('║ Status: $statusCode ${_statusText(statusCode)}')
      ..writeln('╠──────────────────────────────────────────────────────────')
      ..writeln('║ Body:');

    final formatted = _formatJson(body);
    for (final line in formatted.split('\n')) {
      buffer.writeln('║   $line');
    }

    buffer.write('╚══════════════════════════════════════════════════════════');

    _log('HTTP', buffer.toString());
  }

  /// Log an error.
  static void error(String category, String message, [Object? error]) {
    if (!_enabled) return;

    final buffer = StringBuffer()
      ..writeln('╔══════════════════════════════════════════════════════════')
      ..writeln('║ ERROR: $message')
      ..writeln('╠══════════════════════════════════════════════════════════');

    if (error != null) {
      buffer.writeln('║ $error');
    }

    buffer.write('╚══════════════════════════════════════════════════════════');

    _log(category, buffer.toString());
  }

  /// Log WebView events.
  static void webview(String event, [String? details]) {
    if (!_enabled) return;

    final message = details != null ? '$event: $details' : event;
    _log('WebView', '🌐 $message');
  }

  /// Log checkout flow events.
  static void checkout(String event, [Map<String, dynamic>? data]) {
    if (!_enabled) return;

    if (data != null) {
      _log('Checkout', '💳 $event\n${_formatJson(data)}');
    } else {
      _log('Checkout', '💳 $event');
    }
  }

  static String _maskKey(String key) {
    if (key.length <= 8) return '***';
    return '${key.substring(0, 8)}...${key.substring(key.length - 4)}';
  }

  static String _formatJson(dynamic data) {
    try {
      final parsed = data is String ? jsonDecode(data) : data;
      return const JsonEncoder.withIndent('  ').convert(parsed);
    } catch (_) {
      return data.toString();
    }
  }

  static String _statusText(int code) {
    return switch (code) {
      200 => 'OK',
      201 => 'Created',
      400 => 'Bad Request',
      401 => 'Unauthorized',
      403 => 'Forbidden',
      404 => 'Not Found',
      422 => 'Unprocessable Entity',
      500 => 'Internal Server Error',
      _ => '',
    };
  }
}
