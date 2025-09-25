import 'package:flutter/material.dart';
import '../api/api_service.dart';
import '../models/transaction.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({Key? key}) : super(key: key);

  @override
  _TransactionsScreenState createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  late Future<List<Transaction>> futureTransactions;
  final ApiService apiService = ApiService();

  @override
  void initState() {
    super.initState();
    // Replace 'user123' with the actual logged-in user ID
    futureTransactions = apiService.getTransactions('user123');
  }

  void _showCategoryDialog(Transaction transaction) {
    // In a real app, you would fetch categories from your API
    List<String> categories = ['Groceries', 'Transport', 'Entertainment', 'Utilities'];

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Categorize Transaction'),
          content: DropdownButton<String>(
            hint: Text(transaction.category),
            isExpanded: true,
            items: categories.map((String value) {
              return DropdownMenuItem<String>(
                value: value,
                child: Text(value),
              );
            }).toList(),
            onChanged: (newCategory) {
              if (newCategory != null) {
                // Call API to update category
                // For now, just print it
                print('Updating ${transaction.id} to $newCategory');
                // apiService.updateTransactionCategory(transaction.id, newCategoryId);
                Navigator.of(context).pop();
              }
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
      ),
      body: FutureBuilder<List<Transaction>>(
        future: futureTransactions,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No transactions found.'));
          }

          List<Transaction> transactions = snapshot.data!;
          return ListView.builder(
            itemCount: transactions.length,
            itemBuilder: (context, index) {
              final transaction = transactions[index];
              return ListTile(
                leading: CircleAvatar(
                  child: Text(transaction.merchantName.substring(0, 1)),
                ),
                title: Text(transaction.merchantName),
                subtitle: Text(transaction.category),
                trailing: Text(
                  '\$${transaction.amount.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: transaction.amount < 0 ? Colors.red : Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () => _showCategoryDialog(transaction),
              );
            },
          );
        },
      ),
    );
  }
}