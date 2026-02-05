/// Who bears the transaction fee.
enum FeeBearer {
  customer(0),
  merchant(1);

  final int value;
  const FeeBearer(this.value);
}

/// Supported currencies.
enum Currency {
  ngn('NGN'),
  usd('USD');

  final String value;
  const Currency(this.value);
}

/// Available payment channels.
enum PaymentChannel {
  card('CARD'),
  bank('BANK'),
  ussd('USSD'),
  wallet('WALLET'),
  opay('OPAY'),
  payoutlet('PAYOUTLET');

  final String value;
  const PaymentChannel(this.value);
}

/// Credo API environment.
enum CredoEnvironment {
  /// Demo/sandbox environment (api.credodemo.com)
  demo,

  /// Live/production environment (api.credocentral.com)
  live;

  String get baseUrl => switch (this) {
    demo => 'https://api.credodemo.com',
    live => 'https://api.credocentral.com',
  };

  String get checkoutBaseUrl => switch (this) {
    demo => 'https://pay.credodemo.com',
    live => 'https://pay.credocentral.com',
  };
}

/// Custom field for transaction metadata.
class CustomField {
  final String variableName;
  final dynamic value;
  final String displayName;

  const CustomField({
    required this.variableName,
    required this.value,
    required this.displayName,
  });

  Map<String, dynamic> toMap() => {
    'variable_name': variableName,
    'value': value,
    'display_name': displayName,
  };
}

/// Transaction metadata.
class TransactionMetadata {
  final List<CustomField>? customFields;

  const TransactionMetadata({this.customFields});

  Map<String, dynamic> toMap() => {
    if (customFields != null)
      'customFields': customFields!.map((f) => f.toMap()).toList(),
  };
}

/// Split type for settlement configuration.
enum SplitType {
  /// Split by percentage of transaction amount.
  percentage(0),

  /// Split by flat amount.
  flat(1);

  final int value;
  const SplitType(this.value);
}

/// Split settlement configuration entry.
class SplitEntry {
  /// Concatenated bank code and account number (e.g., "0441234567890").
  final String accountId;

  /// How to calculate the split (percentage or flat amount).
  final SplitType splitType;

  /// Split value (percentage or flat amount depending on [splitType]).
  final num splitValue;

  /// Whether this is the default split.
  final bool isDefault;

  const SplitEntry({
    required this.accountId,
    required this.splitType,
    required this.splitValue,
    required this.isDefault,
  });

  Map<String, dynamic> toMap() => {
    'accountId': accountId,
    'splitType': splitType.value,
    'splitValue': splitValue,
    'isDefault': isDefault ? 1 : 0,
  };
}

/// Payment initialization configuration.
class PaymentInitConfig {
  /// Amount in lowest currency unit (kobo for NGN, cents for USD).
  final int amount;

  /// Customer email address.
  final String email;

  /// Customer phone number.
  final String? customerPhoneNumber;

  /// Customer first name.
  final String? customerFirstName;

  /// Customer last name.
  final String? customerLastName;

  /// Transaction currency.
  final Currency currency;

  /// Unique transaction reference (alphanumeric only).
  /// If not provided, Credo generates one automatically.
  final String? reference;

  /// URL to redirect customer after payment attempt.
  final String? callbackUrl;

  /// Allowed payment channels. If not provided, all channels are shown.
  final List<PaymentChannel>? channels;

  /// Who bears the transaction fee.
  final FeeBearer bearer;

  /// Additional transaction metadata.
  final TransactionMetadata? metadata;

  /// Transaction description/narration.
  final String? narration;

  /// Generate virtual account for transaction.
  /// Requires webhook implementation.
  final bool initializeAccount;

  /// Pause settlement in escrow.
  final bool? pauseSettlement;

  /// Settlement date for paused transaction (yyyy-MM-dd).
  final String? pauseSettlementDate;

  /// Pre-configured split service code from Credo dashboard.
  /// Mutually exclusive with [splitConfiguration].
  final String? serviceCode;

  /// Dynamic split configuration.
  /// Mutually exclusive with [serviceCode].
  final List<SplitEntry>? splitConfiguration;

  const PaymentInitConfig({
    required this.amount,
    required this.email,
    required this.currency,
    required this.bearer,
    this.channels,
    this.customerPhoneNumber,
    this.customerFirstName,
    this.customerLastName,
    this.reference,
    this.callbackUrl,
    this.metadata,
    this.narration,
    this.initializeAccount = false,
    this.pauseSettlement,
    this.pauseSettlementDate,
    this.serviceCode,
    this.splitConfiguration,
  }) : assert(
         serviceCode == null || splitConfiguration == null,
         'Cannot use both serviceCode and splitConfiguration',
       );

  Map<String, dynamic> toMap() => {
    'amount': amount,
    'email': email,
    'currency': currency.value,
    if (channels != null) 'channels': channels!.map((c) => c.value).toList(),
    'bearer': bearer.value,
    if (customerPhoneNumber != null) 'customerPhoneNumber': customerPhoneNumber,
    if (customerFirstName != null) 'customerFirstName': customerFirstName,
    if (customerLastName != null) 'customerLastName': customerLastName,
    if (reference != null) 'reference': reference,
    if (callbackUrl != null) 'callbackUrl': callbackUrl,
    if (metadata != null) 'metadata': metadata!.toMap(),
    if (narration != null) 'narration': narration,
    'initializeAccount': initializeAccount ? 1 : 0,
    if (pauseSettlement != null) 'pauseSettlement': pauseSettlement! ? 1 : 0,
    if (pauseSettlementDate != null) 'pauseSettlementDate': pauseSettlementDate,
    if (serviceCode != null) 'serviceCode': serviceCode,
    if (splitConfiguration != null)
      'splitConfiguration': splitConfiguration!.map((s) => s.toMap()).toList(),
  };
}
