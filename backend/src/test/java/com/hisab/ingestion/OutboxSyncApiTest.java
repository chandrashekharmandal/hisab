package com.hisab.ingestion;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.map;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class OutboxSyncApiTest extends IntegrationTest {

    @Test
    void replaysOperationsInOrderAndIsolatesFailures() throws Exception {
        Api api = new Api(mvc);
        String alice = api.register("alice");
        String account = api.createAccount(alice, "Cash", "CASH", null);
        String food = api.categoryId(alice, "FOOD");
        String id = UUID.randomUUID().toString();
        String missing = UUID.randomUUID().toString();
        var create = map("accountId", account, "id", id, "amount", "120", "direction", "DEBIT",
                "transactionType", "EXPENSE", "merchantName", "Chai", "transactionAt", "2026-11-08T09:00:00+05:30");

        String body = json("deviceId", "pixel", "operations", List.of(
                map("opId", "1", "type", "CREATE_TRANSACTION", "payload", create),
                map("opId", "2", "type", "CREATE_TRANSACTION", "payload", create),
                map("opId", "3", "type", "UPDATE_TRANSACTION", "transactionId", id, "payload", map("amount", "0")),
                map("opId", "4", "type", "UPDATE_TRANSACTION", "transactionId", id,
                        "payload", map("description", "Morning chai")),
                map("opId", "5", "type", "CATEGORIZE", "transactionId", id, "payload", map("categoryId", food)),
                map("opId", "6", "type", "EXCLUDE", "transactionId", id, "payload", map("excluded", true)),
                map("opId", "7", "type", "EXCLUDE", "transactionId", missing, "payload", map("excluded", true)),
                map("opId", "8", "type", "CATEGORIZE", "transactionId", id, "payload", map("nope", 1)),
                map("opId", "9", "type", "DELETE_TRANSACTION", "transactionId", missing),
                map("opId", "10", "type", "UPDATE_TRANSACTION", "payload", map("amount", "5"))));

        api.post(alice, "/api/v1/ingestion/sync", body)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.results[0].httpStatus").value(201))
                .andExpect(jsonPath("$.results[1].httpStatus").value(200))
                .andExpect(jsonPath("$.results[1].transactionId").value(id))
                .andExpect(jsonPath("$.results[2].status").value("FAILED"))
                .andExpect(jsonPath("$.results[2].httpStatus").value(400))
                .andExpect(jsonPath("$.results[3].status").value("APPLIED"))
                .andExpect(jsonPath("$.results[4].status").value("APPLIED"))
                .andExpect(jsonPath("$.results[5].status").value("APPLIED"))
                .andExpect(jsonPath("$.results[6].httpStatus").value(404))
                .andExpect(jsonPath("$.results[7].httpStatus").value(400))
                .andExpect(jsonPath("$.results[8].status").value("APPLIED"))
                .andExpect(jsonPath("$.results[9].httpStatus").value(400));

        api.get(alice, "/api/v1/transactions/" + id)
                .andExpect(jsonPath("$.amount").value("120.00"))
                .andExpect(jsonPath("$.description").value("Morning chai"))
                .andExpect(jsonPath("$.category.name").value("Food & Dining"))
                .andExpect(jsonPath("$.isExcluded").value(true));
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions", Integer.class)).isEqualTo(1);
    }

    @Test
    void cannotTouchAnotherUsersTransactions() throws Exception {
        Api api = new Api(mvc);
        String alice = api.register("alice");
        String bob = api.register("bob");
        String tx = api.createTransaction(alice, json("accountId", api.createAccount(alice, "Cash", "CASH", null),
                "amount", "10", "direction", "DEBIT", "transactionType", "EXPENSE",
                "transactionAt", "2026-11-08T09:00:00+05:30"));

        api.post(bob, "/api/v1/ingestion/sync", json("deviceId", "x", "operations", List.of(
                        map("opId", "1", "type", "UPDATE_TRANSACTION", "transactionId", tx, "payload", map("amount", "1")),
                        map("opId", "2", "type", "DELETE_TRANSACTION", "transactionId", tx))))
                .andExpect(jsonPath("$.results[0].httpStatus").value(404));
        api.get(alice, "/api/v1/transactions/" + tx).andExpect(jsonPath("$.amount").value("10.00"));
    }
}
