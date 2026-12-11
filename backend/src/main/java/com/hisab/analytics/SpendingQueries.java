package com.hisab.analytics;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.YearMonth;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * Reporting SQL over the transactions table. Everything here follows the financial rules: spend is EXPENSE minus
 * REFUND, transfers and card payments never count, investments and cash withdrawals are reported separately, and
 * excluded transactions are left out.
 */
@Component
public class SpendingQueries {

    static final String EXPENSES = "COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'EXPENSE'), 0)"
            + " - COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'REFUND'), 0)";
    static final String INCOME = "COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'INCOME'), 0)";
    static final String INVESTMENTS = "COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'INVESTMENT'), 0)";
    static final String CASH = "COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'ATM_WITHDRAWAL'), 0)";

    private final JdbcTemplate jdbc;

    public SpendingQueries(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public record Range(Instant from, Instant to) {

        public static Range of(YearMonth month, ZoneId zone) {
            return new Range(month.atDay(1).atStartOfDay(zone).toInstant(),
                    month.plusMonths(1).atDay(1).atStartOfDay(zone).toInstant());
        }

        public static Range months(YearMonth first, YearMonth last, ZoneId zone) {
            return new Range(of(first, zone).from(), of(last, zone).to());
        }
    }

    record Totals(BigDecimal income, BigDecimal expenses, BigDecimal investments, BigDecimal cash, long count) {
    }

    Totals totals(UUID userId, Range range) {
        return jdbc.queryForObject("SELECT " + INCOME + " AS income, " + EXPENSES + " AS expenses, " + INVESTMENTS
                        + " AS investments, " + CASH + " AS cash, COUNT(*) AS cnt FROM transactions"
                        + " WHERE user_id = ? AND NOT is_excluded AND transaction_at >= ? AND transaction_at < ?",
                (rs, i) -> new Totals(rs.getBigDecimal("income"), rs.getBigDecimal("expenses"),
                        rs.getBigDecimal("investments"), rs.getBigDecimal("cash"), rs.getLong("cnt")),
                userId, Timestamp.from(range.from()), Timestamp.from(range.to()));
    }

    /** Net spend per category (EXPENSE − REFUND); a null key is uncategorised spend. */
    public Map<UUID, BigDecimal> spendByCategory(UUID userId, Range range) {
        Map<UUID, BigDecimal> result = new HashMap<>();
        jdbc.query("SELECT category_id, " + EXPENSES + " AS spent FROM transactions"
                        + " WHERE user_id = ? AND NOT is_excluded AND transaction_type IN ('EXPENSE', 'REFUND')"
                        + " AND transaction_at >= ? AND transaction_at < ? GROUP BY category_id",
                rs -> {
                    result.put(rs.getObject("category_id", UUID.class), rs.getBigDecimal("spent"));
                },
                userId, Timestamp.from(range.from()), Timestamp.from(range.to()));
        return result;
    }

    record MerchantRow(UUID merchantId, String name, UUID categoryId, BigDecimal spent, long count) {
    }

    /**
     * Net spend (EXPENSE − REFUND) per merchant and category. Recognised merchants group by merchant; free-text
     * payees group by their lower-cased name. Rows without any merchant are left out.
     */
    List<MerchantRow> spendByMerchant(UUID userId, Range range, UUID upiAppId, UUID categoryId) {
        StringBuilder sql = new StringBuilder("SELECT t.merchant_id,"
                + " MIN(COALESCE(m.canonical_name, btrim(t.merchant_name))) AS name, t.category_id, "
                + EXPENSES + " AS spent, COUNT(*) FILTER (WHERE transaction_type = 'EXPENSE') AS cnt"
                + " FROM transactions t LEFT JOIN merchants m ON m.id = t.merchant_id"
                + " WHERE t.user_id = ? AND NOT t.is_excluded AND t.transaction_type IN ('EXPENSE', 'REFUND')"
                + " AND t.transaction_at >= ? AND t.transaction_at < ?"
                + " AND (t.merchant_id IS NOT NULL OR NULLIF(btrim(t.merchant_name), '') IS NOT NULL)");
        List<Object> args = new ArrayList<>(List.of(userId, Timestamp.from(range.from()),
                Timestamp.from(range.to())));
        if (upiAppId != null) {
            sql.append(" AND t.upi_app_id = ?");
            args.add(upiAppId);
        }
        if (categoryId != null) {
            sql.append(" AND t.category_id = ?");
            args.add(categoryId);
        }
        sql.append(" GROUP BY t.merchant_id, CASE WHEN t.merchant_id IS NULL THEN lower(btrim(t.merchant_name)) END,"
                + " t.category_id HAVING ").append(EXPENSES).append(" <> 0");
        return jdbc.query(sql.toString(),
                (rs, i) -> new MerchantRow(rs.getObject("merchant_id", UUID.class), rs.getString("name"),
                        rs.getObject("category_id", UUID.class), rs.getBigDecimal("spent"), rs.getLong("cnt")),
                args.toArray());
    }

    record MonthRow(String month, BigDecimal income, BigDecimal expenses, BigDecimal investments) {
    }

    List<MonthRow> byMonth(UUID userId, Range range, ZoneId zone) {
        return jdbc.query("SELECT to_char(transaction_at AT TIME ZONE ?, 'YYYY-MM') AS month, " + INCOME
                        + " AS income, " + EXPENSES + " AS expenses, " + INVESTMENTS + " AS investments"
                        + " FROM transactions WHERE user_id = ? AND NOT is_excluded"
                        + " AND transaction_at >= ? AND transaction_at < ? GROUP BY 1",
                (rs, i) -> new MonthRow(rs.getString("month"), rs.getBigDecimal("income"),
                        rs.getBigDecimal("expenses"), rs.getBigDecimal("investments")),
                zone.getId(), userId, Timestamp.from(range.from()), Timestamp.from(range.to()));
    }

    record DayRow(java.time.LocalDate day, BigDecimal income, BigDecimal expenses) {
    }

    List<DayRow> byDay(UUID userId, Range range, ZoneId zone) {
        return jdbc.query("SELECT (transaction_at AT TIME ZONE ?)::date AS day, " + INCOME + " AS income, "
                        + EXPENSES + " AS expenses FROM transactions WHERE user_id = ? AND NOT is_excluded"
                        + " AND transaction_at >= ? AND transaction_at < ? GROUP BY 1",
                (rs, i) -> new DayRow(rs.getObject("day", java.time.LocalDate.class), rs.getBigDecimal("income"),
                        rs.getBigDecimal("expenses")),
                zone.getId(), userId, Timestamp.from(range.from()), Timestamp.from(range.to()));
    }
}
