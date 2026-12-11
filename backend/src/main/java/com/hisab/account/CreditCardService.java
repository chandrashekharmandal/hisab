package com.hisab.account;

import com.hisab.account.AccountDtos.CreditCardSummary;
import com.hisab.user.CurrentUser;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CreditCardService {

    private static final BigDecimal HUNDRED = BigDecimal.valueOf(100);

    private final AccountService accountService;
    private final AccountActivity activity;

    public CreditCardService(AccountService accountService, AccountActivity activity) {
        this.accountService = accountService;
        this.activity = activity;
    }

    @Transactional(readOnly = true)
    public List<CreditCardSummary> summaries(CurrentUser user) {
        List<FinancialAccount> cards = accountService.activeCards(user.id());
        Map<UUID, CreditCardDetails> details = accountService.cardDetails(cards);
        LocalDate today = LocalDate.now(user.zone());
        return cards.stream().map(card -> summarize(user, card, details.get(card.getId()), today)).toList();
    }

    private CreditCardSummary summarize(CurrentUser user, FinancialAccount card, CreditCardDetails details,
                                        LocalDate today) {
        BigDecimal outstanding = accountService.currentBalance(card, user.zone());
        BigDecimal limit = details == null ? null : details.getCreditLimit();
        BillingCycle cycle = details == null || details.getStatementDay() == null
                ? null
                : BillingCycle.of(details.getStatementDay(),
                        details.getPaymentDueDay() == null ? null : details.getPaymentDueDay().intValue(), today);
        LocalDate cycleStart = cycle == null ? today.withDayOfMonth(1) : cycle.lastStatementDate().plusDays(1);
        Instant since = cycleStart.atStartOfDay(user.zone()).toInstant();
        return new CreditCardSummary(
                card.getId(),
                card.getAccountName(),
                card.getInstitution(),
                card.getLastFour(),
                details == null ? null : details.getCardNetwork(),
                limit,
                outstanding,
                limit == null ? null : limit.subtract(outstanding).setScale(2),
                limit == null || limit.signum() == 0
                        ? null
                        : outstanding.multiply(HUNDRED).divide(limit, 2, RoundingMode.HALF_UP),
                details == null ? null : details.getStatementDay(),
                details == null ? null : details.getPaymentDueDay(),
                cycle == null ? null : cycle.lastStatementDate(),
                cycle == null ? null : cycle.nextStatementDate(),
                cycle == null ? null : cycle.nextDueDate(),
                activity.netSpend(card.getId(), since).setScale(2));
    }
}
