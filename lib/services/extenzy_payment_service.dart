import 'dart:convert';

import 'package:http/http.dart' as http;

class ExtenzyCheckout {
  final String url;
  final String sessionId;

  const ExtenzyCheckout({required this.url, required this.sessionId});
}

enum ExtenzyStatus { paid, pending, notFound, unknown }

class ExtenzyPaymentService {
  static const _base = 'https://extenzyhq.com/api/apps-paywall';

  Future<ExtenzyCheckout> initiatePayment({
    required String userId,
    required int amountInSmallestUnit,
    required String currency,
    required String title,
    String? description,
    Map<String, dynamic>? paymentDetails,
  }) async {
    final response = await http.post(
      Uri.parse('$_base/payment'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'user_id': userId,
        'amount': amountInSmallestUnit,
        'currency': currency,
        'title': title,
        'description': ?description,
        'payment_details': ?paymentDetails,
      }),
    );

    if (response.statusCode == 409) {
      throw const ExtenzyAlreadyPaidException();
    }
    if (response.statusCode != 200) {
      throw ExtenzyException(
        'initiate failed (${response.statusCode}): ${response.body}',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return ExtenzyCheckout(
      url: data['url'] as String,
      sessionId: (data['session_id'] as String?) ?? '',
    );
  }

  Future<ExtenzyStatus> checkStatus(String userId) async {
    final response = await http.get(
      Uri.parse('$_base/payment/status/${Uri.encodeComponent(userId)}'),
    );

    if (response.statusCode == 404) return ExtenzyStatus.notFound;
    if (response.statusCode != 200) {
      throw ExtenzyException(
        'status failed (${response.statusCode}): ${response.body}',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    switch (data['status']) {
      case 'paid':
        return ExtenzyStatus.paid;
      case 'pending':
        return ExtenzyStatus.pending;
      case 'not_found':
        return ExtenzyStatus.notFound;
      default:
        return ExtenzyStatus.unknown;
    }
  }
}

class ExtenzyException implements Exception {
  final String message;
  const ExtenzyException(this.message);
  @override
  String toString() => 'ExtenzyException: $message';
}

class ExtenzyAlreadyPaidException extends ExtenzyException {
  const ExtenzyAlreadyPaidException()
    : super('user_id has already been paid');
}
