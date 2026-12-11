package com.hisab.transaction;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.read;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class DuplicateResolutionTest extends IntegrationTest {

    private Api api;
    private String alice;
    private String bank;

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
        bank = api.createAccount(alice, "Axis", "BANK_ACCOUNT", "1234");
    }

    private String tx(String merchant, String reference, String at) throws Exception {
        return api.createTransaction(alice, json("accountId", bank, "amount", "450", "direction", "DEBIT",
                "transactionType", "EXPENSE", "merchantName", merchant, "externalTransactionId", reference,
                "transactionAt", at));
    }

    @Test
    void flagsOnlyGenuinelySimilarTransactions() throws Exception {
        String original = tx("Swiggy", null, "2026-11-08T12:00:00+05:30");
        String similar = tx("SWIGGY ORDER", null, "2026-11-08T20:00:00+05:30");
        String otherMerchant = tx("Zomato", null, "2026-11-08T12:00:00+05:30");
        String farApart = tx("Swiggy", null, "2026-11-01T12:00:00+05:30");
        String refA = tx("Amazon", "A", "2026-11-05T12:00:00+05:30");
        String refB = tx("Amazon", "B", "2026-11-05T12:00:00+05:30");

        api.get(alice, "/api/v1/transactions/" + original).andExpect(jsonPath("$.possibleDuplicateOf").value(nullValue()));
        api.get(alice, "/api/v1/transactions/" + similar).andExpect(jsonPath("$.possibleDuplicateOf").value(original));
        for (String id : new String[] {otherMerchant, farApart, refA, refB}) {
            api.get(alice, "/api/v1/transactions/" + id).andExpect(jsonPath("$.possibleDuplicateOf").value(nullValue()));
        }
    }

    @Test
    void resolveKeepsBothOrDeletesOne() throws Exception {
        String a = tx("Swiggy", null, "2026-11-08T12:00:00+05:30");
        String b = tx("Swiggy", null, "2026-11-08T12:05:00+05:30");
        api.post(alice, "/api/v1/transactions/" + a + "/resolve-duplicate", json("keep", "BOTH"))
                .andExpect(status().isConflict());

        api.post(alice, "/api/v1/transactions/" + b + "/resolve-duplicate", json("keep", "BOTH"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.possibleDuplicateOf").value(nullValue()));

        String c = tx("Swiggy", null, "2026-11-08T12:10:00+05:30");
        String flaggedAgainst = read(api.get(alice, "/api/v1/transactions/" + c), "$.possibleDuplicateOf");
        api.post(alice, "/api/v1/transactions/" + c + "/resolve-duplicate", json("keep", "THIS"))
                .andExpect(status().isOk());
        api.get(alice, "/api/v1/transactions/" + flaggedAgainst).andExpect(status().isNotFound());

        String d = tx("Swiggy", null, "2026-11-08T12:15:00+05:30");
        api.post(alice, "/api/v1/transactions/" + d + "/resolve-duplicate", json("keep", "OTHER"))
                .andExpect(status().isNoContent());
        api.get(alice, "/api/v1/transactions/" + d).andExpect(status().isNotFound());
    }
}
