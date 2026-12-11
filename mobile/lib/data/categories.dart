import 'apps.dart';

/// Spending and income categories. Ids are stored in the database.
enum Category {
  food('food', 'Food & dining'),
  groceries('groceries', 'Groceries'),
  shopping('shopping', 'Shopping'),
  travel('travel', 'Travel & transport'),
  fuel('fuel', 'Fuel'),
  bills('bills', 'Bills & recharge'),
  rent('rent', 'Rent & home'),
  entertainment('entertainment', 'Entertainment'),
  health('health', 'Health'),
  education('education', 'Education'),
  emi('emi', 'EMI & loans'),
  cash('cash', 'Cash withdrawal'),
  personal('personal', 'Personal care'),
  gifts('gifts', 'Gifts & family'),
  other('other', 'Other'),
  // Money in
  salary('salary', 'Salary'),
  refund('refund', 'Refund & cashback'),
  interest('interest', 'Interest & dividend'),
  received('received', 'Money received'),
  loanTaken('loan', 'Loan received'),
  // Movements
  cardBill('cardBill', 'Card bill payment'),
  transfer('transfer', 'Self transfer'),
  investment('investment', 'Investment'),
  lent('lent', 'Lent to a friend'),
  borrowed('borrowed', 'Borrowed from a friend'),
  settle('settle', 'Split settle-up');

  const Category(this.id, this.label);
  final String id;
  final String label;

  static Category fromId(String? id) =>
      values.firstWhere((c) => c.id == id, orElse: () => Category.other);

  static const spendCategories = [
    food,
    groceries,
    shopping,
    travel,
    fuel,
    bills,
    rent,
    entertainment,
    health,
    education,
    emi,
    cash,
    personal,
    gifts,
    other,
  ];

  static const incomeCategories = [salary, received, refund, interest, loanTaken, other];
}

const _keywords = <Category, List<String>>{
  Category.food: [
    'swiggy',
    'zomato',
    'restaurant',
    'cafe',
    'dominos',
    'pizza',
    'mcdonald',
    'kfc',
    'starbucks',
    'burger',
    'eatclub',
    'food',
  ],
  Category.groceries: [
    'zepto',
    'blinkit',
    'bigbasket',
    'instamart',
    'dmart',
    'grofers',
    'jiomart',
    'grocery',
    'supermarket',
    'more retail',
  ],
  Category.shopping: [
    'amazon',
    'flipkart',
    'myntra',
    'ajio',
    'meesho',
    'nykaa',
    'tata cliq',
    'croma',
    'reliance digital',
    'decathlon',
    'ikea',
  ],
  Category.travel: [
    'uber',
    'ola',
    'rapido',
    'irctc',
    'makemytrip',
    'goibibo',
    'indigo',
    'air india',
    'redbus',
    'metro',
    'fastag',
    'cleartrip',
  ],
  Category.fuel: ['petrol', 'fuel', 'hpcl', 'iocl', 'bpcl', 'indian oil', 'shell', 'nayara'],
  Category.bills: [
    'airtel',
    'jio',
    'vodafone',
    'vi ',
    'bsnl',
    'electricity',
    'bescom',
    'tata power',
    'broadband',
    'recharge',
    'gas',
    'water',
    'act fibernet',
  ],
  Category.entertainment: [
    'netflix',
    'hotstar',
    'prime video',
    'spotify',
    'bookmyshow',
    'pvr',
    'inox',
    'youtube',
    'sonyliv',
    'zee5',
  ],
  Category.health: ['pharmacy', 'apollo', 'medplus', 'hospital', 'clinic', '1mg', 'pharmeasy'],
  Category.education: ['udemy', 'coursera', 'school', 'college', 'byju'],
  Category.emi: ['emi', 'loan', 'bajaj finserv'],
  Category.rent: ['rent', 'nobroker', 'housing'],
  Category.salary: ['salary', 'sal cr', 'payroll'],
  Category.interest: ['interest', 'dividend', 'int.pd', 'int pd'],
};

/// Best guess from a merchant name or note; [Category.other] when unsure.
Category guessCategory(String? text, {bool credit = false}) {
  if (text == null || text.trim().isEmpty) return credit ? Category.received : Category.other;
  // Known apps first: "Swiggy Instamart" is groceries, not food.
  if (!credit) {
    final app = detectApp(text);
    if (app != null) return app.category;
  }
  // Keywords must start at a word boundary: "ola" matches "OLA CABS", not "MOTOROLA".
  final t = ' ${text.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ')} ';
  for (final entry in _keywords.entries) {
    final isIncomeCat = Category.incomeCategories.contains(entry.key);
    if (credit != isIncomeCat) continue;
    for (final k in entry.value) {
      if (t.contains(' $k')) return entry.key;
    }
  }
  return credit ? Category.received : Category.other;
}
