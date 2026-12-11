package com.hisab.transaction;

import com.hisab.category.CategoryType;

/** What the money did. Analytics depend only on this, never on the payment method. */
public enum TransactionType {
    EXPENSE(Direction.DEBIT, CategoryType.EXPENSE),
    INCOME(Direction.CREDIT, CategoryType.INCOME),
    REFUND(Direction.CREDIT, CategoryType.EXPENSE),
    TRANSFER(null, CategoryType.TRANSFER),
    CARD_PAYMENT(null, CategoryType.TRANSFER),
    INVESTMENT(Direction.DEBIT, CategoryType.INVESTMENT),
    ATM_WITHDRAWAL(Direction.DEBIT, CategoryType.TRANSFER);

    private final Direction requiredDirection;
    private final CategoryType categoryType;

    TransactionType(Direction requiredDirection, CategoryType categoryType) {
        this.requiredDirection = requiredDirection;
        this.categoryType = categoryType;
    }

    public boolean allows(Direction direction) {
        return requiredDirection == null || requiredDirection == direction;
    }

    public Direction requiredDirection() {
        return requiredDirection;
    }

    /** A refund is filed under the expense category it reverses; transfers under a TRANSFER category. */
    public CategoryType categoryType() {
        return categoryType;
    }
}
