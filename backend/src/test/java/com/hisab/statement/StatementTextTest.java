package com.hisab.statement;

import static org.assertj.core.api.Assertions.assertThat;

import com.hisab.transaction.Direction;
import com.hisab.transaction.PaymentMethod;
import com.hisab.transaction.TransactionType;
import org.junit.jupiter.api.Test;

class StatementTextTest {

    @Test
    void extractsMerchantFromNarrations() {
        assertThat(StatementText.merchant("UPI/629812345678/SWIGGY/swiggy@icici/Pay")).isEqualTo("SWIGGY");
        assertThat(StatementText.merchant("NEFT-HDFC0000123-ACME CORP-SALARY NOV")).isEqualTo("ACME CORP");
        assertThat(StatementText.merchant("ATW-512345XXXXXX1234-ATM MUMBAI")).isEqualTo("ATM MUMBAI");
        assertThat(StatementText.merchant("123456")).isEqualTo("123456");
        assertThat(StatementText.merchant(null)).isNull();
    }

    @Test
    void infersMethodAndType() {
        assertThat(StatementText.paymentMethod("UPI/1/SWIGGY")).isEqualTo(PaymentMethod.UPI);
        assertThat(StatementText.paymentMethod("IMPS-123-RAHUL")).isEqualTo(PaymentMethod.NEFT_IMPS_RTGS);
        assertThat(StatementText.paymentMethod("ATW-512345-ATM")).isEqualTo(PaymentMethod.ATM);
        assertThat(StatementText.paymentMethod("NACH DR BAJAJ FIN")).isEqualTo(PaymentMethod.AUTOPAY);
        assertThat(StatementText.transactionType(Direction.DEBIT, PaymentMethod.ATM))
                .isEqualTo(TransactionType.ATM_WITHDRAWAL);
        assertThat(StatementText.transactionType(Direction.DEBIT, PaymentMethod.UPI))
                .isEqualTo(TransactionType.EXPENSE);
        assertThat(StatementText.transactionType(Direction.CREDIT, PaymentMethod.ATM))
                .isEqualTo(TransactionType.INCOME);
    }
}
