import 'dart:async';

import 'package:flutter/material.dart';

import '../api/credo_client.dart';
import '../models/checkout_config.dart';
import '../models/checkout_result.dart';
import '../models/payment_config.dart';
import '../utils/logger.dart';
import 'credo_webview.dart';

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
      CredoCheckoutConfig(checkoutUrl: checkoutUrl, timeout: timeout),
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
  bool _completed = false;
  bool _isLoading = true;

  void _finish(CheckoutResult result, {bool shouldPop = true}) {
    if (_completed) return;
    _completed = true;

    widget.completer.complete(result);

    if (shouldPop && mounted) {
      Navigator.of(context).pop();
    }
  }

  void _handleBackOrSwipe() {
    _finish(CheckoutResult.cancelled(), shouldPop: false);
  }

  @override
  void dispose() {
    if (!_completed) {
      widget.completer.complete(CheckoutResult.cancelled());
    }
    super.dispose();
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
            CredoWebview(
              checkoutUrl: widget.config.checkoutUrl,
              onResult: (result) => _finish(result),
              onLoadingChanged: (loading) =>
                  setState(() => _isLoading = loading),
              timeout: widget.config.timeout,
            ),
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
}
