class Transaction {
  final String id;
  final String description;
  final double amount;
  final DateTime date;
  final String category;
  final String merchantName;

  Transaction({
    required this.id,
    required this.description,
    required this.amount,
    required this.date,
    required this.category,
    required this.merchantName,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['id'],
      description: json['description'],
      amount: (json['amount'] as num).toDouble(),
      date: DateTime.parse(json['date']),
      category: json['category'] ?? 'Uncategorized',
      merchantName: json['merchant_name'],
    );
  }
}