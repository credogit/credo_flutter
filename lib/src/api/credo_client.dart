import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/payment_config.dart';
import '../utils/logger.dart';

/// Result of a payment initialization request.
class PaymentInitResult {
  /// Whether the initialization was successful.
  final bool success;

  /// The checkout URL to load in WebView.
  final String? checkoutUrl;

  /// Transaction reference (either provided or generated).
  final String? reference;

  /// Error message if initialization failed.
  final String? error;

  /// Field-specific validation errors (e.g., {"reference": "Reference must be unique"}).
  final Map<String, String>? fieldErrors;

  /// HTTP status code.
  final int? statusCode;

  const PaymentInitResult._({
    required this.success,
    this.checkoutUrl,
    this.reference,
    this.error,
    this.fieldErrors,
    this.statusCode,
  });

  factory PaymentInitResult.success({
    required String checkoutUrl,
    required String reference,
  }) {
    return PaymentInitResult._(
      success: true,
      checkoutUrl: checkoutUrl,
      reference: reference,
    );
  }

  factory PaymentInitResult.failure({
    required String error,
    Map<String, String>? fieldErrors,
    int? statusCode,
  }) {
    return PaymentInitResult._(
      success: false,
      error: error,
      fieldErrors: fieldErrors,
      statusCode: statusCode,
    );
  }

  /// Whether this failure has field-specific validation errors.
  bool get hasFieldErrors => fieldErrors != null && fieldErrors!.isNotEmpty;
}

/// Credo API client for server-side operations.
///
/// ⚠️ WARNING: Using this client exposes your secret key in the app binary.
/// For production apps, initialize transactions from your backend instead.
class CredoClient {
  /// Your Credo secret key.
  final String publicKey;

  /// API environment (demo or live).
  final CredoEnvironment environment;

  /// HTTP client (injectable for testing).
  final http.Client _httpClient;

  CredoClient({
    required this.publicKey,
    required this.environment,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  /// Initialize a payment transaction.
  ///
  /// Returns a [PaymentInitResult] with the checkout URL on success.
  Future<PaymentInitResult> initializePayment(PaymentInitConfig config) async {
    final url = Uri.parse('${environment.baseUrl}/transaction/initialize');
    final headers = {
      'Authorization': publicKey,
      'Content-Type': 'application/json',
    };
    final requestBody = config.toMap();

    CredoLogger.request(
      method: 'POST',
      url: url,
      headers: headers,
      body: requestBody,
    );

    final stopwatch = Stopwatch()..start();

    try {
      final response = await _httpClient.post(
        url,
        headers: headers,
        body: jsonEncode(requestBody),
      );

      stopwatch.stop();

      CredoLogger.response(
        statusCode: response.statusCode,
        body: response.body,
        duration: stopwatch.elapsed,
      );

      final body = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200) {
        final data = body['data'] as Map<String, dynamic>?;

        if (data != null) {
          final credoRef = data['credoReference'] as String?;
          final reference = data['reference'] as String? ?? config.reference;

          if (credoRef != null) {
            final checkoutUrl = '${environment.checkoutBaseUrl}/v4/$credoRef';

            CredoLogger.info('API', 'Payment initialized successfully');
            CredoLogger.info('API', 'Checkout URL: $checkoutUrl');

            return PaymentInitResult.success(
              checkoutUrl: checkoutUrl,
              reference: reference ?? credoRef,
            );
          }
        }

        final error =
            body['message'] as String? ?? 'Invalid response from server';
        CredoLogger.error('API', 'Initialization failed', error);

        return PaymentInitResult.failure(
          error: error,
          statusCode: response.statusCode,
        );
      }

      final message = body['message'] as String? ?? 'Request failed';
      final fieldErrors = _parseFieldErrors(body['error']);

      CredoLogger.error('API', 'Request failed', message);
      if (fieldErrors != null) {
        CredoLogger.error('API', 'Field errors', fieldErrors.toString());
      }

      return PaymentInitResult.failure(
        error: message,
        fieldErrors: fieldErrors,
        statusCode: response.statusCode,
      );
    } on FormatException catch (e) {
      CredoLogger.error('API', 'Invalid response format', e);
      return PaymentInitResult.failure(error: 'Invalid response format');
    } catch (e) {
      CredoLogger.error('API', 'Network error', e);
      return PaymentInitResult.failure(error: 'Network error: $e');
    }
  }

  /// Parse field-specific errors from the API response.
  Map<String, String>? _parseFieldErrors(dynamic error) {
    if (error == null) return null;

    if (error is Map<String, dynamic>) {
      final result = <String, String>{};
      for (final entry in error.entries) {
        result[entry.key] = entry.value.toString();
      }
      return result.isEmpty ? null : result;
    }

    return null;
  }

  /// Dispose the HTTP client.
  void dispose() {
    _httpClient.close();
  }
}
