package com.hisab.category;

import static com.hisab.support.Api.json;
import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class CategoryApiTest extends IntegrationTest {

    private Api api;
    private String alice;
    private String bob;

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
        bob = api.register("bob");
    }

    @Test
    void defaultsAreSeededOnRegistration() throws Exception {
        api.get(alice, "/api/v1/categories")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(21)))
                .andExpect(jsonPath("$[?(@.systemKey == 'FOOD')].name").value(hasItem("Food & Dining")))
                .andExpect(jsonPath("$[?(@.systemKey == 'FOOD')].isSystem").value(hasItem(true)))
                .andExpect(jsonPath("$[?(@.systemKey == 'SALARY')].categoryType").value(hasItem("INCOME")))
                .andExpect(jsonPath("$[?(@.systemKey == 'TRANSFERS')].categoryType").value(hasItem("TRANSFER")));
    }

    @Test
    void repeatedSyncDoesNotReseed() throws Exception {
        long rulesBefore = countFor("merchant_rules", "alice");
        api.register("alice");
        assertThat(countFor("categories", "alice")).isEqualTo(21);
        assertThat(countFor("merchant_rules", "alice")).isEqualTo(rulesBefore).isGreaterThan(20);
    }

    @Test
    void createsCustomCategory() throws Exception {
        api.post(alice, "/api/v1/categories", json("name", "Pets", "categoryType", "EXPENSE", "color", "#AA00FF"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.isSystem").value(false))
                .andExpect(jsonPath("$.systemKey").value(nullValue()));

        api.post(alice, "/api/v1/categories", json("name", "food & DINING", "categoryType", "EXPENSE"))
                .andExpect(status().isConflict());
        api.post(alice, "/api/v1/categories", json("name", "X", "categoryType", "EXPENSE", "color", "purple"))
                .andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/categories", json("name", "X"))
                .andExpect(status().isBadRequest());
        api.post(bob, "/api/v1/categories", json("name", "Pets", "categoryType", "EXPENSE"))
                .andExpect(status().isCreated());
    }

    @Test
    void renamesKeepingSystemKey() throws Exception {
        String food = api.categoryId(alice, "FOOD");

        api.patch(alice, "/api/v1/categories/" + food, json("name", "Groceries"))
                .andExpect(status().isConflict());
        api.patch(alice, "/api/v1/categories/" + food, json("name", "Eating out", "icon", "lunch_dining"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.name").value("Eating out"))
                .andExpect(jsonPath("$.systemKey").value("FOOD"))
                .andExpect(jsonPath("$.categoryType").value("EXPENSE"));
    }

    @Test
    void deletingCategoryUncategorisesItsTransactions() throws Exception {
        String account = api.createAccount(alice, "Cash", "CASH", null);
        String food = api.categoryId(alice, "FOOD");
        String tx = api.createTransaction(alice, json("accountId", account, "amount", "120", "direction", "DEBIT",
                "transactionType", "EXPENSE", "categoryId", food, "transactionAt", "2026-11-08T10:00:00+05:30"));

        api.delete(alice, "/api/v1/categories/" + food).andExpect(status().isNoContent());

        api.get(alice, "/api/v1/transactions/" + tx)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.category").value(nullValue()));
        api.get(alice, "/api/v1/categories").andExpect(jsonPath("$", hasSize(20)));
    }

    @Test
    void otherUsersCategoriesAreInvisible() throws Exception {
        String food = api.categoryId(alice, "FOOD");
        api.patch(bob, "/api/v1/categories/" + food, json("name", "Hijacked")).andExpect(status().isNotFound());
        api.delete(bob, "/api/v1/categories/" + food).andExpect(status().isNotFound());

        String bobCash = api.createAccount(bob, "Cash", "CASH", null);
        api.post(bob, "/api/v1/transactions", json("accountId", bobCash, "amount", "10", "direction", "DEBIT",
                        "transactionType", "EXPENSE", "categoryId", food, "transactionAt", "2026-11-08T10:00:00+05:30"))
                .andExpect(status().isNotFound());
    }

    private long countFor(String table, String subject) {
        Long count = jdbc.queryForObject("SELECT count(*) FROM " + table
                + " t JOIN users u ON u.id = t.user_id WHERE u.auth_subject = ?", Long.class, subject);
        return count == null ? 0 : count;
    }
}
