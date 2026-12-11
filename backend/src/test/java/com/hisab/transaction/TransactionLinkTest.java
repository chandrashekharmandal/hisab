package com.hisab.transaction;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.read;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import java.math.BigDecimal;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class TransactionLinkTest extends IntegrationTest {

    private static final String AT = "2026-11-08T12:00:00+05:30";

    private Api api;
    private String alice;
    private String axis;
    private String hdfc;
    private String card;

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
        axis = api.createAccount(alice, "Axis Savings", "BANK_ACCOUNT", "1234");
        hdfc = api.createAccount(alice, "HDFC Savings", "BANK_ACCOUNT", "4321");
        card = api.createAccount(alice, "Axis Neo", "CREDIT_CARD", "9876");
    }

    private String tx(String account, String amount, String direction, String type, String merchant) throws Exception {
        return api.createTransaction(alice, json("accountId", account, "amount", amount, "direction", direction,
                "transactionType", type, "merchantName", merchant, "transactionAt", AT));
    }

    private org.springframework.test.web.servlet.ResultActions link(String from, String other, String type)
            throws Exception {
        return api.post(alice, "/api/v1/transactions/" + from + "/link",
                json("otherTransactionId", other, "linkType", type));
    }

    @Test
    void transferBetweenOwnAccountsMarksBothLegs() throws Exception {
        String debit = tx(axis, "10000", "DEBIT", "EXPENSE", "Self transfer");
        String credit = tx(hdfc, "10000", "CREDIT", "INCOME", "Self transfer");

        link(credit, debit, "TRANSFER")
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.linkType").value("TRANSFER"))
                .andExpect(jsonPath("$.fromTransactionId").value(debit))
                .andExpect(jsonPath("$.toTransactionId").value(credit));

        api.get(alice, "/api/v1/transactions/" + debit)
                .andExpect(jsonPath("$.transactionType").value("TRANSFER"))
                .andExpect(jsonPath("$.category.name").value("Transfers"))
                .andExpect(jsonPath("$.links[0].role").value("FROM"))
                .andExpect(jsonPath("$.links[0].otherTransactionId").value(credit));
        api.get(alice, "/api/v1/transactions/" + credit)
                .andExpect(jsonPath("$.transactionType").value("TRANSFER"))
                .andExpect(jsonPath("$.links[0].role").value("TO"));
        api.get(alice, "/api/v1/transactions?type=EXPENSE").andExpect(jsonPath("$.totalElements").value(0));
        api.get(alice, "/api/v1/transactions?type=INCOME").andExpect(jsonPath("$.totalElements").value(0));
    }

    @Test
    void transferValidation() throws Exception {
        String debit = tx(axis, "500", "DEBIT", "EXPENSE", null);
        String otherDebit = tx(hdfc, "500", "DEBIT", "EXPENSE", null);
        String smallerCredit = tx(hdfc, "400", "CREDIT", "INCOME", null);
        String sameAccountCredit = tx(axis, "500", "CREDIT", "INCOME", null);
        String credit = tx(hdfc, "500", "CREDIT", "INCOME", null);

        link(debit, debit, "TRANSFER").andExpect(status().isBadRequest());
        link(debit, otherDebit, "TRANSFER").andExpect(status().isBadRequest());
        link(debit, smallerCredit, "TRANSFER").andExpect(status().isBadRequest());
        link(debit, sameAccountCredit, "TRANSFER").andExpect(status().isBadRequest());
        link(debit, credit, "MERGE").andExpect(status().isBadRequest());

        link(debit, credit, "TRANSFER").andExpect(status().isCreated());
        String anotherCredit = tx(hdfc, "500", "CREDIT", "INCOME", null);
        link(debit, anotherCredit, "TRANSFER").andExpect(status().isConflict());

        String bob = api.register("bob");
        String bobCredit = api.createTransaction(bob, json("accountId", api.createAccount(bob, "B", "BANK_ACCOUNT", null),
                "amount", "500", "direction", "CREDIT", "transactionType", "INCOME", "transactionAt", AT));
        link(otherDebit, bobCredit, "TRANSFER").andExpect(status().isNotFound());
    }

    @Test
    void cardPurchasePlusBillPaymentIsOneExpense() throws Exception {
        tx(card, "2000", "DEBIT", "EXPENSE", "Amazon");
        String billFromBank = tx(axis, "2000", "DEBIT", "EXPENSE", "CRED card payment");
        String paymentOnCard = tx(card, "2000", "CREDIT", "INCOME", "Payment received");

        link(billFromBank, paymentOnCard, "CARD_PAYMENT").andExpect(status().isCreated());

        api.get(alice, "/api/v1/transactions/" + billFromBank)
                .andExpect(jsonPath("$.transactionType").value("CARD_PAYMENT"))
                .andExpect(jsonPath("$.category.name").value("Card Payments"));
        api.get(alice, "/api/v1/transactions?type=EXPENSE")
                .andExpect(jsonPath("$.totalElements").value(1))
                .andExpect(jsonPath("$.content[0].amount").value("2000.00"));
        api.get(alice, "/api/v1/transactions?type=INCOME").andExpect(jsonPath("$.totalElements").value(0));
    }

    @Test
    void cardPaymentNeedsCreditOnTheCard() throws Exception {
        String bankCredit = tx(axis, "2000", "CREDIT", "INCOME", null);
        String cardDebit = tx(card, "2000", "DEBIT", "EXPENSE", null);
        link(cardDebit, bankCredit, "CARD_PAYMENT").andExpect(status().isBadRequest());

        String hdfcCredit = tx(hdfc, "2000", "CREDIT", "INCOME", null);
        String axisDebit = tx(axis, "2000", "DEBIT", "EXPENSE", null);
        link(axisDebit, hdfcCredit, "CARD_PAYMENT").andExpect(status().isBadRequest());
    }

    @Test
    void refundsReduceTheOriginalUpToItsAmount() throws Exception {
        String purchase = tx(card, "2000", "DEBIT", "EXPENSE", "AMAZON");
        String firstRefund = tx(card, "1500", "CREDIT", "INCOME", "AMAZON REFUND");

        link(purchase, firstRefund, "REFUND")
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.fromTransactionId").value(purchase));
        api.get(alice, "/api/v1/transactions/" + firstRefund)
                .andExpect(jsonPath("$.transactionType").value("REFUND"))
                .andExpect(jsonPath("$.category.name").value("Shopping"));

        String tooMuch = tx(card, "600", "CREDIT", "INCOME", null);
        link(purchase, tooMuch, "REFUND")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.detail").value(
                        "Refunds would exceed the original amount. Remaining refundable: 500.00."));
        String rest = tx(card, "500", "CREDIT", "INCOME", null);
        link(purchase, rest, "REFUND").andExpect(status().isCreated());
        api.get(alice, "/api/v1/transactions/" + purchase).andExpect(jsonPath("$.links", hasSize(2)));

        BigDecimal netSpend = jdbc.queryForObject("""
                SELECT SUM(CASE transaction_type WHEN 'EXPENSE' THEN amount WHEN 'REFUND' THEN -amount ELSE 0 END)
                FROM transactions""", BigDecimal.class);
        org.assertj.core.api.Assertions.assertThat(netSpend).isEqualByComparingTo("0");
    }

    @Test
    void onlyExpensesCanBeRefunded() throws Exception {
        String salary = tx(axis, "1000", "CREDIT", "INCOME", null);
        String investment = tx(axis, "1000", "DEBIT", "INVESTMENT", null);
        link(investment, salary, "REFUND").andExpect(status().isBadRequest());
    }

    @Test
    void unlinkRevertsTransferLegs() throws Exception {
        String debit = tx(axis, "300", "DEBIT", "EXPENSE", null);
        String credit = tx(hdfc, "300", "CREDIT", "INCOME", null);
        String linkId = read(link(debit, credit, "TRANSFER"), "$.id");

        String bob = api.register("bob");
        api.delete(bob, "/api/v1/transactions/" + debit + "/link/" + linkId).andExpect(status().isNotFound());

        api.delete(alice, "/api/v1/transactions/" + debit + "/link/" + linkId).andExpect(status().isNoContent());
        api.get(alice, "/api/v1/transactions/" + debit)
                .andExpect(jsonPath("$.transactionType").value("EXPENSE"))
                .andExpect(jsonPath("$.category").value(nullValue()))
                .andExpect(jsonPath("$.links", hasSize(0)));
        api.get(alice, "/api/v1/transactions/" + credit).andExpect(jsonPath("$.transactionType").value("INCOME"));
        api.delete(alice, "/api/v1/transactions/" + debit + "/link/" + linkId).andExpect(status().isNotFound());
    }

    @Test
    void linkedLegsCannotChangeShape() throws Exception {
        String debit = tx(axis, "300", "DEBIT", "EXPENSE", null);
        String credit = tx(hdfc, "300", "CREDIT", "INCOME", null);
        link(debit, credit, "TRANSFER").andExpect(status().isCreated());

        api.patch(alice, "/api/v1/transactions/" + debit, json("amount", "301")).andExpect(status().isConflict());
        api.patch(alice, "/api/v1/transactions/" + debit, json("accountId", card)).andExpect(status().isConflict());
        api.patch(alice, "/api/v1/transactions/" + debit, json("description", "Rent share"))
                .andExpect(status().isOk());
    }

    @Test
    void deletingALegRemovesTheLink() throws Exception {
        String debit = tx(axis, "300", "DEBIT", "EXPENSE", null);
        String credit = tx(hdfc, "300", "CREDIT", "INCOME", null);
        link(debit, credit, "TRANSFER").andExpect(status().isCreated());

        api.delete(alice, "/api/v1/transactions/" + debit).andExpect(status().isNoContent());
        api.get(alice, "/api/v1/transactions/" + credit).andExpect(jsonPath("$.links", hasSize(0)));
    }
}
