package com.hisab.upi;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.read;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class UpiAppApiTest extends IntegrationTest {

    private Api api;
    private String alice;
    private String bob;
    private String hdfc;

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
        bob = api.register("bob");
        hdfc = api.createAccount(alice, "HDFC Savings", "BANK_ACCOUNT", "1234");
    }

    private String createGpay() throws Exception {
        return read(api.post(alice, "/api/v1/upi-apps", json(
                        "provider", "GOOGLE_PAY", "upiId", "Alice@OKHDFCBank", "linkedAccountId", hdfc))
                .andExpect(status().isCreated()), "$.id");
    }

    private String spend(String amount, String upiAppId) throws Exception {
        return api.createTransaction(alice, json("accountId", hdfc, "amount", amount, "direction", "DEBIT",
                "transactionType", "EXPENSE", "merchantName", "Swiggy", "upiAppId", upiAppId,
                "transactionAt", OffsetDateTime.now(ZoneOffset.UTC).minusMinutes(5).toString()));
    }

    @Test
    void createsListsUpdatesAndDeletesUpiApps() throws Exception {
        String gpay = createGpay();
        api.get(alice, "/api/v1/upi-apps/" + gpay)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Google Pay"))
                .andExpect(jsonPath("$.upiId").value("alice@okhdfcbank"))
                .andExpect(jsonPath("$.linkedAccount.name").value("HDFC Savings"))
                .andExpect(jsonPath("$.linkedAccount.lastFour").value("1234"))
                .andExpect(jsonPath("$.spentThisMonth").value("0.00"));

        api.post(alice, "/api/v1/upi-apps", json("provider", "PHONEPE", "displayName", "PhonePe (work)"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.upiId").value(nullValue()))
                .andExpect(jsonPath("$.linkedAccount").value(nullValue()));
        api.get(alice, "/api/v1/upi-apps").andExpect(jsonPath("$", hasSize(2)));
        api.get(bob, "/api/v1/upi-apps").andExpect(jsonPath("$", hasSize(0)));

        api.patch(alice, "/api/v1/upi-apps/" + gpay, json("upiId", "", "linkedAccountId", ""))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.upiId").value(nullValue()))
                .andExpect(jsonPath("$.linkedAccount").value(nullValue()));
        api.patch(alice, "/api/v1/upi-apps/" + gpay, json("provider", "PAYTM"))
                .andExpect(jsonPath("$.displayName").value("Paytm"));

        api.delete(alice, "/api/v1/upi-apps/" + gpay).andExpect(status().isNoContent());
        api.get(alice, "/api/v1/upi-apps/" + gpay).andExpect(status().isNotFound());
    }

    @Test
    void rejectsInvalidUpiApps() throws Exception {
        api.post(alice, "/api/v1/upi-apps", json("provider", "GOOGLE_PAY", "upiId", "no-at-sign"))
                .andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/upi-apps", json("provider", "FAKEPAY")).andExpect(status().isBadRequest());
        String cash = api.createAccount(alice, "Cash", "CASH", null);
        api.post(alice, "/api/v1/upi-apps", json("provider", "BHIM", "linkedAccountId", cash))
                .andExpect(status().isBadRequest());
        createGpay();
        api.post(alice, "/api/v1/upi-apps", json("provider", "PHONEPE", "upiId", "alice@okhdfcbank"))
                .andExpect(status().isConflict());
    }

    @Test
    void otherUsersCannotSeeOrUseUpiApps() throws Exception {
        String gpay = createGpay();
        api.get(bob, "/api/v1/upi-apps/" + gpay).andExpect(status().isNotFound());
        api.patch(bob, "/api/v1/upi-apps/" + gpay, json("displayName", "Mine")).andExpect(status().isNotFound());
        api.delete(bob, "/api/v1/upi-apps/" + gpay).andExpect(status().isNotFound());
        api.post(bob, "/api/v1/upi-apps", json("provider", "PAYTM", "linkedAccountId", hdfc))
                .andExpect(status().isNotFound());

        String bobAccount = api.createAccount(bob, "SBI", "BANK_ACCOUNT", null);
        api.post(bob, "/api/v1/transactions", json("accountId", bobAccount, "amount", "10", "direction", "DEBIT",
                        "transactionType", "EXPENSE", "upiAppId", gpay,
                        "transactionAt", OffsetDateTime.now(ZoneOffset.UTC).minusMinutes(5).toString()))
                .andExpect(status().isNotFound());
    }

    @Test
    void transactionsTaggedWithUpiAppCountTowardItsMonthlySpend() throws Exception {
        String gpay = createGpay();
        String tx = spend("250.50", gpay);
        spend("100", gpay);

        api.get(alice, "/api/v1/transactions/" + tx)
                .andExpect(jsonPath("$.paymentMethod").value("UPI"))
                .andExpect(jsonPath("$.upiAppId").value(gpay))
                .andExpect(jsonPath("$.upiAppName").value("Google Pay"));
        api.get(alice, "/api/v1/upi-apps/" + gpay)
                .andExpect(jsonPath("$.spentThisMonth").value("350.50"))
                .andExpect(jsonPath("$.transactionsThisMonth").value(2));
        api.get(alice, "/api/v1/transactions?upiAppId=" + gpay).andExpect(jsonPath("$.content", hasSize(2)));
        spend("999", null);
        api.get(alice, "/api/v1/analytics/merchant-breakdown?upiAppId=" + gpay)
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].name").value("Swiggy"))
                .andExpect(jsonPath("$[0].amount").value("350.50"));
        api.get(bob, "/api/v1/analytics/merchant-breakdown?upiAppId=" + gpay).andExpect(status().isNotFound());

        // A non-UPI payment method can't carry a UPI app; switching away from UPI drops the tag.
        api.patch(alice, "/api/v1/transactions/" + tx, json("paymentMethod", "CARD", "upiAppId", gpay))
                .andExpect(status().isBadRequest());
        api.patch(alice, "/api/v1/transactions/" + tx, json("paymentMethod", "CARD"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.upiAppId").value(nullValue()));
        api.patch(alice, "/api/v1/transactions/" + tx, json("upiAppId", gpay))
                .andExpect(jsonPath("$.paymentMethod").value("UPI"))
                .andExpect(jsonPath("$.upiAppId").value(gpay));
        api.patch(alice, "/api/v1/transactions/" + tx, json("upiAppId", ""))
                .andExpect(jsonPath("$.paymentMethod").value("UPI"))
                .andExpect(jsonPath("$.upiAppId").value(nullValue()));

        // Deleting the app keeps the transactions, untagged.
        api.delete(alice, "/api/v1/upi-apps/" + gpay).andExpect(status().isNoContent());
        api.get(alice, "/api/v1/transactions").andExpect(jsonPath("$.content", hasSize(3)));
    }
}
