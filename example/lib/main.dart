import 'dart:math';

import 'package:flutter/material.dart';
import 'package:credo_flutter/credo_flutter.dart';

void main() {
  // Configure once
  CredoCheckout.configure(
    publicKey: '0PUB0123v80AzP7kLEP2EQUGjG82Fz17',
    environment: CredoEnvironment.demo,
    debug: true,
  );

  runApp(const CredoExampleApp());
}

class CredoExampleApp extends StatelessWidget {
  const CredoExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Credo Flutter Example',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const CheckoutDemoPage(),
    );
  }
}

class CheckoutDemoPage extends StatefulWidget {
  const CheckoutDemoPage({super.key});

  @override
  State<CheckoutDemoPage> createState() => _CheckoutDemoPageState();
}

class _CheckoutDemoPageState extends State<CheckoutDemoPage> {
  String _status = "No payment started";
  bool _loading = false;

  /// Option 1: Use a checkout URL from your backend (RECOMMENDED)
  Future<void> _startWithBackendUrl() async {
    const checkoutUrl = "https://pay.credodemo.com/v4/zTZs00XmH401G2S923KJ";

    final result = await CredoCheckout.open(
      context, // Pass context for simple usage
      checkoutUrl: checkoutUrl,
      timeout: const Duration(minutes: 5),
    );

    _handleResult(result);
  }

  /// Option 2: Initialize and pay in one call
  Future<void> _startWithPay() async {
    setState(() => _loading = true);

    final transRef = generateTransRef();

    final result = await CredoCheckout.pay(
      context,
      PaymentInitConfig(
        amount: 10150,
        email: 'customer@example.com',
        currency: Currency.ngn,
        // channels: [PaymentChannel.card, PaymentChannel.bank],
        bearer: FeeBearer.customer,
        reference: transRef,
        callbackUrl: 'https://yoursite.com/callback',
      ),
      timeout: const Duration(minutes: 5),
      allowUserExit: false,
    );

    setState(() => _loading = false);
    _handleResult(result);
  }

  void _handleResult(CheckoutResult result) {
    setState(() {
      _status = switch (result.status) {
        CheckoutStatus.success =>
          "✅ Success — ${result.transaction?.amount} ${result.transaction?.currency}\nRef: ${result.transaction?.reference}",
        CheckoutStatus.failed =>
          "❌ Failed — ${result.transaction?.message ?? 'Unknown error'}\nRef: ${result.reference ?? 'unknown'}",
        CheckoutStatus.cancelled => "⚠️ Cancelled by user",
        CheckoutStatus.unknown => "❓ Unknown result",
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Credo Checkout Example')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                "Credo Hosted Checkout Demo",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _loading ? null : _startWithBackendUrl,
                child: const Text("With Backend URL"),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loading ? null : _startWithPay,
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text("With CredoCheckout.pay()"),
              ),
              const SizedBox(height: 32),
              Text(
                _status,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String generateTransRef({int length = 20}) {
  const chars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_';

  final random = Random.secure();

  return List.generate(
    length,
    (_) => chars[random.nextInt(chars.length)],
  ).join();
}
