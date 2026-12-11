package com.hisab.user;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.IntegrationTest;
import com.hisab.support.TestJwts;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.ResultActions;

class UserApiTest extends IntegrationTest {

    @Autowired
    UserService userService;

    private final String alice = TestJwts.forSubject("alice-uid").email("alice@example.com").name("Alice").sign();
    private final String bob = TestJwts.forSubject("bob-uid").email("bob@example.com").sign();

    @Test
    void firstSyncCreatesUserFromTokenClaims() throws Exception {
        sync(alice)
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNotEmpty())
                .andExpect(jsonPath("$.email").value("alice@example.com"))
                .andExpect(jsonPath("$.displayName").value("Alice"))
                .andExpect(jsonPath("$.timezone").value("Asia/Kolkata"))
                .andExpect(jsonPath("$.defaultCurrency").value("INR"))
                .andExpect(jsonPath("$.createdAt").isNotEmpty());
    }

    @Test
    void syncIsIdempotent() throws Exception {
        String firstId = idOf(sync(alice).andExpect(status().isCreated()));
        String secondId = idOf(sync(alice).andExpect(status().isOk()));

        assertThat(secondId).isEqualTo(firstId);
        assertThat(countUsers()).isEqualTo(1);
    }

    @Test
    void syncRefreshesEmailButKeepsCustomDisplayName() throws Exception {
        sync(alice);
        patchMe(alice, "{\"displayName\":\"Al\"}").andExpect(status().isOk());

        String renamedToken = TestJwts.forSubject("alice-uid").email("alice@new.example").name("Alice Again").sign();
        sync(renamedToken)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value("alice@new.example"))
                .andExpect(jsonPath("$.displayName").value("Al"));
    }

    @Test
    void concurrentFirstSyncsCreateOneUser() throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(8);
        try {
            List<Callable<UserService.SyncResult>> calls = new ArrayList<>();
            for (int i = 0; i < 8; i++) {
                calls.add(() -> userService.sync(new UserService.Identity("racer", "r@example.com", null)));
            }
            List<UserService.SyncResult> results = new ArrayList<>();
            for (Future<UserService.SyncResult> future : pool.invokeAll(calls)) {
                results.add(future.get());
            }
            assertThat(results).filteredOn(UserService.SyncResult::created).hasSize(1);
            assertThat(results).extracting(r -> r.user().getId()).containsOnly(results.getFirst().user().getId());
        } finally {
            pool.shutdownNow();
        }
        assertThat(countUsers()).isEqualTo(1);
    }

    @Test
    void profileRequiresSync() throws Exception {
        mvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(alice)))
                .andExpect(status().isNotFound())
                .andExpect(content().contentType(MediaType.APPLICATION_PROBLEM_JSON))
                .andExpect(jsonPath("$.detail").value("User is not registered. Call POST /api/v1/auth/sync first."));
    }

    @Test
    void getMeReturnsOwnProfileOnly() throws Exception {
        sync(alice);
        sync(bob);
        mvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(bob)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value("bob@example.com"));
    }

    @Test
    void patchUpdatesNameAndTimezone() throws Exception {
        sync(alice);
        java.sql.Timestamp before = jdbc.queryForObject("SELECT updated_at FROM users", java.sql.Timestamp.class);

        patchMe(alice, "{\"displayName\":\"  Alice M  \",\"timezone\":\"Europe/London\"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Alice M"))
                .andExpect(jsonPath("$.timezone").value("Europe/London"));

        var row = jdbc.queryForMap("SELECT timezone, updated_at FROM users");
        assertThat(row).containsEntry("timezone", "Europe/London");
        assertThat(row.get("updated_at")).isNotEqualTo(before);
    }

    @Test
    void patchWithEmptyBodyChangesNothing() throws Exception {
        sync(alice);
        patchMe(alice, "{}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Alice"))
                .andExpect(jsonPath("$.timezone").value("Asia/Kolkata"));
    }

    @Test
    void patchRejectsInvalidInput() throws Exception {
        sync(alice);
        patchMe(alice, "{\"timezone\":\"Mars/Olympus\"}")
                .andExpect(status().isBadRequest())
                .andExpect(content().contentType(MediaType.APPLICATION_PROBLEM_JSON))
                .andExpect(jsonPath("$.errors[0].field").value("timezone"));
        patchMe(alice, "{\"timezone\":\"+05:30\"}").andExpect(status().isBadRequest());
        patchMe(alice, "{\"displayName\":\"   \"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors[0].field").value("displayName"));
        patchMe(alice, "{\"displayName\":\"" + "x".repeat(101) + "\"}").andExpect(status().isBadRequest());
        patchMe(alice, "{\"userId\":\"someone-else\"}").andExpect(status().isBadRequest());
        patchMe(alice, "{not json").andExpect(status().isBadRequest());

        mvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(alice)))
                .andExpect(jsonPath("$.displayName").value("Alice"))
                .andExpect(jsonPath("$.timezone").value("Asia/Kolkata"));
    }

    @Test
    void patchOnlyAffectsCaller() throws Exception {
        sync(alice);
        sync(bob);
        patchMe(alice, "{\"displayName\":\"Changed\"}").andExpect(status().isOk());

        String bobName = jdbc.queryForObject(
                "SELECT display_name FROM users WHERE auth_subject = 'bob-uid'", String.class);
        assertThat(bobName).isNull();
    }

    @Test
    void deleteRemovesOnlyCaller() throws Exception {
        sync(alice);
        sync(bob);

        mvc.perform(delete("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(alice)))
                .andExpect(status().isNoContent());

        mvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(alice)))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(bob)))
                .andExpect(status().isOk());
        mvc.perform(delete("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(alice)))
                .andExpect(status().isNotFound());
    }

    @Test
    void deleteCascadesToAllFinancialData() throws Exception {
        var api = new com.hisab.support.Api(mvc);
        String carol = api.register("carol");
        String dave = api.register("dave");
        for (String token : new String[] {carol, dave}) {
            String bank = api.createAccount(token, "Bank", "BANK_ACCOUNT", "1111");
            String other = api.createAccount(token, "Other", "BANK_ACCOUNT", "2222");
            String debit = api.createTransaction(token, com.hisab.support.Api.json("accountId", bank, "amount", "5",
                    "direction", "DEBIT", "transactionType", "EXPENSE", "merchantName", "Swiggy",
                    "transactionAt", "2026-11-08T10:00:00+05:30"));
            String credit = api.createTransaction(token, com.hisab.support.Api.json("accountId", other,
                    "amount", "5", "direction", "CREDIT", "transactionType", "INCOME",
                    "transactionAt", "2026-11-08T10:00:00+05:30"));
            api.post(token, "/api/v1/transactions/" + debit + "/link",
                    com.hisab.support.Api.json("otherTransactionId", credit, "linkType", "TRANSFER"))
                    .andExpect(status().isCreated());
        }

        mvc.perform(delete("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(carol)))
                .andExpect(status().isNoContent());

        for (String table : new String[] {"financial_accounts", "transactions", "transaction_links", "categories",
                "merchants", "merchant_rules"}) {
            Integer remaining = jdbc.queryForObject("SELECT count(DISTINCT user_id) FROM " + table, Integer.class);
            assertThat(remaining).as(table).isEqualTo(1);
        }
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions", Integer.class)).isEqualTo(2);
    }

    private ResultActions sync(String token) throws Exception {
        return mvc.perform(post("/api/v1/auth/sync").header(HttpHeaders.AUTHORIZATION, bearer(token)));
    }

    private ResultActions patchMe(String token, String json) throws Exception {
        return mvc.perform(patch("/api/v1/users/me")
                .header(HttpHeaders.AUTHORIZATION, bearer(token))
                .contentType(MediaType.APPLICATION_JSON)
                .content(json));
    }

    private static String idOf(ResultActions result) throws Exception {
        String body = result.andReturn().getResponse().getContentAsString();
        return com.jayway.jsonpath.JsonPath.read(body, "$.id");
    }

    private int countUsers() {
        Integer count = jdbc.queryForObject("SELECT count(*) FROM users", Integer.class);
        return count == null ? 0 : count;
    }
}
