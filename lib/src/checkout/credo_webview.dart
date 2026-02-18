import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/checkout_result.dart';
import '../utils/logger.dart';

/// A standalone WebView widget for Credo checkout.
///
/// Use this when you need full control over how the checkout is presented —
/// in a modal bottom sheet, a custom page with your own AppBar, inline, etc.
///
/// ```dart
/// CredoWebview(
///   checkoutUrl: 'https://pay.credodemo.com/v4/...',
///   onResult: (result) {
///     Navigator.pop(context);
///     // handle result
///   },
/// )
/// ```
class CredoWebview extends StatefulWidget {
  /// The checkout URL to load.
  final String checkoutUrl;

  /// Called when checkout completes (success, failure, or user close within gateway).
  ///
  /// This is called exactly once. If the widget is disposed before a result
  /// is received, it fires with [CheckoutResult.cancelled].
  final ValueChanged<CheckoutResult> onResult;

  /// Called when the WebView loading state changes.
  ///
  /// `true` when a page starts loading, `false` when it finishes.
  /// Use this to show/hide a loading indicator in your custom UI.
  final ValueChanged<bool>? onLoadingChanged;

  /// Optional timeout. If set, checkout auto-completes with
  /// [CheckoutStatus.unknown] after this duration.
  final Duration? timeout;

  const CredoWebview({
    super.key,
    required this.checkoutUrl,
    required this.onResult,
    this.onLoadingChanged,
    this.timeout,
  });

  @override
  State<CredoWebview> createState() => _CredoWebviewState();
}

class _CredoWebviewState extends State<CredoWebview> {
  late final WebViewController _controller;
  Timer? _timeoutTimer;
  bool _completed = false;

  @override
  void initState() {
    super.initState();

    CredoLogger.webview('Initializing WebView');

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'CredoSDK',
        onMessageReceived: (message) {
          _handleMessage(message.message);
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            CredoLogger.webview('Page started loading', url);
            widget.onLoadingChanged?.call(true);
          },
          onPageFinished: (url) async {
            CredoLogger.webview('Page finished loading', url);
            CredoLogger.webview('Injecting JavaScript bridge');
            await _controller.runJavaScript(_bridgeScript);
            widget.onLoadingChanged?.call(false);
          },
          onWebResourceError: (error) {
            CredoLogger.error(
              'WebView',
              'Resource error: ${error.description}',
              'Code: ${error.errorCode}, Type: ${error.errorType}',
            );
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.checkoutUrl));

    CredoLogger.webview('Loading URL', widget.checkoutUrl);

    if (widget.timeout != null) {
      CredoLogger.info(
        'Checkout',
        'Timeout set: ${widget.timeout!.inSeconds}s',
      );
      _timeoutTimer = Timer(widget.timeout!, () {
        CredoLogger.checkout('Checkout timed out');
        _complete(CheckoutResult.unknown());
      });
    }
  }

  void _handleMessage(String raw) {
    CredoLogger.webview('Received postMessage', raw);

    try {
      final decoded = jsonDecode(raw);

      if (decoded is Map<String, dynamic>) {
        CredoLogger.checkout(
          'Gateway message: ${decoded['type']}',
          decoded['data'] as Map<String, dynamic>?,
        );
        final result = _mapGatewayMessage(decoded);
        _complete(result);
      }
    } catch (e) {
      CredoLogger.error('WebView', 'Failed to parse message', e);
    }
  }

  CheckoutResult _mapGatewayMessage(Map<String, dynamic> message) {
    final data = message['data'] as Map<String, dynamic>?;
    final transaction = data != null ? TransactionDetails.fromMap(data) : null;

    switch (message['type']) {
      case 'click.close':
        return CheckoutResult.cancelled();

      case 'transaction.successful':
        return CheckoutResult.success(transaction: transaction!);

      case 'transaction.failed':
        return CheckoutResult.failed(transaction: transaction);

      default:
        return CheckoutResult.unknown(transaction: transaction);
    }
  }

  void _complete(CheckoutResult result) {
    if (_completed) return;

    _completed = true;
    _timeoutTimer?.cancel();

    CredoLogger.checkout('Checkout completed', {
      'status': result.status.name,
      'reference': result.reference,
    });

    widget.onResult(result);
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();

    if (!_completed) {
      _completed = true;
      widget.onResult(CheckoutResult.cancelled());
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }

  String get _bridgeScript => '''
(function () {
  function forward(message) {
    try {
      if (window.CredoSDK && window.CredoSDK.postMessage) {
        window.CredoSDK.postMessage(JSON.stringify(message));
      }
    } catch (e) {}
  }

  function patch(target) {
    if (!target || !target.postMessage) return;

    const original = target.postMessage;

    target.postMessage = function(message, targetOrigin, transfer) {
      forward(message);
      return original.apply(this, arguments);
    };
  }

  patch(window);
  patch(window.parent);
  if (window.parent && window.parent.parent) {
    patch(window.parent.parent);
  }
})();
''';
}
