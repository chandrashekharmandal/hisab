package com.hisab.common;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.IntegrationTest;
import com.hisab.support.TestJwts;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.http.HttpHeaders;

@ExtendWith(OutputCaptureExtension.class)
class SecurityTest extends IntegrationTest {

    @Test
    void healthIsPublic() throws Exception {
        mvc.perform(get("/actuator/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"))
                .andExpect(jsonPath("$.components").doesNotExist());
    }

    @Test
    void otherActuatorEndpointsAreNotExposed() throws Exception {
        String token = TestJwts.valid("user-1");
        mvc.perform(get("/actuator/env").header(HttpHeaders.AUTHORIZATION, bearer(token)))
                .andExpect(status().isNotFound());
        mvc.perform(get("/actuator/env")).andExpect(status().isUnauthorized());
    }

    @Test
    void missingTokenIsRejected() throws Exception {
        mvc.perform(get("/api/v1/users/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(header().string(HttpHeaders.WWW_AUTHENTICATE, org.hamcrest.Matchers.startsWith("Bearer")));
    }

    static java.util.stream.Stream<Arguments> invalidTokens() {
        return java.util.stream.Stream.of(
                Arguments.of("malformed", "not-a-jwt"),
                Arguments.of("expired", TestJwts.forSubject("user-1").expired().sign()),
                Arguments.of("wrong issuer", TestJwts.forSubject("user-1")
                        .issuer("https://securetoken.google.com/someone-else").sign()),
                Arguments.of("wrong audience", TestJwts.forSubject("user-1").audience("someone-else").sign()),
                Arguments.of("untrusted signing key", TestJwts.forSubject("user-1").signedByUntrustedKey().sign()),
                Arguments.of("blank subject", TestJwts.forSubject(" ").sign()));
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("invalidTokens")
    void invalidTokenIsRejected(String reason, String token, CapturedOutput output) throws Exception {
        mvc.perform(post("/api/v1/auth/sync").header(HttpHeaders.AUTHORIZATION, bearer(token)))
                .andExpect(status().isUnauthorized());
        Integer users = jdbc.queryForObject("SELECT count(*) FROM users", Integer.class);
        assertThat(users).isZero();
        assertThat(output.getAll()).doesNotContain(token);
    }

    @Test
    void validTokenIsAccepted() throws Exception {
        mvc.perform(post("/api/v1/auth/sync").header(HttpHeaders.AUTHORIZATION, bearer(TestJwts.valid("user-1"))))
                .andExpect(status().isCreated());
    }

    @Test
    void unknownRouteReturnsProblemDetail() throws Exception {
        mvc.perform(get("/api/v1/nope").header(HttpHeaders.AUTHORIZATION, bearer(TestJwts.valid("user-1"))))
                .andExpect(status().isNotFound())
                .andExpect(header().string(HttpHeaders.CONTENT_TYPE, "application/problem+json"))
                .andExpect(jsonPath("$.status").value(404));
    }

    @Test
    void requestIdIsGeneratedOrPropagated() throws Exception {
        mvc.perform(get("/actuator/health"))
                .andExpect(header().string("X-Request-Id", org.hamcrest.Matchers.matchesPattern("[0-9a-f-]{36}")));
        mvc.perform(get("/actuator/health").header("X-Request-Id", "client-req-12345"))
                .andExpect(header().string("X-Request-Id", "client-req-12345"));
        mvc.perform(get("/actuator/health").header("X-Request-Id", "bad id\r\ninjected"))
                .andExpect(header().string("X-Request-Id", org.hamcrest.Matchers.matchesPattern("[0-9a-f-]{36}")));
    }
}
