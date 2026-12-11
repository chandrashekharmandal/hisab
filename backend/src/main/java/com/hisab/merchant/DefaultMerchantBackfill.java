package com.hisab.merchant;

import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/** On startup, gives existing users any built-in merchants added since they signed up. */
@Component
class DefaultMerchantBackfill {

    private static final Logger log = LoggerFactory.getLogger(DefaultMerchantBackfill.class);

    private final MerchantService merchants;
    private final JdbcTemplate jdbc;

    DefaultMerchantBackfill(MerchantService merchants, JdbcTemplate jdbc) {
        this.merchants = merchants;
        this.jdbc = jdbc;
    }

    @EventListener(ApplicationReadyEvent.class)
    void backfill() {
        List<UUID> users = jdbc.queryForList("SELECT id FROM users", UUID.class);
        int added = 0;
        for (UUID userId : users) {
            added += merchants.ensureDefaults(userId);
        }
        if (added > 0) {
            log.info("Added {} built-in merchants across {} users", added, users.size());
        }
    }
}
