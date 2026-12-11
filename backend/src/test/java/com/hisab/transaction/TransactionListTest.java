package com.hisab.transaction;

import static com.hisab.support.Api.json;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import java.time.OffsetDateTime;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class TransactionListTest extends IntegrationTest {

    private Api api;
    private String alice;
    private String bank;
    private String card;

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
        bank = api.createAccount(alice, "Axis Savings", "BANK_ACCOUNT", "1234");
        card = api.createAccount(alice, "Axis Neo", "CREDIT_CARD", "9876");
    }

    private String add(String account, String amount, String direction, String type, String merchant,
                       String description, String at) throws Exception {
        return api.createTransaction(alice, json("accountId", account, "amount", amount, "direction", direction,
                "transactionType", type, "merchantName", merchant, "description", description, "transactionAt", at));
    }

    @Test
    void paginatesNewestFirst() throws Exception {
        OffsetDateTime start = OffsetDateTime.parse("2026-11-01T10:00:00+05:30");
        for (int i = 0; i < 25; i++) {
            add(bank, String.valueOf(100 + i), "DEBIT", "EXPENSE", "M" + i, null, start.plusHours(i).toString());
        }

        api.get(alice, "/api/v1/transactions?size=10")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content", hasSize(10)))
                .andExpect(jsonPath("$.page").value(0))
                .andExpect(jsonPath("$.size").value(10))
                .andExpect(jsonPath("$.totalElements").value(25))
                .andExpect(jsonPath("$.totalPages").value(3))
                .andExpect(jsonPath("$.content[0].merchantName").value("M24"));
        api.get(alice, "/api/v1/transactions?size=10&page=2")
                .andExpect(jsonPath("$.content", hasSize(5)))
                .andExpect(jsonPath("$.content[4].merchantName").value("M0"));
        api.get(alice, "/api/v1/transactions?sort=amount,asc&size=2")
                .andExpect(jsonPath("$.content[*].amount", contains("100.00", "101.00")));
        api.get(alice, "/api/v1/transactions?size=500").andExpect(jsonPath("$.size").value(100));
    }

    @Test
    void rejectsInvalidParameters() throws Exception {
        for (String query : new String[] {"page=-1", "size=0", "sort=merchantName", "sort=amount,sideways",
                "from=2026-11-30&to=2026-11-01", "type=FOO", "from=08-11-2026", "accountId=not-a-uuid"}) {
            api.get(alice, "/api/v1/transactions?" + query).andExpect(status().isBadRequest());
        }
    }

    @Test
    void dateFilterUsesUserTimezone() throws Exception {
        add(bank, "1", "DEBIT", "EXPENSE", "Late Oct 31", null, "2026-10-31T23:30:00+05:30");
        add(bank, "2", "DEBIT", "EXPENSE", "Early Nov 1", null, "2026-11-01T00:30:00+05:30");

        api.get(alice, "/api/v1/transactions?from=2026-11-01&to=2026-11-30")
                .andExpect(jsonPath("$.content[*].merchantName", contains("Early Nov 1")));
        api.get(alice, "/api/v1/transactions?from=2026-10-31&to=2026-10-31")
                .andExpect(jsonPath("$.content[*].merchantName", contains("Late Oct 31")));
    }

    @Test
    void filtersCombine() throws Exception {
        String at = "2026-11-05T12:00:00+05:30";
        add(bank, "450", "DEBIT", "EXPENSE", "Swiggy", "Lunch", at);
        add(card, "2499", "DEBIT", "EXPENSE", "Amazon", "100% cashback offer", at);
        String salary = add(bank, "85000", "CREDIT", "INCOME", "ACME Corp", "Salary Nov", at);
        String pending = api.createTransaction(alice, json("accountId", card, "amount", "99", "direction", "DEBIT",
                "transactionType", "EXPENSE", "merchantName", "Zomato", "isPending", true, "transactionAt", at));
        api.post(alice, "/api/v1/transactions/" + salary + "/exclude", json("excluded", true));

        api.get(alice, "/api/v1/transactions?accountId=" + card)
                .andExpect(jsonPath("$.content[*].merchantName", containsInAnyOrder("Amazon", "Zomato")));
        api.get(alice, "/api/v1/transactions?categoryId=" + api.categoryId(alice, "FOOD"))
                .andExpect(jsonPath("$.content[*].merchantName", containsInAnyOrder("Swiggy", "Zomato")));
        api.get(alice, "/api/v1/transactions?type=INCOME")
                .andExpect(jsonPath("$.content[*].merchantName", contains("ACME Corp")));
        api.get(alice, "/api/v1/transactions?direction=CREDIT&excluded=true")
                .andExpect(jsonPath("$.content[*].id", contains(salary)));
        api.get(alice, "/api/v1/transactions?excluded=false").andExpect(jsonPath("$.totalElements").value(3));
        api.get(alice, "/api/v1/transactions?pending=true").andExpect(jsonPath("$.content[*].id", contains(pending)));
        api.get(alice, "/api/v1/transactions?merchant=SWIG")
                .andExpect(jsonPath("$.content[*].merchantName", contains("Swiggy")));
        api.get(alice, "/api/v1/transactions?q=salary")
                .andExpect(jsonPath("$.content[*].merchantName", contains("ACME Corp")));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get("/api/v1/transactions")
                        .param("q", "100%")
                        .header("Authorization", "Bearer " + alice))
                .andExpect(jsonPath("$.content[*].merchantName", contains("Amazon")));
        api.get(alice, "/api/v1/transactions?q=_")
                .andExpect(jsonPath("$.totalElements").value(0));
        api.get(alice, "/api/v1/transactions?accountId=" + card + "&categoryId=" + api.categoryId(alice, "FOOD"))
                .andExpect(jsonPath("$.content[*].merchantName", contains("Zomato")));
    }

    @Test
    void listsOnlyOwnTransactions() throws Exception {
        add(bank, "450", "DEBIT", "EXPENSE", "Swiggy", null, "2026-11-05T12:00:00+05:30");
        String bob = api.register("bob");

        api.get(bob, "/api/v1/transactions").andExpect(jsonPath("$.totalElements").value(0));
        api.get(bob, "/api/v1/transactions?accountId=" + bank).andExpect(jsonPath("$.totalElements").value(0));
    }
}
