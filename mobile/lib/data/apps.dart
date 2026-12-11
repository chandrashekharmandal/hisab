import 'package:flutter/painting.dart';

import 'categories.dart';

/// Groups shown in Activity → App Spends.
enum AppGroup {
  shopping('Shopping & pay later', Category.shopping),
  food('Food delivery', Category.food),
  quick('Quick commerce', Category.groceries),
  rides('Rides', Category.travel),
  travel('Travel bookings', Category.travel),
  fun('Movies & events', Category.entertainment);

  const AppGroup(this.label, this.category);
  final String label;
  final Category category;
}

/// An app you spend in, recognised from the merchant name on an SMS,
/// payment notification or WhatsApp message.
class SpendApp {
  const SpendApp(this.id, this.name, this.group, this.color, this.keywords);

  final String id;
  final String name;
  final AppGroup group;
  final Color color;

  /// Lower-case names as they appear on bank SMS / UPI (brand and company).
  final List<String> keywords;

  Category get category => group.category;
}

const spendApps = <SpendApp>[
  SpendApp('snapmint', 'Snapmint', AppGroup.shopping, Color(0xFF00A86B), ['snapmint']),
  SpendApp('amazon', 'Amazon', AppGroup.shopping, Color(0xFFFF9900), [
    'amazon',
    'amzn',
    'amazon pay',
    'amazon seller',
  ]),
  SpendApp('myntra', 'Myntra', AppGroup.shopping, Color(0xFFFF3F6C), ['myntra']),
  SpendApp('flipkart', 'Flipkart', AppGroup.shopping, Color(0xFF2874F0), [
    'flipkart',
    'fkrt',
    'flipkart internet',
  ]),
  SpendApp('meesho', 'Meesho', AppGroup.shopping, Color(0xFF9F2089), ['meesho', 'fashnear']),
  SpendApp('swiggy', 'Swiggy', AppGroup.food, Color(0xFFFC8019), ['swiggy', 'bundl']),
  SpendApp('zomato', 'Zomato', AppGroup.food, Color(0xFFE23744), ['zomato', 'eternal ltd']),
  SpendApp('ownly', 'Ownly', AppGroup.food, Color(0xFF7B3FE4), ['ownly']),
  SpendApp('zepto', 'Zepto', AppGroup.quick, Color(0xFF5E1EB4), [
    'zepto',
    'zep', // card statements cut the name short: "UPI-K-123456-ZEP"
    'zeptonow',
    'kiranakart',
  ]),
  SpendApp('blinkit', 'Blinkit', AppGroup.quick, Color(0xFFF8CB46), [
    'blinkit',
    'blink commerce',
    'grofers',
  ]),
  SpendApp('instamart', 'Swiggy Instamart', AppGroup.quick, Color(0xFFFC8019), [
    'instamart',
    'swiggy instamart',
  ]),
  SpendApp('fkminutes', 'Flipkart Minutes', AppGroup.quick, Color(0xFF2874F0), [
    'flipkart minutes',
    'fk minutes',
  ]),
  SpendApp('amazonnow', 'Amazon Now', AppGroup.quick, Color(0xFFFF9900), ['amazon now']),
  SpendApp('firstclub', 'FirstClub', AppGroup.quick, Color(0xFF111111), [
    'firstclub',
    'first club',
  ]),
  SpendApp('uber', 'Uber', AppGroup.rides, Color(0xFF000000), [
    'uber',
    'uberindia',
    'uber india',
    'ubertrip',
    'uber trip',
  ]),
  SpendApp('rapido', 'Rapido', AppGroup.rides, Color(0xFFFFD60A), ['rapido', 'roppen']),
  SpendApp('goibibo', 'Goibibo', AppGroup.travel, Color(0xFFEC5B24), ['goibibo', 'ibibo']),
  SpendApp('irctc', 'IRCTC', AppGroup.travel, Color(0xFF1C3F94), [
    'irctc',
    'indian railway',
    'rail connect',
  ]),
  SpendApp('district', 'District', AppGroup.fun, Color(0xFF7C3AED), [
    'district',
    'zomato district',
    'orbgen',
  ]),
  SpendApp('pvr', 'PVR INOX', AppGroup.fun, Color(0xFFD4AF37), [
    'pvr',
    'inox',
    'pvrinox',
    'pvr inox',
    'pvr cinemas',
  ]),
  SpendApp('bookmyshow', 'BookMyShow', AppGroup.fun, Color(0xFFE5484D), [
    'bookmyshow',
    'book my show',
    'bigtree',
  ]),
];

/// Longest keyword first, so "swiggy instamart" beats "swiggy" and
/// "amazon now" beats "amazon".
final List<(String, SpendApp)> _byKeyword = [
  for (final a in spendApps)
    for (final k in a.keywords) (k, a),
]..sort((a, b) => b.$1.length.compareTo(a.$1.length));

/// The app named in [text] (merchant, note…), or null.
SpendApp? detectApp(String? text) {
  if (text == null || text.trim().isEmpty) return null;
  final t = ' ${text.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ')} ';
  for (final (k, app) in _byKeyword) {
    // Short names need a whole word ("uber", "pvr"); longer ones a word start
    // ("swiggy" in "swiggylimited").
    final hit = k.length <= 4 ? t.contains(' $k ') : t.contains(' $k');
    if (hit) return app;
  }
  return null;
}

SpendApp? appById(String id) => spendApps.where((a) => a.id == id).firstOrNull;

/// The app a notification comes from, by Android package (installed apps
/// on your phone). Keep in sync with `SHOPPING_APPS` in Kotlin.
const appPackages = <String, String>{
  'com.snapmint.customerapp': 'snapmint',
  'in.amazon.mShop.android.shopping': 'amazon',
  'com.myntra.android': 'myntra',
  'com.flipkart.android': 'flipkart',
  'com.meesho.supply': 'meesho',
  'in.swiggy.android': 'swiggy',
  'com.application.zomato': 'zomato',
  'com.ownly.customer': 'ownly',
  'com.zeptoconsumerapp': 'zepto',
  'com.grofers.customerapp': 'blinkit',
  'com.firstclub.app': 'firstclub',
  'com.ubercab': 'uber',
  'com.rapido.passenger': 'rapido',
  'com.goibibo': 'goibibo',
  'cris.org.in.prs.ima': 'irctc',
  'com.application.zomato.district': 'district',
  'com.bt.bms': 'bookmyshow',
};

SpendApp? appForPackage(String pkg) {
  final id = appPackages[pkg];
  return id == null ? null : appById(id);
}

/// Payment gateways / wallets that hide which app you paid: such payments
/// are worth asking about ("Which app was this?").
final _gateway = RegExp(
  r'razorpay|\brzp\b|payu|cashfree|ccavenue|billdesk|juspay|easebuzz|paytm|phonepe|'
  r'pinelabs|instamojo|cred club|amazon pay|google|gpay|\bind\*|\bupi\b|@',
  caseSensitive: false,
);

bool looksLikeOnlinePayment(String? merchant) => merchant != null && _gateway.hasMatch(merchant);

/// A stable key for a merchant name, used to remember "this merchant is
/// Swiggy" ("BUNDL TECHNOLOGIES PVT LTD" → "bundl technologies pvt").
String merchantKey(String merchant) {
  final words = merchant
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .trim()
      .split(' ')
      .where((w) => w.isNotEmpty && !RegExp(r'^\d+$').hasMatch(w))
      .take(3);
  return words.join(' ');
}

/// Decides the app for a captured payment: your own rules first, then the
/// merchant name, then the full message text, then the notifying app.
SpendApp? classifyApp({
  String? merchant,
  String? text,
  String? package,
  Map<String, String> rules = const {},
}) {
  if (merchant != null) {
    final ruled = rules[merchantKey(merchant)];
    if (ruled != null) return ruled == '-' ? null : appById(ruled);
  }
  return detectApp(merchant) ??
      detectApp(text) ??
      (package == null ? null : appForPackage(package));
}
