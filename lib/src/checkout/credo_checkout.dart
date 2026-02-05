import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../api/credo_client.dart';
import '../models/checkout_config.dart';
import '../models/checkout_result.dart';
import '../models/payment_config.dart';
import '../utils/logger.dart';

class CredoCheckout {
  static CredoClient? _client;

  CredoCheckout._();

  /// Configure the SDK with your public key and environment.
  ///
  /// Call this once during app startup.
  ///
  /// Set [debug] to `true` to enable detailed logging of requests,
  /// responses, and WebView events.
  ///
  /// ```dart
  /// CredoCheckout.configure(
  ///   publicKey: 'pk_demo_xxx',
  ///   environment: CredoEnvironment.demo,
  ///   debug: true, // Enable debug logging
  /// );
  /// ```
  static void configure({
    required String publicKey,
    CredoEnvironment environment = CredoEnvironment.live,
    bool debug = false,
  }) {
    CredoLogger.setEnabled(debug);
    if (debug) {
      CredoLogger.info('Config', 'Credo SDK configured');
      CredoLogger.info('Config', 'Environment: ${environment.name}');
      CredoLogger.info('Config', 'Base URL: ${environment.baseUrl}');
    }
    _client?.dispose();
    _client = CredoClient(publicKey: publicKey, environment: environment);
  }

  /// Initialize and open checkout in one call.
  ///
  /// Requires [configure] to be called first.
  ///
  /// ```dart
  /// final config = PaymentInitConfig(amount: 10000, ...);
  /// final result = await CredoCheckout.pay(
  ///   context,
  ///   config,
  /// );
  /// ```
  static Future<CheckoutResult> pay(
    BuildContext context,
    PaymentInitConfig config, {
    Duration? timeout,
  }) async {
    assert(_client != null, 'Call CredoCheckout.configure() first');

    final initResult = await _client!.initializePayment(config);

    if (!initResult.success) {
      return CheckoutResult.failed(
        transaction: TransactionDetails(
          reference: config.reference,
          message: initResult.error,
        ),
        fieldErrors: initResult.fieldErrors,
      );
    }

    if (!context.mounted) {
      return CheckoutResult.cancelled();
    }

    return _openCheckout(
      context,
      CredoCheckoutConfig(
        checkoutUrl: initResult.checkoutUrl!,
        timeout: timeout,
      ),
    );
  }

  /// Opens checkout with a URL from your backend.
  ///
  /// Use this if you initialize transactions server-side.
  ///
  /// ```dart
  /// final result = await CredoCheckout.open(context, checkoutUrl: url);
  /// ```
  static Future<CheckoutResult> open(
    BuildContext context, {
    required String checkoutUrl,
    Duration? timeout,
  }) {
    return _openCheckout(
      context,
      CredoCheckoutConfig(
        checkoutUrl: checkoutUrl,
        timeout: timeout,
      ),
    );
  }

  static Future<CheckoutResult> _openCheckout(
    BuildContext context,
    CredoCheckoutConfig config,
  ) async {
    final completer = Completer<CheckoutResult>();

    CredoLogger.checkout('Opening checkout page', {
      'url': config.checkoutUrl,
      'timeout': config.timeout?.inSeconds,
    });

    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            _CredoCheckoutPage(config: config, completer: completer),
      ),
    );

    return completer.future;
  }
}

class _CredoCheckoutPage extends StatefulWidget {
  final CredoCheckoutConfig config;
  final Completer<CheckoutResult> completer;

  const _CredoCheckoutPage({required this.config, required this.completer});

  @override
  State<_CredoCheckoutPage> createState() => _CredoCheckoutPageState();
}

class _CredoCheckoutPageState extends State<_CredoCheckoutPage> {
  late final WebViewController _controller;
  Timer? _timeoutTimer;
  bool _completed = false;
  bool _isLoading = true;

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
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (url) async {
            CredoLogger.webview('Page finished loading', url);
            CredoLogger.webview('Injecting JavaScript bridge');
            await _controller.runJavaScript(_bridgeScript);
            if (mounted) setState(() => _isLoading = false);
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
      ..loadRequest(Uri.parse(widget.config.checkoutUrl));

    CredoLogger.webview('Loading URL', widget.config.checkoutUrl);

    if (widget.config.timeout != null) {
      CredoLogger.info(
        'Checkout',
        'Timeout set: ${widget.config.timeout!.inSeconds}s',
      );
      _timeoutTimer = Timer(widget.config.timeout!, () {
        CredoLogger.checkout('Checkout timed out');
        _finish(CheckoutResult.unknown());
      });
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
        _finish(result);
      }
    } catch (e) {
      CredoLogger.error('WebView', 'Failed to parse message', e);
    }
  }

  void _finish(CheckoutResult result, {bool shouldPop = true}) {
    if (_completed) return;

    _completed = true;
    _timeoutTimer?.cancel();

    CredoLogger.checkout('Checkout completed', {
      'status': result.status.name,
      'reference': result.reference,
    });

    widget.completer.complete(result);

    if (shouldPop && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();

    if (!_completed) {
      widget.completer.complete(CheckoutResult.cancelled());
    }

    super.dispose();
  }

  void _handleBackOrSwipe() {
    // System already popped the route, don't pop again
    _finish(CheckoutResult.cancelled(), shouldPop: false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _handleBackOrSwipe();
        }
      },
      child: Scaffold(
        appBar: AppBar(toolbarHeight: 0),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_isLoading)
              const ColoredBox(
                color: Colors.white,
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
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
