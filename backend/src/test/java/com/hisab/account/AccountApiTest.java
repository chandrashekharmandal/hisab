package com.hisab.account;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.read;
import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.nullValue;
import static org.hamcrest.Matchers.startsWith;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import com.hisab.support.TestJwts;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class AccountApiTest extends IntegrationTest {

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
    void createsAndReadsBankAccount() throws Exception {
        String id = read(api.post(alice, "/api/v1/accounts", json(
                        "accountName", " Axis Savings ", "institution", "Axis Bank", "accountType", "BANK_ACCOUNT",
                        "lastFour", "1234", "openingBalance", "25000.5", "openingBalanceDate", "2026-11-01"))
                .andExpect(status().isCreated())
                .andExpect(header().string("Location", startsWith("/api/v1/accounts/")))
                .andExpect(jsonPath("$.accountName").value("Axis Savings"))
                .andExpect(jsonPath("$.currency").value("INR"))
                .andExpect(jsonPath("$.openingBalance").value("25000.50"))
                .andExpect(jsonPath("$.openingBalanceDate").value("2026-11-01"))
                .andExpect(jsonPath("$.isActive").value(true))
                .andExpect(jsonPath("$.creditCard").value(nullValue())), "$.id");

        api.get(alice, "/api/v1/accounts/" + id)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.lastFour").value("1234"))
                .andExpect(jsonPath("$.institution").value("Axis Bank"));
    }

    @Test
    void rejectsInvalidAccounts() throws Exception {
        api.post(alice, "/api/v1/accounts", json("accountName", "X", "accountType", "BANK_ACCOUNT", "lastFour", "12345"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors[0].field").value("lastFour"));
        api.post(alice, "/api/v1/accounts", json("accountName", "X", "accountType", "BANK_ACCOUNT", "lastFour", "12a4"))
                .andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/accounts", json("accountName", "  ", "accountType", "BANK_ACCOUNT"))
                .andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/accounts", json("accountName", "X", "accountType", "LOAN"))
                .andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/accounts", json("accountName", "X"))
                .andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/accounts", json("accountName", "X", "accountType", "CASH", "openingBalance", "1.234"))
                .andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/accounts", json("accountName", "X", "accountType", "CASH", "currency", "inr"))
                .andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/accounts", json("accountName", "X", "accountType", "CASH", "userId", "bob"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void archivingHidesAccountFromDefaultList() throws Exception {
        String keep = api.createAccount(alice, "Axis Savings", "BANK_ACCOUNT", "1234");
        String old = api.createAccount(alice, "Old Wallet", "WALLET", null);

        api.delete(alice, "/api/v1/accounts/" + old).andExpect(status().isNoContent());

        api.get(alice, "/api/v1/accounts").andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].id").value(keep));
        api.get(alice, "/api/v1/accounts?includeArchived=true").andExpect(jsonPath("$", hasSize(2)));
        api.get(alice, "/api/v1/accounts/" + old).andExpect(jsonPath("$.isActive").value(false));

        api.patch(alice, "/api/v1/accounts/" + old, json("isActive", true))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.isActive").value(true));
    }

    @Test
    void patchUpdatesOnlyGivenFields() throws Exception {
        String id = api.createAccount(alice, "Axis Savings", "BANK_ACCOUNT", "1234");

        api.patch(alice, "/api/v1/accounts/" + id, json("accountName", "Axis Salary", "lastFour", ""))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accountName").value("Axis Salary"))
                .andExpect(jsonPath("$.lastFour").value(nullValue()))
                .andExpect(jsonPath("$.accountType").value("BANK_ACCOUNT"));
        api.patch(alice, "/api/v1/accounts/" + id, json("accountType", "CREDIT_CARD"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void creditCardDetailsOnlyOnCards() throws Exception {
        String card = api.createAccount(alice, "Axis Neo", "CREDIT_CARD", "9876");
        String bank = api.createAccount(alice, "Axis Savings", "BANK_ACCOUNT", "1234");
        String details = json("cardNetwork", "VISA", "creditLimit", "150000", "statementDay", 18,
                "paymentDueDay", 7, "annualFee", "500");

        api.put(alice, "/api/v1/accounts/" + card + "/credit-card-details", details)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.creditLimit").value("150000.00"))
                .andExpect(jsonPath("$.statementDay").value(18));
        api.get(alice, "/api/v1/accounts/" + card)
                .andExpect(jsonPath("$.creditCard.cardNetwork").value("VISA"))
                .andExpect(jsonPath("$.creditCard.annualFee").value("500.00"));

        api.post(alice, "/api/v1/accounts/" + card + "/credit-card-details", json("statementDay", 31))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.statementDay").value(31))
                .andExpect(jsonPath("$.creditLimit").value(nullValue()))
                .andExpect(jsonPath("$.annualFee").value("0.00"));

        api.put(alice, "/api/v1/accounts/" + bank + "/credit-card-details", details)
                .andExpect(status().isBadRequest());
        api.put(alice, "/api/v1/accounts/" + card + "/credit-card-details", json("statementDay", 32))
                .andExpect(status().isBadRequest());
        api.put(alice, "/api/v1/accounts/" + card + "/credit-card-details", json("creditLimit", "-1"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void otherUsersAccountsAreInvisible() throws Exception {
        String id = api.createAccount(alice, "Axis Savings", "CREDIT_CARD", "1234");
        String path = "/api/v1/accounts/" + id;

        api.get(bob, path).andExpect(status().isNotFound());
        api.patch(bob, path, json("accountName", "Mine now")).andExpect(status().isNotFound());
        api.delete(bob, path).andExpect(status().isNotFound());
        api.put(bob, path + "/credit-card-details", json("statementDay", 1)).andExpect(status().isNotFound());
        api.get(bob, "/api/v1/accounts").andExpect(jsonPath("$", hasSize(0)));

        api.get(alice, path).andExpect(jsonPath("$.accountName").value("Axis Savings"))
                .andExpect(jsonPath("$.isActive").value(true));
    }

    @Test
    void clientIdMakesCreateIdempotent() throws Exception {
        String id = UUID.randomUUID().toString();
        String body = json("id", id, "accountName", "Cash", "accountType", "CASH");

        api.post(alice, "/api/v1/accounts", body).andExpect(status().isCreated()).andExpect(jsonPath("$.id").value(id));
        api.post(alice, "/api/v1/accounts", body).andExpect(status().isOk()).andExpect(jsonPath("$.id").value(id));
        api.post(bob, "/api/v1/accounts", body).andExpect(status().isConflict());

        Integer count = jdbc.queryForObject("SELECT count(*) FROM financial_accounts", Integer.class);
        assertThat(count).isEqualTo(1);
    }

    @Test
    void unregisteredUserCannotUseAccounts() throws Exception {
        api.get(TestJwts.valid("never-synced"), "/api/v1/accounts").andExpect(status().isNotFound());
    }
}
