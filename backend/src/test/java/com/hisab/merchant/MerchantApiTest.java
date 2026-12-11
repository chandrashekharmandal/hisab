package com.hisab.merchant;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.read;
import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasItems;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

class MerchantApiTest extends IntegrationTest {

    @Autowired
    MerchantService merchantService;

    private Api api;
    private String alice;

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
    }

    @Test
    void listsBuiltInOnlineAppsWithTheirCategories() throws Exception {
        api.get(alice, "/api/v1/merchants")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[*].name", hasItems("Amazon", "Flipkart", "Myntra", "Ajio", "Meesho", "Nykaa",
                        "Shopsy", "Snapdeal", "Tata CLiQ", "Croma", "Reliance Digital", "Decathlon", "Swiggy",
                        "Zomato", "Zepto", "Blinkit", "Swiggy Instamart", "Flipkart Minutes", "BigBasket")))
                .andExpect(jsonPath("$[?(@.name == 'Zepto')].categoryName").value("Groceries"))
                .andExpect(jsonPath("$[?(@.name == 'Myntra')].categoryColor").value("#8E44AD"));
    }

    @Test
    void backfillIsIdempotent() throws Exception {
        List<Object> before = read(api.get(alice, "/api/v1/merchants"), "$[*].id");
        String userId = read(api.get(alice, "/api/v1/users/me"), "$.id");
        assertThat(merchantService.ensureDefaults(UUID.fromString(userId))).isZero();
        List<Object> after = read(api.get(alice, "/api/v1/merchants"), "$[*].id");
        assertThat(after).hasSameSizeAs(before);
    }

    @Test
    void userAddedAppIsRecognisedOnNewTransactions() throws Exception {
        String food = api.categoryId(alice, "FOOD");
        String id = read(api.post(alice, "/api/v1/merchants", json("name", "Chai Point", "categoryId", food))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.categoryName").value("Food & Dining")), "$.id");
        api.post(alice, "/api/v1/merchants", json("name", "chai point")).andExpect(status().isConflict());
        api.post(alice, "/api/v1/merchants", json("name", "  ")).andExpect(status().isBadRequest());

        String bank = api.createAccount(alice, "HDFC", "BANK_ACCOUNT", null);
        String tx = api.createTransaction(alice, json("accountId", bank, "amount", "120", "direction", "DEBIT",
                "transactionType", "EXPENSE", "merchantName", "CHAI POINT BLR 0042",
                "transactionAt", "2026-11-08T09:00:00+05:30"));
        api.get(alice, "/api/v1/transactions/" + tx)
                .andExpect(jsonPath("$.merchantId").value(id))
                .andExpect(jsonPath("$.category.name").value("Food & Dining"));

        String bob = api.register("bob");
        api.post(bob, "/api/v1/merchants", json("name", "Xpress Cafe", "categoryId", food)).andExpect(status().isNotFound());
        api.get(bob, "/api/v1/merchants").andExpect(jsonPath("$[?(@.name == 'Chai Point')]").isEmpty());
    }

    @Test
    void subBrandsBeatTheirParentApp() throws Exception {
        String bank = api.createAccount(alice, "HDFC", "BANK_ACCOUNT", null);
        for (String[] c : new String[][] {
                {"UPI-SWIGGY INSTAMART-BLR", "Swiggy Instamart", "Groceries"},
                {"SWIGGY ORDER 991", "Swiggy", "Food & Dining"},
                {"AMAZON FRESH 22", "Amazon Fresh", "Groceries"},
                {"AMAZON PAY INDIA", "Amazon", "Shopping"},
                {"FLIPKART SHOPSY 9", "Shopsy", "Shopping"},
                {"MEESHO.COM", "Meesho", "Shopping"}}) {
            String tx = api.createTransaction(alice, json("accountId", bank, "amount", "10", "direction", "DEBIT",
                    "transactionType", "EXPENSE", "merchantName", c[0], "transactionAt", "2026-11-08T09:00:00+05:30"));
            api.get(alice, "/api/v1/transactions/" + tx)
                    .andExpect(jsonPath("$.category.name").value(c[2]));
            String merchantId = read(api.get(alice, "/api/v1/transactions/" + tx), "$.merchantId");
            api.get(alice, "/api/v1/merchants")
                    .andExpect(jsonPath("$[?(@.id == '" + merchantId + "')].name").value(c[1]));
        }
    }
}
