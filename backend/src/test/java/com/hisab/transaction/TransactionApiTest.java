package com.hisab.transaction;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.read;
import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class TransactionApiTest extends IntegrationTest {

    private static final String AT = "2026-11-08T14:30:00+05:30";

    private Api api;
    private String alice;
    private String bob;
    private String bank;

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
        bob = api.register("bob");
        bank = api.createAccount(alice, "Axis Savings", "BANK_ACCOUNT", "1234");
    }

    private String expense(String amount, String merchant) {
        return json("accountId", bank, "amount", amount, "direction", "DEBIT", "transactionType", "EXPENSE",
                "paymentMethod", "UPI", "merchantName", merchant, "transactionAt", AT);
    }

    @Test
    void createsExpenseAndCategorisesFromMerchantRule() throws Exception {
        String id = read(api.post(alice, "/api/v1/transactions", expense("450.00", "SWIGGY*ORDER 8812"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.amount").value("450.00"))
                .andExpect(jsonPath("$.currency").value("INR"))
                .andExpect(jsonPath("$.accountName").value("Axis Savings"))
                .andExpect(jsonPath("$.direction").value("DEBIT"))
                .andExpect(jsonPath("$.transactionType").value("EXPENSE"))
                .andExpect(jsonPath("$.paymentMethod").value("UPI"))
                .andExpect(jsonPath("$.category.name").value("Food & Dining"))
                .andExpect(jsonPath("$.merchantId").isNotEmpty())
                .andExpect(jsonPath("$.transactionAt").value(AT))
                .andExpect(jsonPath("$.source").value("MANUAL"))
                .andExpect(jsonPath("$.isPending").value(false))
                .andExpect(jsonPath("$.links", hasSize(0))), "$.id");

        String fingerprint = jdbc.queryForObject("SELECT fingerprint FROM transactions WHERE id = ?::uuid",
                String.class, id);
        assertThat(fingerprint).matches("[0-9a-f]{64}");
    }

    @Test
    void returnsTimesInUserTimezoneAndAcceptsNumericAmounts() throws Exception {
        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", 1200.5, "direction", "CREDIT",
                        "transactionType", "INCOME", "transactionAt", "2026-11-08T09:00:00Z"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.amount").value("1200.50"))
                .andExpect(jsonPath("$.transactionAt").value(AT))
                .andExpect(jsonPath("$.paymentMethod").value("OTHER"))
                .andExpect(jsonPath("$.category").value(nullValue()));
    }

    @Test
    void explicitCategoryWinsAndMismatchedRuleCategoryIsIgnored() throws Exception {
        String groceries = api.categoryId(alice, "GROCERIES");
        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", "300", "direction", "DEBIT",
                        "transactionType", "EXPENSE", "merchantName", "Swiggy Instamart", "categoryId", groceries,
                        "transactionAt", AT))
                .andExpect(jsonPath("$.category.name").value("Groceries"));

        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", "300", "direction", "CREDIT",
                        "transactionType", "INCOME", "merchantName", "SWIGGY", "transactionAt", AT))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.category").value(nullValue()));
    }

    @Test
    void rejectsInvalidAmounts() throws Exception {
        for (String amount : new String[] {"0", "-5", "1.005", "1234567890123.00"}) {
            api.post(alice, "/api/v1/transactions", expense(amount, "X"))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.errors[0].field").value("amount"));
        }
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions", Integer.class)).isZero();
    }

    @Test
    void rejectsImpossibleTypeAndDirection() throws Exception {
        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", "10", "direction", "DEBIT",
                        "transactionType", "INCOME", "transactionAt", AT))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.detail").value("A INCOME transaction must be a CREDIT."));
        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", "10", "direction", "CREDIT",
                        "transactionType", "EXPENSE", "transactionAt", AT))
                .andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", "10", "direction", "DEBIT",
                        "transactionType", "REFUND", "transactionAt", AT))
                .andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", "10", "direction", "CREDIT",
                        "transactionType", "TRANSFER", "transactionAt", AT))
                .andExpect(status().isCreated());
    }

    @Test
    void rejectsCategoryOfWrongType() throws Exception {
        String salary = api.categoryId(alice, "SALARY");
        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", "10", "direction", "DEBIT",
                        "transactionType", "EXPENSE", "categoryId", salary, "transactionAt", AT))
                .andExpect(status().isBadRequest());
    }

    @Test
    void rejectsFutureDatesAndArchivedAccounts() throws Exception {
        String future = OffsetDateTime.now(ZoneOffset.UTC).plusDays(3).toString();
        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", "10", "direction", "DEBIT",
                        "transactionType", "EXPENSE", "transactionAt", future))
                .andExpect(status().isBadRequest());

        api.delete(alice, "/api/v1/accounts/" + bank).andExpect(status().isNoContent());
        api.post(alice, "/api/v1/transactions", expense("10", "X")).andExpect(status().isBadRequest());
    }

    @Test
    void rejectsReferencesToOtherUsersData() throws Exception {
        String bobsAccount = api.createAccount(bob, "Bob Savings", "BANK_ACCOUNT", "5555");
        api.post(alice, "/api/v1/transactions", json("accountId", bobsAccount, "amount", "10", "direction", "DEBIT",
                        "transactionType", "EXPENSE", "transactionAt", AT))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.detail").value("Account not found."));
        String bobsFood = api.categoryId(bob, "FOOD");
        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", "10", "direction", "DEBIT",
                        "transactionType", "EXPENSE", "categoryId", bobsFood, "transactionAt", AT))
                .andExpect(status().isNotFound());
    }

    @Test
    void sameReferenceOnSameAccountAndDirectionIsRejected() throws Exception {
        String other = api.createAccount(alice, "HDFC Savings", "BANK_ACCOUNT", "4321");
        String withRef = json("accountId", bank, "amount", "450", "direction", "DEBIT", "transactionType",
                "EXPENSE", "externalTransactionId", "629812345678", "transactionAt", AT);

        api.post(alice, "/api/v1/transactions", withRef).andExpect(status().isCreated());
        api.post(alice, "/api/v1/transactions", withRef).andExpect(status().isConflict());
        api.post(alice, "/api/v1/transactions", json("accountId", bank, "amount", "450", "direction", "CREDIT",
                "transactionType", "REFUND", "externalTransactionId", "629812345678", "transactionAt", AT))
                .andExpect(status().isCreated());
        api.post(alice, "/api/v1/transactions", json("accountId", other, "amount", "450", "direction", "DEBIT",
                "transactionType", "EXPENSE", "externalTransactionId", "629812345678", "transactionAt", AT))
                .andExpect(status().isCreated());
    }

    @Test
    void twoIdenticalPurchasesWithoutReferenceAreBothKept() throws Exception {
        api.post(alice, "/api/v1/transactions", expense("450", "Swiggy")).andExpect(status().isCreated());
        api.post(alice, "/api/v1/transactions", expense("450", "Swiggy")).andExpect(status().isCreated());
        assertThat(jdbc.queryForObject("SELECT count(DISTINCT id) FROM transactions", Integer.class)).isEqualTo(2);
    }

    @Test
    void clientIdRetryReturnsExistingTransaction() throws Exception {
        String id = UUID.randomUUID().toString();
        String body = json("id", id, "accountId", bank, "amount", "99", "direction", "DEBIT",
                "transactionType", "EXPENSE", "transactionAt", AT);

        api.post(alice, "/api/v1/transactions", body).andExpect(status().isCreated());
        api.post(alice, "/api/v1/transactions", body).andExpect(status().isOk()).andExpect(jsonPath("$.id").value(id));
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions", Integer.class)).isEqualTo(1);
    }

    @Test
    void getAndDeleteAreScopedToOwner() throws Exception {
        String id = api.createTransaction(alice, expense("50", "Chai"));
        String path = "/api/v1/transactions/" + id;

        api.get(bob, path).andExpect(status().isNotFound());
        api.delete(bob, path).andExpect(status().isNotFound());
        api.get(alice, path).andExpect(status().isOk());

        api.delete(alice, path).andExpect(status().isNoContent());
        api.get(alice, path).andExpect(status().isNotFound());
    }

    @Test
    void patchUpdatesAndRevalidates() throws Exception {
        String id = api.createTransaction(alice, expense("450", "Swiggy"));
        String path = "/api/v1/transactions/" + id;
        String createdUpdatedAt = read(api.get(alice, path), "$.updatedAt");

        api.patch(alice, path, json("amount", "500", "description", "Dinner", "merchantName", "Zomato Ltd"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.amount").value("500.00"))
                .andExpect(jsonPath("$.description").value("Dinner"))
                .andExpect(jsonPath("$.merchantName").value("Zomato Ltd"))
                .andExpect(jsonPath("$.category.name").value("Food & Dining"))
                .andExpect(jsonPath("$.updatedAt").value(not(createdUpdatedAt)));

        api.patch(alice, path, json("transactionType", "INCOME")).andExpect(status().isBadRequest());
        api.patch(alice, path, json("transactionType", "INCOME", "direction", "CREDIT"))
                .andExpect(status().isBadRequest());
        api.patch(alice, path, json("transactionType", "INCOME", "direction", "CREDIT",
                        "categoryId", api.categoryId(alice, "OTHER_INCOME")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.category.name").value("Other Income"));

        api.patch(alice, path, json("merchantName", "", "description", ""))
                .andExpect(jsonPath("$.merchantName").value(nullValue()))
                .andExpect(jsonPath("$.merchantId").value(nullValue()))
                .andExpect(jsonPath("$.description").value(nullValue()));
        api.patch(alice, path, json("amount", "0")).andExpect(status().isBadRequest());
    }

    @Test
    void patchCannotDuplicateAReference() throws Exception {
        api.createTransaction(alice, json("accountId", bank, "amount", "1", "direction", "DEBIT",
                "transactionType", "EXPENSE", "externalTransactionId", "REF-A", "transactionAt", AT));
        String second = api.createTransaction(alice, json("accountId", bank, "amount", "2", "direction", "DEBIT",
                "transactionType", "EXPENSE", "externalTransactionId", "REF-B", "transactionAt", AT));

        api.patch(alice, "/api/v1/transactions/" + second, json("externalTransactionId", "REF-A"))
                .andExpect(status().isConflict());
    }

    @Test
    void categoriseAndRememberForMerchant() throws Exception {
        String food = api.categoryId(alice, "FOOD");
        String first = api.createTransaction(alice, expense("80", "Chai Point Koramangala"));
        api.get(alice, "/api/v1/transactions/" + first).andExpect(jsonPath("$.category").value(nullValue()));

        api.post(alice, "/api/v1/transactions/" + first + "/categorize",
                        json("categoryId", food, "rememberForMerchant", true))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.category.name").value("Food & Dining"))
                .andExpect(jsonPath("$.merchantId").isNotEmpty());

        api.post(alice, "/api/v1/transactions", expense("90", "CHAI-POINT koramangala"))
                .andExpect(jsonPath("$.category.name").value("Food & Dining"));

        api.post(alice, "/api/v1/transactions/" + first + "/categorize", json("categoryId", null))
                .andExpect(jsonPath("$.category").value(nullValue()));
        api.post(alice, "/api/v1/transactions/" + first + "/categorize",
                        json("categoryId", api.categoryId(alice, "SALARY")))
                .andExpect(status().isBadRequest());
    }

    @Test
    void rememberingOverridesBuiltInRuleForThatMerchant() throws Exception {
        String groceries = api.categoryId(alice, "GROCERIES");
        String instamart = api.createTransaction(alice, expense("600", "SWIGGY ORDER 77"));

        api.post(alice, "/api/v1/transactions/" + instamart + "/categorize",
                json("categoryId", groceries, "rememberForMerchant", true)).andExpect(status().isOk());

        api.post(alice, "/api/v1/transactions", expense("200", "Swiggy order 9"))
                .andExpect(jsonPath("$.category.name").value("Groceries"));
        api.post(bob, "/api/v1/transactions", json("accountId", api.createAccount(bob, "Cash", "CASH", null),
                        "amount", "200", "direction", "DEBIT", "transactionType", "EXPENSE",
                        "merchantName", "Swiggy order 9", "transactionAt", AT))
                .andExpect(jsonPath("$.category.name").value("Food & Dining"));
    }

    @Test
    void excludeToggles() throws Exception {
        String id = api.createTransaction(alice, expense("10", "X"));
        api.post(alice, "/api/v1/transactions/" + id + "/exclude", json("excluded", true))
                .andExpect(jsonPath("$.isExcluded").value(true));
        api.post(alice, "/api/v1/transactions/" + id + "/exclude", json("excluded", false))
                .andExpect(jsonPath("$.isExcluded").value(false));
        api.post(alice, "/api/v1/transactions/" + id + "/exclude", "{}").andExpect(status().isBadRequest());
    }
}
