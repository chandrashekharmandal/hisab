package com.hisab;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.hisab.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DuplicateKeyException;

class HisabBackendApplicationTests extends IntegrationTest {

    @Test
    void flywayAppliedV1AndHibernateSchemaValidationPassed() {
        Integer applied = jdbc.queryForObject(
                "SELECT count(*) FROM flyway_schema_history WHERE version = '1' AND success", Integer.class);
        assertThat(applied).isEqualTo(1);
    }

    @Test
    void identityIsUniquePerProvider() {
        jdbc.update("INSERT INTO users (auth_subject) VALUES ('same-subject')");
        assertThatThrownBy(() -> jdbc.update("INSERT INTO users (auth_subject) VALUES ('same-subject')"))
                .isInstanceOf(DuplicateKeyException.class);
    }

    @Test
    void newUserGetsIndianDefaults() {
        jdbc.update("INSERT INTO users (auth_subject) VALUES ('defaults')");
        var row = jdbc.queryForMap("SELECT timezone, default_currency, auth_provider FROM users");
        assertThat(row).containsEntry("timezone", "Asia/Kolkata")
                .containsEntry("default_currency", "INR")
                .containsEntry("auth_provider", "FIREBASE");
    }
}
