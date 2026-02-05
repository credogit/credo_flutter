class CredoCheckoutConfig {
  /// The hosted checkout URL returned from your backend.
  ///
  /// This should be generated server-side by initializing a Credo transaction.
  final String checkoutUrl;

  /// Optional timeout in seconds before checkout auto-closes.
  /// Null = no timeout.
  final Duration? timeout;

  const CredoCheckoutConfig({
    required this.checkoutUrl,
    this.timeout,
  });
}
