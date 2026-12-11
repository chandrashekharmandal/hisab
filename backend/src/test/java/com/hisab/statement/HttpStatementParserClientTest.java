package com.hisab.statement;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class HttpStatementParserClientTest {

    private HttpServer server;
    private final AtomicReference<String> requestBody = new AtomicReference<>();
    private final AtomicReference<String> tokenHeader = new AtomicReference<>();
    private volatile int status;
    private volatile String responseBody;

    @BeforeEach
    void start() throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/parse", exchange -> {
            requestBody.set(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.ISO_8859_1));
            tokenHeader.set(exchange.getRequestHeaders().getFirst("X-Internal-Token"));
            byte[] body = responseBody.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            exchange.sendResponseHeaders(status, body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        server.start();
    }

    @AfterEach
    void stop() {
        server.stop(0);
    }

    private HttpStatementParserClient client() {
        return new HttpStatementParserClient(JsonMapper.builder().build(),
                "http://127.0.0.1:" + server.getAddress().getPort(), "secret-token");
    }

    @Test
    void sendsFileAndPasswordAndParsesRows() {
        status = 200;
        responseBody = """
                {"detectedFormat":"CSV_GENERIC","periodStart":"2026-10-01","periodEnd":"2026-10-31","extra":1,
                 "rows":[{"rowNumber":1,"transactionDate":"2026-10-02","amount":"450.00","direction":"DEBIT",
                          "description":"UPI/SWIGGY","reference":null,"runningBalance":"1000.50"}]}""";

        var result = client().parse("a,b\n1,2".getBytes(), "oct.csv", "pdf-pass");

        assertThat(result.detectedFormat()).isEqualTo("CSV_GENERIC");
        assertThat(result.rows()).singleElement().satisfies(row -> {
            assertThat(row.amount()).isEqualTo("450.00");
            assertThat(row.transactionDate()).isEqualTo("2026-10-02");
        });
        assertThat(tokenHeader.get()).isEqualTo("secret-token");
        assertThat(requestBody.get()).contains("filename=\"oct.csv\"").contains("pdf-pass").contains("a,b");
    }

    @Test
    void maps422ToRejectionWithCode() {
        status = 422;
        responseBody = "{\"code\":\"WRONG_PASSWORD\",\"message\":\"Wrong password.\"}";
        assertThatThrownBy(() -> client().parse(new byte[] {1}, "s.pdf", "x"))
                .isInstanceOfSatisfying(StatementRejectedException.class,
                        e -> assertThat(e.getCode()).isEqualTo("WRONG_PASSWORD"));

        responseBody = "{\"code\":\"SOMETHING_NEW\",\"message\":\"?\"}";
        assertThatThrownBy(() -> client().parse(new byte[] {1}, "s.pdf", null))
                .isInstanceOfSatisfying(StatementRejectedException.class,
                        e -> assertThat(e.getCode()).isEqualTo("UNSUPPORTED_FORMAT"));
    }

    @Test
    void serverErrorsAndOutagesMeanUnavailable() {
        status = 500;
        responseBody = "{}";
        assertThatThrownBy(() -> client().parse(new byte[] {1}, "s.csv", null))
                .isInstanceOf(ParserUnavailableException.class);
        HttpStatementParserClient client = client();
        server.stop(0);
        assertThatThrownBy(() -> client.parse(new byte[] {1}, "s.csv", null))
                .isInstanceOf(ParserUnavailableException.class);
    }
}
