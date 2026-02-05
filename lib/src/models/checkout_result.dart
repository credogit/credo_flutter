enum CheckoutStatus { success, failed, cancelled, unknown }

/// Transaction details returned by the Credo gateway.
class TransactionDetails {
  /// Primary transaction reference (merchant-provided).
  final String? reference;

  /// Credo transaction reference.
  final String? transRef;

  /// Transaction amount.
  final double? amount;

  /// Currency code (e.g., "NGN").
  final String? currency;

  /// Processor fee charged.
  final double? processorFee;

  /// Message from gateway (e.g., "AUTHENTICATION_SUCCESSFUL").
  final String? message;

  /// Callback URL with transaction details.
  final String? callbackUrl;

  /// Authorization type code.
  final int? authorizationType;

  /// Whether to redirect on error (0 = no, 1 = yes).
  final int? redirectOnError;

  /// Raw status code from gateway (0 = success).
  final int? status;

  const TransactionDetails({
    this.reference,
    this.transRef,
    this.amount,
    this.currency,
    this.processorFee,
    this.message,
    this.callbackUrl,
    this.authorizationType,
    this.redirectOnError,
    this.status,
  });

  /// Parse from gateway postMessage data payload.
  factory TransactionDetails.fromMap(Map<String, dynamic> data) {
    // Extract query params from callbackUrl as fallback source
    final callbackUrl = data['callbackUrl'] as String?;
    final callbackParams = _parseCallbackUrl(callbackUrl);

    // Try data fields first, then fallback to callback URL params
    final reference = _parseString(data['reference']) ??
        _parseString(data['businessRef']) ??
        _parseString(callbackParams['reference']);

    final transRef = _parseString(data['transRef']) ??
        _parseString(data['credoReference']) ??
        _parseString(callbackParams['transRef']);

    final amount = _parseDouble(data['transAmount']) ??
        _parseDouble(data['amount']) ??
        _parseDouble(callbackParams['transAmount']);

    final processorFee = _parseDouble(data['processorFee']) ??
        _parseDouble(callbackParams['processorFee']);

    final message = _parseString(data['errorMessage']) ??
        _parseString(data['message']) ??
        _parseString(callbackParams['errorMessage']);

    final currency = _parseString(data['currency']) ??
        _parseString(callbackParams['currency']);

    final status = _parseInt(data['status']) ?? _parseInt(callbackParams['status']);

    return TransactionDetails(
      reference: reference,
      transRef: transRef,
      amount: amount,
      currency: currency,
      processorFee: processorFee,
      message: message,
      callbackUrl: callbackUrl,
      authorizationType: _parseInt(data['authorizationType']),
      redirectOnError: _parseInt(data['redirectOnError']),
      status: status,
    );
  }

  /// Parse query parameters from callback URL.
  static Map<String, String> _parseCallbackUrl(String? url) {
    if (url == null || url.isEmpty) return {};
    try {
      final uri = Uri.parse(url);
      return uri.queryParameters;
    } catch (_) {
      return {};
    }
  }

  static String? _parseString(dynamic value) {
    if (value == null) return null;
    final str = value.toString();
    return str.isEmpty ? null : str;
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is String) return int.tryParse(value);
    return null;
  }

  @override
  String toString() {
    return 'TransactionDetails(reference: $reference, transRef: $transRef, '
        'amount: $amount, currency: $currency, processorFee: $processorFee, '
        'message: $message, status: $status)';
  }
}

/// Result returned when checkout completes or exits.
class CheckoutResult {
  /// Final checkout status.
  final CheckoutStatus status;

  /// Transaction details from the gateway.
  /// Null for cancelled or unknown states without transaction data.
  final TransactionDetails? transaction;

  /// Field-specific validation errors from payment initialization.
  /// Only present when initialization failed due to invalid input.
  ///
  /// Example:
  /// ```dart
  /// if (result.hasFieldErrors) {
  ///   result.fieldErrors!.forEach((field, error) {
  ///     print('$field: $error');
  ///   });
  /// }
  /// ```
  final Map<String, String>? fieldErrors;

  const CheckoutResult({
    required this.status,
    this.transaction,
    this.fieldErrors,
  });

  /// Success factory helper.
  factory CheckoutResult.success({required TransactionDetails transaction}) {
    return CheckoutResult(
      status: CheckoutStatus.success,
      transaction: transaction,
    );
  }

  /// Failure factory helper.
  factory CheckoutResult.failed({
    TransactionDetails? transaction,
    Map<String, String>? fieldErrors,
  }) {
    return CheckoutResult(
      status: CheckoutStatus.failed,
      transaction: transaction,
      fieldErrors: fieldErrors,
    );
  }

  /// User cancelled / exited checkout.
  factory CheckoutResult.cancelled() {
    return const CheckoutResult(status: CheckoutStatus.cancelled);
  }

  /// Unknown / unexpected state.
  factory CheckoutResult.unknown({TransactionDetails? transaction}) {
    return CheckoutResult(
      status: CheckoutStatus.unknown,
      transaction: transaction,
    );
  }

  /// Convenience getter for transaction reference.
  String? get reference => transaction?.reference ?? transaction?.transRef;

  bool get isSuccess => status == CheckoutStatus.success;
  bool get isFailure => status == CheckoutStatus.failed;
  bool get isCancelled => status == CheckoutStatus.cancelled;

  /// Whether this result has field-specific validation errors.
  bool get hasFieldErrors => fieldErrors != null && fieldErrors!.isNotEmpty;

  @override
  String toString() {
    return 'CheckoutResult(status: $status, transaction: $transaction, fieldErrors: $fieldErrors)';
  }
}
