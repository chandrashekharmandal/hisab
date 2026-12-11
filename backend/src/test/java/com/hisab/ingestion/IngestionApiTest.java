package com.hisab.ingestion;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.map;
import static com.hisab.support.Api.read;
import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

class IngestionApiTest extends IntegrationTest {

    private static final String AT = "2026-11-08T14:30:00+05:30";

    private Api api;
    private String alice;
    private String axis;
    private String card;

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
        axis = read(api.post(alice, "/api/v1/accounts", json("accountName", "Axis Savings", "institution", "Axis Bank",
                "accountType", "BANK_ACCOUNT", "lastFour", "1234")), "$.id");
        card = read(api.post(alice, "/api/v1/accounts", json("accountName", "HDFC Regalia", "institution", "HDFC Bank",
                "accountType", "CREDIT_CARD", "lastFour", "9876")), "$.id");
    }

    static String hash(String seed) throws Exception {
        return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                .digest(seed.getBytes(StandardCharsets.UTF_8)));
    }

    static Map<String, Object> event(String id, Map<String, Object> parsed) throws Exception {
        return map("eventId", id, "eventHash", hash(id), "sender", "AX-AXISBK", "receivedAt", AT,
                "parserId", "axis.v1", "parsed", parsed);
    }

    static Map<String, Object> debit(String amount, String lastFour, String merchant, String reference) {
        return map("amount", amount, "direction", "DEBIT", "paymentMethod", "UPI", "lastFour", lastFour,
                "institution", "Axis Bank", "merchant", merchant, "referenceNumber", reference,
                "transactionDate", "2026-11-08");
    }

    private ResultActions send(String token, Map<?, ?>... events) throws Exception {
        return api.post(token, "/api/v1/ingestion/events",
                json("deviceId", "pixel-9", "deviceName", "Pixel 9", "events", List.of(events)));
    }

    @Test
    void createsCategorisedTransactionFromParsedSms() throws Exception {
        String txId = read(send(alice, event("sms_1", debit("450.00", "1234", "SWIGGY", "629812345678")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.results[0].eventId").value("sms_1"))
                .andExpect(jsonPath("$.results[0].status").value("CREATED")), "$.results[0].transactionId");

        api.get(alice, "/api/v1/transactions/" + txId)
                .andExpect(jsonPath("$.source").value("SMS"))
                .andExpect(jsonPath("$.accountId").value(axis))
                .andExpect(jsonPath("$.amount").value("450.00"))
                .andExpect(jsonPath("$.category.name").value("Food & Dining"))
                .andExpect(jsonPath("$.externalTransactionId").value("629812345678"))
                .andExpect(jsonPath("$.transactionAt").value(AT));
        String stored = jdbc.queryForObject("SELECT parsed_payload::text FROM ingestion_events", String.class);
        assertThat(stored).contains("SWIGGY").doesNotContain("body");
    }

    @Test
    void repeatedEventOrReferenceIsADuplicate() throws Exception {
        String first = read(send(alice, event("sms_1", debit("450", "1234", "SWIGGY", "REF1"))),
                "$.results[0].transactionId");

        send(alice, event("sms_1", debit("450", "1234", "SWIGGY", "REF1")))
                .andExpect(jsonPath("$.results[0].status").value("DUPLICATE"))
                .andExpect(jsonPath("$.results[0].transactionId").value(first));
        send(alice, event("sms_1_again_from_other_hash", debit("450", "1234", "SWIGGY", "REF1")))
                .andExpect(jsonPath("$.results[0].status").value("DUPLICATE"))
                .andExpect(jsonPath("$.results[0].transactionId").value(first));
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions", Integer.class)).isEqualTo(1);
    }

    @Test
    void identicalPurchasesWithoutReferenceAreKeptButFlagged() throws Exception {
        String first = read(send(alice, event("a", debit("450", "1234", "SWIGGY", null))),
                "$.results[0].transactionId");
        send(alice, event("b", debit("450", "1234", "SWIGGY ORDER", null)))
                .andExpect(jsonPath("$.results[0].status").value("CREATED"))
                .andExpect(jsonPath("$.results[0].possibleDuplicateOf").value(first));
        api.get(alice, "/api/v1/transactions?possibleDuplicate=true").andExpect(jsonPath("$.totalElements").value(1));
    }

    @Test
    void unknownAccountWaitsForAssignment() throws Exception {
        String bob = api.register("bob");
        send(alice, event("sms_x", debit("99", "5555", "ZOMATO", null)))
                .andExpect(jsonPath("$.results[0].status").value("NEEDS_ACCOUNT"))
                .andExpect(jsonPath("$.results[0].transactionId").value(nullValue()));

        String eventId = read(api.get(alice, "/api/v1/ingestion/status")
                .andExpect(jsonPath("$.sources[0].deviceName").value("Pixel 9"))
                .andExpect(jsonPath("$.sources[0].counts.NEEDS_ACCOUNT").value(1))
                .andExpect(jsonPath("$.attention", hasSize(1)))
                .andExpect(jsonPath("$.attention[0].parsed.merchant").value("ZOMATO")), "$.attention[0].id");

        api.post(bob, "/api/v1/ingestion/events/" + eventId + "/assign", json("accountId", axis))
                .andExpect(status().isNotFound());
        api.post(alice, "/api/v1/ingestion/events/" + eventId + "/assign", json("accountId", axis))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.amount").value("99.00"))
                .andExpect(jsonPath("$.category.name").value("Food & Dining"));
        api.post(alice, "/api/v1/ingestion/events/" + eventId + "/assign", json("accountId", axis))
                .andExpect(status().isConflict());
        api.get(alice, "/api/v1/ingestion/status").andExpect(jsonPath("$.attention", hasSize(0)));
    }

    @Test
    void addingTheMissingAccountPicksUpWaitingSms() throws Exception {
        send(alice, event("w1", debit("250", "8829", "AMAZON", "R1")));
        send(alice, event("w2", debit("120", "8829", "SWIGGY", "R2")));
        send(alice, event("w3", debit("80", "7249", "ZEPTO", "R3")));
        api.get(alice, "/api/v1/ingestion/status").andExpect(jsonPath("$.attention", hasSize(3)));

        String hdfc = api.createAccount(alice, "HDFC Savings", "BANK_ACCOUNT", "8829");
        api.get(alice, "/api/v1/transactions?accountId=" + hdfc)
                .andExpect(jsonPath("$.content", hasSize(2)))
                .andExpect(jsonPath("$.content[*].merchantName", containsInAnyOrder("AMAZON", "SWIGGY")));
        api.get(alice, "/api/v1/ingestion/status")
                .andExpect(jsonPath("$.attention", hasSize(1)))
                .andExpect(jsonPath("$.attention[0].parsed.lastFour").value("7249"));

        // Typing the digits in later works too, and another user's new account never picks them up.
        String bob = api.register("bob");
        api.createAccount(bob, "Kotak", "BANK_ACCOUNT", "7249");
        api.get(alice, "/api/v1/ingestion/status").andExpect(jsonPath("$.attention", hasSize(1)));
        String kotak = api.createAccount(alice, "Kotak", "BANK_ACCOUNT", null);
        api.patch(alice, "/api/v1/accounts/" + kotak, json("lastFour", "7249")).andExpect(status().isOk());
        api.get(alice, "/api/v1/transactions?accountId=" + kotak).andExpect(jsonPath("$.content", hasSize(1)));
        api.get(alice, "/api/v1/ingestion/status").andExpect(jsonPath("$.attention", hasSize(0)));
    }

    @Test
    void institutionNarrowsAccountsSharingLastFour() throws Exception {
        String hdfcSavings = read(api.post(alice, "/api/v1/accounts", json("accountName", "HDFC Savings",
                "institution", "HDFC Bank", "accountType", "BANK_ACCOUNT", "lastFour", "1234")), "$.id");
        Map<String, Object> parsed = debit("10", "1234", "X", null);
        parsed.put("institution", "HDFC Bank");
        String tx = read(send(alice, event("h", parsed)), "$.results[0].transactionId");
        api.get(alice, "/api/v1/transactions/" + tx).andExpect(jsonPath("$.accountId").value(hdfcSavings));

        Map<String, Object> ambiguous = debit("10", "1234", "X", null);
        ambiguous.put("institution", null);
        send(alice, event("amb", ambiguous)).andExpect(jsonPath("$.results[0].status").value("NEEDS_ACCOUNT"));
    }

    @Test
    void threeDigitMaskedAccountsMatchTheirLastFour() throws Exception {
        String tx = read(send(alice, event("icici", debit("75", "234", "UBER", null))), "$.results[0].transactionId");
        api.get(alice, "/api/v1/transactions/" + tx).andExpect(jsonPath("$.accountId").value(axis));
        send(alice, event("short", debit("75", "34", "UBER", null)))
                .andExpect(jsonPath("$.results[0].status").value("NEEDS_ACCOUNT"));
    }

    @Test
    void invalidParsedValuesAreIgnoredWithoutFailingTheBatch() throws Exception {
        Map<String, Object> zero = debit("0", "1234", "X", null);
        Map<String, Object> badDirection = debit("10", "1234", "X", null);
        badDirection.put("direction", "SIDEWAYS");
        Map<String, Object> mismatch = debit("10", "1234", "X", null);
        mismatch.put("transactionType", "INCOME");

        send(alice, event("z", zero), event("d", badDirection), event("m", mismatch),
                event("ok", debit("20", "1234", "X", null)))
                .andExpect(jsonPath("$.results[0].status").value("IGNORED"))
                .andExpect(jsonPath("$.results[0].errorCode").value("INVALID_AMOUNT"))
                .andExpect(jsonPath("$.results[1].errorCode").value("INVALID_DIRECTION"))
                .andExpect(jsonPath("$.results[2].errorCode").value("TYPE_DIRECTION_MISMATCH"))
                .andExpect(jsonPath("$.results[3].status").value("CREATED"));
    }

    @Test
    void delayedSmsUsesTheTransactionDate() throws Exception {
        Map<String, Object> parsed = debit("10", "1234", "X", null);
        parsed.put("transactionDate", "2026-11-06");
        String tx = read(send(alice, event("late", parsed)), "$.results[0].transactionId");
        api.get(alice, "/api/v1/transactions/" + tx)
                .andExpect(jsonPath("$.transactionAt").value("2026-11-06T12:00:00+05:30"));
    }

    @Test
    void cardBillPaymentCreatesAndLinksTheCardLeg() throws Exception {
        Map<String, Object> parsed = debit("15000", "1234", "HDFC CREDIT CARD", "BILL1");
        parsed.put("transactionType", "CARD_PAYMENT");
        parsed.put("counterpartyLastFour", "9876");
        String debitId = read(send(alice, event("bill", parsed))
                .andExpect(jsonPath("$.results[0].status").value("CREATED")), "$.results[0].transactionId");

        api.get(alice, "/api/v1/transactions/" + debitId)
                .andExpect(jsonPath("$.transactionType").value("CARD_PAYMENT"))
                .andExpect(jsonPath("$.links[0].linkType").value("CARD_PAYMENT"));
        api.get(alice, "/api/v1/transactions?accountId=" + card)
                .andExpect(jsonPath("$.content[0].direction").value("CREDIT"))
                .andExpect(jsonPath("$.content[0].transactionType").value("CARD_PAYMENT"));
        api.get(alice, "/api/v1/transactions?type=EXPENSE").andExpect(jsonPath("$.totalElements").value(0));
    }

    @Test
    void cardBillPaymentReusesAnExistingCardCredit() throws Exception {
        String existingCredit = api.createTransaction(alice, json("accountId", card, "amount", "15000",
                "direction", "CREDIT", "transactionType", "INCOME", "transactionAt", "2026-11-07T10:00:00+05:30"));
        Map<String, Object> parsed = debit("15000", "1234", "CARD PAYMENT", null);
        parsed.put("transactionType", "CARD_PAYMENT");
        parsed.put("counterpartyLastFour", "9876");
        send(alice, event("bill2", parsed));

        api.get(alice, "/api/v1/transactions/" + existingCredit)
                .andExpect(jsonPath("$.transactionType").value("CARD_PAYMENT"))
                .andExpect(jsonPath("$.links", hasSize(1)));
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions", Integer.class)).isEqualTo(2);
    }

    @Test
    void rawSmsBodyIsRejectedAndBatchesAreBounded() throws Exception {
        Map<String, Object> withBody = event("b", debit("1", "1234", "X", null));
        withBody.put("body", "Rs.1 debited from A/c XX1234");
        send(alice, withBody).andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/ingestion/events", json("deviceId", "d", "events", List.of()))
                .andExpect(status().isBadRequest());
        Map<String, Object> badHash = event("h", debit("1", "1234", "X", null));
        badHash.put("eventHash", "NOT-HEX");
        send(alice, badHash).andExpect(status().isBadRequest());
    }

    @Test
    void rulesListSupportedInstitutions() throws Exception {
        api.get(alice, "/api/v1/ingestion/rules")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.institutions[?(@.name == 'Axis Bank')].senderCodes[0]").value("AXISBK"));
    }

    @Test
    void ingestionIsRateLimited() throws Exception {
        for (int i = 0; i < 60; i++) {
            api.get(alice, "/api/v1/ingestion/rules").andExpect(status().isOk());
        }
        api.get(alice, "/api/v1/ingestion/rules")
                .andExpect(status().isTooManyRequests())
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.header()
                        .exists("Retry-After"));
        api.get(alice, "/api/v1/accounts").andExpect(status().isOk());
    }
}
