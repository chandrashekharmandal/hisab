package com.hisab.merchant;

import java.util.List;

/** Seeded per user. Patterns are matched against {@link MerchantText#normalize normalised} merchant text. */
final class DefaultMerchantRules {

    /**
     * {@code priority}: lower wins. Sub-brands whose text also contains the parent's name ("SWIGGY INSTAMART",
     * "AMAZON FRESH") use {@link #SUB_BRAND_PRIORITY} so they beat the parent's rule.
     */
    record Seed(String merchant, String categoryKey, List<String> patterns, int priority) {

        Seed(String merchant, String categoryKey, List<String> patterns) {
            this(merchant, categoryKey, patterns, SYSTEM_PRIORITY);
        }
    }

    static final int SYSTEM_PRIORITY = 100;
    static final int SUB_BRAND_PRIORITY = 90;
    static final int USER_PRIORITY = 10;

    static final List<Seed> ALL = List.of(
            new Seed("Swiggy", "FOOD", List.of("SWIGGY")),
            new Seed("Zomato", "FOOD", List.of("ZOMATO")),
            new Seed("Domino's", "FOOD", List.of("DOMINOS")),
            new Seed("EatSure", "FOOD", List.of("EATSURE")),
            new Seed("McDonald's", "FOOD", List.of("MCDONALD")),
            new Seed("KFC", "FOOD", List.of("KFC")),
            new Seed("Pizza Hut", "FOOD", List.of("PIZZA HUT", "PIZZAHUT")),
            new Seed("Starbucks", "FOOD", List.of("STARBUCKS")),
            new Seed("Blinkit", "GROCERIES", List.of("BLINKIT")),
            new Seed("Zepto", "GROCERIES", List.of("ZEPTO")),
            new Seed("BigBasket", "GROCERIES", List.of("BIGBASKET", "BIG BASKET")),
            new Seed("JioMart", "GROCERIES", List.of("JIOMART")),
            new Seed("Licious", "GROCERIES", List.of("LICIOUS")),
            new Seed("Swiggy Instamart", "GROCERIES", List.of("INSTAMART"), SUB_BRAND_PRIORITY),
            new Seed("Flipkart Minutes", "GROCERIES", List.of("FLIPKART MINUTES"), SUB_BRAND_PRIORITY),
            new Seed("Amazon Fresh", "GROCERIES", List.of("AMAZON FRESH", "AMAZON NOW"), SUB_BRAND_PRIORITY),
            new Seed("DMart Ready", "GROCERIES", List.of("DMART", "AVENUE SUPERMARTS")),
            new Seed("Country Delight", "GROCERIES", List.of("COUNTRY DELIGHT", "COUNTRYDELIGHT")),
            new Seed("Amazon", "SHOPPING", List.of("AMAZON")),
            new Seed("Flipkart", "SHOPPING", List.of("FLIPKART")),
            new Seed("Myntra", "SHOPPING", List.of("MYNTRA")),
            new Seed("Ajio", "SHOPPING", List.of("AJIO")),
            new Seed("Meesho", "SHOPPING", List.of("MEESHO")),
            new Seed("Nykaa", "SHOPPING", List.of("NYKAA")),
            new Seed("Tata CLiQ", "SHOPPING", List.of("TATACLIQ", "TATA CLIQ")),
            new Seed("Croma", "SHOPPING", List.of("CROMA")),
            new Seed("Lenskart", "SHOPPING", List.of("LENSKART")),
            new Seed("FirstCry", "SHOPPING", List.of("FIRSTCRY")),
            new Seed("Shopsy", "SHOPPING", List.of("SHOPSY"), SUB_BRAND_PRIORITY),
            new Seed("Snapdeal", "SHOPPING", List.of("SNAPDEAL")),
            new Seed("Nykaa Fashion", "SHOPPING", List.of("NYKAA FASHION", "NYKAAFASHION"), SUB_BRAND_PRIORITY),
            new Seed("Purplle", "SHOPPING", List.of("PURPLLE")),
            new Seed("Tira", "SHOPPING", List.of("TIRA BEAUTY", "TIRABEAUTY")),
            new Seed("Mamaearth", "SHOPPING", List.of("MAMAEARTH", "HONASA")),
            new Seed("Reliance Digital", "SHOPPING", List.of("RELIANCE DIGITAL", "RELIANCEDIGITAL")),
            new Seed("Vijay Sales", "SHOPPING", List.of("VIJAY SALES", "VIJAYSALES")),
            new Seed("boAt", "SHOPPING", List.of("BOAT LIFESTYLE", "IMAGINE MARKETING")),
            new Seed("Pepperfry", "SHOPPING", List.of("PEPPERFRY")),
            new Seed("Urban Ladder", "SHOPPING", List.of("URBAN LADDER", "URBANLADDER")),
            new Seed("IKEA", "SHOPPING", List.of("IKEA")),
            new Seed("Decathlon", "SHOPPING", List.of("DECATHLON")),
            new Seed("Westside", "SHOPPING", List.of("WESTSIDE")),
            new Seed("H&M", "SHOPPING", List.of("HENNES", "H AND M")),
            new Seed("Zara", "SHOPPING", List.of("ZARA", "INDITEX")),
            new Seed("Uniqlo", "SHOPPING", List.of("UNIQLO")),
            new Seed("Shoppers Stop", "SHOPPING", List.of("SHOPPERS STOP", "SHOPPERSSTOP")),
            new Seed("Max Fashion", "SHOPPING", List.of("MAX FASHION", "MAXFASHION")),
            new Seed("Pantaloons", "SHOPPING", List.of("PANTALOONS")),
            new Seed("Bewakoof", "SHOPPING", List.of("BEWAKOOF")),
            new Seed("The Souled Store", "SHOPPING", List.of("SOULED STORE", "SOULEDSTORE")),
            new Seed("CaratLane", "SHOPPING", List.of("CARATLANE")),
            new Seed("Uber", "TRANSPORT", List.of("UBER")),
            new Seed("Ola", "TRANSPORT", List.of("OLACABS", "OLA CABS", "ANI TECHNOLOGIES")),
            new Seed("Rapido", "TRANSPORT", List.of("RAPIDO")),
            new Seed("Indian Oil", "FUEL", List.of("IOCL", "INDIAN OIL")),
            new Seed("HP Petrol", "FUEL", List.of("HPCL")),
            new Seed("Bharat Petroleum", "FUEL", List.of("BPCL")),
            new Seed("Netflix", "SUBSCRIPTIONS", List.of("NETFLIX")),
            new Seed("Spotify", "SUBSCRIPTIONS", List.of("SPOTIFY")),
            new Seed("JioHotstar", "SUBSCRIPTIONS", List.of("HOTSTAR")),
            new Seed("YouTube Premium", "SUBSCRIPTIONS", List.of("YOUTUBE")),
            new Seed("BookMyShow", "ENTERTAINMENT", List.of("BOOKMYSHOW")),
            new Seed("IRCTC", "TRAVEL", List.of("IRCTC")),
            new Seed("MakeMyTrip", "TRAVEL", List.of("MAKEMYTRIP")),
            new Seed("Goibibo", "TRAVEL", List.of("GOIBIBO")),
            new Seed("Cleartrip", "TRAVEL", List.of("CLEARTRIP")),
            new Seed("ixigo", "TRAVEL", List.of("IXIGO")),
            new Seed("redBus", "TRAVEL", List.of("REDBUS")),
            new Seed("Airtel", "UTILITIES", List.of("AIRTEL")),
            new Seed("Apollo Pharmacy", "HEALTH", List.of("APOLLO")),
            new Seed("PharmEasy", "HEALTH", List.of("PHARMEASY")),
            new Seed("Tata 1mg", "HEALTH", List.of("1MG")),
            new Seed("Netmeds", "HEALTH", List.of("NETMEDS")),
            new Seed("Truemeds", "HEALTH", List.of("TRUEMEDS")),
            new Seed("Zerodha", "INVESTMENTS", List.of("ZERODHA")),
            new Seed("Groww", "INVESTMENTS", List.of("GROWW")));

    private DefaultMerchantRules() {
    }
}
