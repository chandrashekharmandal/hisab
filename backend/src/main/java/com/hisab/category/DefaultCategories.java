package com.hisab.category;

import java.util.List;

/** Seeded once per user on registration. Keys are stable; names, icons and colours are user-editable. */
public final class DefaultCategories {

    public static final String TRANSFERS = "TRANSFERS";
    public static final String CARD_PAYMENTS = "CARD_PAYMENTS";

    record Seed(String key, String name, CategoryType type, String icon, String color) {
    }

    static final List<Seed> ALL = List.of(
            new Seed("FOOD", "Food & Dining", CategoryType.EXPENSE, "restaurant", "#E4572E"),
            new Seed("GROCERIES", "Groceries", CategoryType.EXPENSE, "shopping_basket", "#4CAF50"),
            new Seed("SHOPPING", "Shopping", CategoryType.EXPENSE, "shopping_bag", "#8E44AD"),
            new Seed("TRANSPORT", "Transportation", CategoryType.EXPENSE, "directions_car", "#2E86DE"),
            new Seed("FUEL", "Fuel", CategoryType.EXPENSE, "local_gas_station", "#D35400"),
            new Seed("RENT", "Rent", CategoryType.EXPENSE, "home", "#6D4C41"),
            new Seed("UTILITIES", "Utilities", CategoryType.EXPENSE, "bolt", "#F1C40F"),
            new Seed("ENTERTAINMENT", "Entertainment", CategoryType.EXPENSE, "movie", "#E91E63"),
            new Seed("TRAVEL", "Travel", CategoryType.EXPENSE, "flight", "#00ACC1"),
            new Seed("HEALTH", "Healthcare", CategoryType.EXPENSE, "local_hospital", "#C0392B"),
            new Seed("EDUCATION", "Education", CategoryType.EXPENSE, "school", "#3F51B5"),
            new Seed("EMI", "EMI & Loans", CategoryType.EXPENSE, "account_balance", "#607D8B"),
            new Seed("SUBSCRIPTIONS", "Subscriptions", CategoryType.EXPENSE, "subscriptions", "#9C27B0"),
            new Seed("FEES", "Fees & Charges", CategoryType.EXPENSE, "receipt_long", "#795548"),
            new Seed("OTHER_EXPENSE", "Other", CategoryType.EXPENSE, "more_horiz", "#9E9E9E"),
            new Seed("SALARY", "Salary", CategoryType.INCOME, "payments", "#2E7D32"),
            new Seed("INTEREST", "Interest", CategoryType.INCOME, "savings", "#388E3C"),
            new Seed("OTHER_INCOME", "Other Income", CategoryType.INCOME, "attach_money", "#43A047"),
            new Seed("INVESTMENTS", "Investments", CategoryType.INVESTMENT, "trending_up", "#1565C0"),
            new Seed(TRANSFERS, "Transfers", CategoryType.TRANSFER, "swap_horiz", "#757575"),
            new Seed(CARD_PAYMENTS, "Card Payments", CategoryType.TRANSFER, "credit_card", "#616161"));

    private DefaultCategories() {
    }
}
