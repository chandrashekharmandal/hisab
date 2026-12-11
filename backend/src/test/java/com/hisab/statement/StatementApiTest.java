package com.hisab.statement;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.read;
import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.statement.StatementParserClient.ParseResponse;
import com.hisab.statement.StatementParserClient.ParsedRow;
import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.ResultActions;

class StatementApiTest extends IntegrationTest {

    private Api api;
    private String alice;
    private String bank;

    private static final List<ParsedRow> ROWS = List.of(
            new ParsedRow(1, LocalDate.parse("2026-10-02"), "450.00", "DEBIT", "UPI/629812345678/SWIGGY/swiggy@icici",
                    "629812345678", "9550.00"),
            new ParsedRow(2, LocalDate.parse("2026-10-03"), "85000.00", "CREDIT", "NEFT-HDFC0000123-ACME CORP-SALARY",
                    null, "94550.00"),
            new ParsedRow(3, LocalDate.parse("2026-10-04"), "2000.00", "DEBIT", "ATW-512345XXXXXX1234-ATM MUMBAI",
                    null, "92550.00"),
            new ParsedRow(4, LocalDate.parse("2026-10-05"), "-5", "DEBIT", "garbage row", null, null));

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
        bank = api.createAccount(alice, "Axis Savings", "BANK_ACCOUNT", "1234");
        statementParser.respond(call -> new ParseResponse("CSV_GENERIC", null, null, ROWS));
    }

    private ResultActions upload(String token, String account, String name, byte[] content, String password)
            throws Exception {
        var request = multipart("/api/v1/statements/upload")
                .file(new MockMultipartFile("file", name, "application/octet-stream", content))
                .param("accountId", account)
                .header("Authorization", "Bearer " + token);
        if (password != null) {
            request.param("password", password);
        }
        return mvc.perform(request);
    }

    @Test
    void uploadPreviewConfirmCreatesTransactions() throws Exception {
        api.createTransaction(alice, json("accountId", bank, "amount", "450", "direction", "DEBIT",
                "transactionType", "EXPENSE", "externalTransactionId", "629812345678",
                "transactionAt", "2026-10-02T09:00:00+05:30"));

        String id = read(upload(alice, bank, "oct.csv", "csv-bytes".getBytes(), null)
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("PARSED"))
                .andExpect(jsonPath("$.fileType").value("CSV"))
                .andExpect(jsonPath("$.rowCount").value(3))
                .andExpect(jsonPath("$.duplicateCount").value(1))
                .andExpect(jsonPath("$.selectedCount").value(2))
                .andExpect(jsonPath("$.periodStart").value("2026-10-02"))
                .andExpect(jsonPath("$.periodEnd").value("2026-10-04")), "$.id");
        assertThat(statementParser.calls()).singleElement()
                .satisfies(c -> assertThat(c.password()).isNull());

        api.get(alice, "/api/v1/statements/" + id + "/preview")
                .andExpect(jsonPath("$.rows", hasSize(3)))
                .andExpect(jsonPath("$.rows[0].duplicateOf").isNotEmpty())
                .andExpect(jsonPath("$.rows[0].selected").value(false))
                .andExpect(jsonPath("$.rows[1].amount").value("85000.00"));

        api.post(alice, "/api/v1/statements/" + id + "/confirm", "")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CONFIRMED"))
                .andExpect(jsonPath("$.importedCount").value(2));
        api.post(alice, "/api/v1/statements/" + id + "/confirm", "").andExpect(status().isConflict());

        api.get(alice, "/api/v1/transactions?type=INCOME")
                .andExpect(jsonPath("$.content[0].merchantName").value("ACME CORP"))
                .andExpect(jsonPath("$.content[0].source").value("STATEMENT"))
                .andExpect(jsonPath("$.content[0].paymentMethod").value("NEFT_IMPS_RTGS"))
                .andExpect(jsonPath("$.content[0].transactionAt").value("2026-10-03T12:00:00+05:30"));
        api.get(alice, "/api/v1/transactions?type=ATM_WITHDRAWAL").andExpect(jsonPath("$.totalElements").value(1));
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions", Integer.class)).isEqualTo(3);
    }

    @Test
    void selectionChangesWhatIsImported() throws Exception {
        String id = read(upload(alice, bank, "oct.csv", "x".getBytes(), null), "$.id");
        List<String> rowIds = read(api.get(alice, "/api/v1/statements/" + id + "/preview"), "$.rows[*].id");

        api.patch(alice, "/api/v1/statements/" + id + "/rows", Api.toJson(List.of(
                        Api.map("rowId", rowIds.get(1), "selected", false))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.import.selectedCount").value(2));
        api.patch(alice, "/api/v1/statements/" + id + "/rows", Api.toJson(List.of(
                        Api.map("rowId", java.util.UUID.randomUUID().toString(), "selected", true))))
                .andExpect(status().isNotFound());

        api.post(alice, "/api/v1/statements/" + id + "/confirm", "").andExpect(jsonPath("$.importedCount").value(2));
        api.get(alice, "/api/v1/transactions?type=INCOME").andExpect(jsonPath("$.totalElements").value(0));
    }

    @Test
    void sameFileIsNotImportedTwice() throws Exception {
        String first = read(upload(alice, bank, "oct.csv", "same".getBytes(), null), "$.id");
        upload(alice, bank, "renamed.csv", "same".getBytes(), null)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(first));
        assertThat(statementParser.calls()).hasSize(1);
    }

    @Test
    void parserRejectionsBecome422WithCodeAndStoreNothing() throws Exception {
        statementParser.respond(call -> {
            throw new StatementRejectedException(call.password() == null ? "PASSWORD_REQUIRED" : "WRONG_PASSWORD",
                    "The PDF needs a password.");
        });
        upload(alice, bank, "s.pdf", "%PDF".getBytes(), null)
                .andExpect(status().isUnprocessableContent())
                .andExpect(jsonPath("$.code").value("PASSWORD_REQUIRED"));
        upload(alice, bank, "s.pdf", "%PDF".getBytes(), "guess")
                .andExpect(jsonPath("$.code").value("WRONG_PASSWORD"));
        assertThat(statementParser.calls().get(1).password()).isEqualTo("guess");

        upload(alice, bank, "s.docx", "x".getBytes(), null)
                .andExpect(status().isUnprocessableContent())
                .andExpect(jsonPath("$.code").value("UNSUPPORTED_FORMAT"));
        upload(alice, bank, "empty.csv", new byte[0], null).andExpect(jsonPath("$.code").value("CORRUPT_FILE"));

        statementParser.respond(call -> new ParseResponse("CSV_GENERIC", null, null, List.of(ROWS.get(3))));
        upload(alice, bank, "junk.csv", "junk".getBytes(), null)
                .andExpect(jsonPath("$.code").value("NO_TRANSACTIONS_FOUND"));

        statementParser.respond(call -> {
            throw new ParserUnavailableException("down", null);
        });
        upload(alice, bank, "oct.csv", "y".getBytes(), null).andExpect(status().isServiceUnavailable());

        assertThat(jdbc.queryForObject("SELECT count(*) FROM statement_imports", Integer.class)).isZero();
    }

    @Test
    void importsAreScopedToOwnerAndDeletingKeepsTransactions() throws Exception {
        String bob = api.register("bob");
        upload(bob, bank, "oct.csv", "x".getBytes(), null).andExpect(status().isNotFound());

        String id = read(upload(alice, bank, "oct.csv", "x".getBytes(), null), "$.id");
        api.get(bob, "/api/v1/statements/" + id).andExpect(status().isNotFound());
        api.post(bob, "/api/v1/statements/" + id + "/confirm", "").andExpect(status().isNotFound());
        api.get(bob, "/api/v1/statements").andExpect(jsonPath("$", hasSize(0)));

        api.post(alice, "/api/v1/statements/" + id + "/confirm", "");
        api.delete(alice, "/api/v1/statements/" + id).andExpect(status().isNoContent());
        api.get(alice, "/api/v1/transactions").andExpect(jsonPath("$.totalElements").value(3));
        assertThat(jdbc.queryForObject("SELECT count(*) FROM transactions WHERE statement_import_id IS NOT NULL",
                Integer.class)).isZero();
        api.get(alice, "/api/v1/statements/" + id).andExpect(status().isNotFound());
    }

    @Test
    void passwordIsNeverStored() throws Exception {
        upload(alice, bank, "s.pdf", "%PDF-1".getBytes(), "my-secret-pdf-pass").andExpect(status().isCreated());
        String dump = jdbc.queryForObject("""
                SELECT string_agg(row_to_json(s)::text, ' ') FROM statement_imports s""", String.class);
        assertThat(dump).doesNotContain("my-secret-pdf-pass");
        api.get(alice, "/api/v1/statements")
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].fileName").value("s.pdf"))
                .andExpect(jsonPath("$[0].fileType").value("PDF"))
                .andExpect(jsonPath("$[0].password").doesNotExist());
    }
}
