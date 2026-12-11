package com.hisab.support;

import com.hisab.TestcontainersConfiguration;
import com.hisab.common.ratelimit.RateLimiter;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import({TestcontainersConfiguration.class, TestSecurityConfiguration.class, TestStatementParserConfiguration.class})
public abstract class IntegrationTest {

    @Autowired
    protected MockMvc mvc;

    @Autowired
    protected JdbcTemplate jdbc;

    @Autowired
    private RateLimiter rateLimiter;

    @Autowired
    protected FakeStatementParser statementParser;

    @BeforeEach
    void cleanDatabase() {
        jdbc.execute("TRUNCATE users CASCADE");
        rateLimiter.reset();
        statementParser.reset();
    }

    protected static String bearer(String token) {
        return "Bearer " + token;
    }
}
