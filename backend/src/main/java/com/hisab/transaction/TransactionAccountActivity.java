package com.hisab.transaction;

import com.hisab.account.AccountActivity;
import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

@Component
class TransactionAccountActivity implements AccountActivity {

    private final JdbcTemplate jdbc;

    TransactionAccountActivity(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public Flows flows(UUID accountId, Instant since) {
        return jdbc.queryForObject("""
                SELECT COALESCE(SUM(amount) FILTER (WHERE direction = 'DEBIT'), 0)  AS debits,
                       COALESCE(SUM(amount) FILTER (WHERE direction = 'CREDIT'), 0) AS credits
                FROM transactions
                WHERE account_id = ? AND transaction_at >= ?
                """, (rs, i) -> new Flows(rs.getBigDecimal("debits"), rs.getBigDecimal("credits")),
                accountId, Timestamp.from(since == null ? Instant.EPOCH : since));
    }

    @Override
    public BigDecimal netSpend(UUID accountId, Instant since) {
        return jdbc.queryForObject("""
                SELECT COALESCE(SUM(CASE transaction_type WHEN 'EXPENSE' THEN amount ELSE -amount END), 0)
                FROM transactions
                WHERE account_id = ? AND transaction_at >= ? AND transaction_type IN ('EXPENSE', 'REFUND')
                  AND NOT is_excluded
                """, BigDecimal.class, accountId, Timestamp.from(since));
    }
}
