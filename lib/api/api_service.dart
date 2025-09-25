import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/transaction.dart';

class ApiService {
  // Replace with your actual n8n webhook URL
  static const String _baseUrl = 'https://your-n8n-instance.com/webhook/flutter-api';

  Future<List<Transaction>> getTransactions(String userId) async {
    final response = await http.get(Uri.parse('$_baseUrl/transactions?userId=$userId'));

    if (response.statusCode == 200) {
      List<dynamic> body = jsonDecode(response.body);
      List<Transaction> transactions = body
          .map(
            (dynamic item) => Transaction.fromJson(item),
          )
          .toList();
      return transactions;
    } else {
      throw "Failed to load transactions";
    }
  }

  // Example of how you might send a newly categorized transaction
  Future<void> updateTransactionCategory(String transactionId, String categoryId) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/update-category'),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: jsonEncode(<String, String>{
        'transactionId': transactionId,
        'categoryId': categoryId,
      }),
    );

    if (response.statusCode != 200) {
      throw "Failed to update category";
    }
  }
}