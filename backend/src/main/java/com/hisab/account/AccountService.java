package com.hisab.account;

import com.hisab.account.AccountDtos.AccountResponse;
import com.hisab.account.AccountDtos.CreateAccountRequest;
import com.hisab.account.AccountDtos.CreditCardDetailsRequest;
import com.hisab.account.AccountDtos.CreditCardDetailsResponse;
import com.hisab.account.AccountDtos.UpdateAccountRequest;
import com.hisab.common.web.BadRequestException;
import com.hisab.common.web.ConflictException;
import com.hisab.common.web.CreateResult;
import com.hisab.common.web.NotFoundException;
import com.hisab.user.CurrentUser;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AccountService {

    private final FinancialAccountRepository accounts;
    private final CreditCardDetailsRepository cards;
    private final AccountActivity activity;
    private final ApplicationEventPublisher events;

    public AccountService(FinancialAccountRepository accounts, CreditCardDetailsRepository cards,
                          AccountActivity activity, ApplicationEventPublisher events) {
        this.accounts = accounts;
        this.cards = cards;
        this.activity = activity;
        this.events = events;
    }

    /** The caller's account, or 404 — another user's id is indistinguishable from a missing one. */
    @Transactional(readOnly = true)
    public FinancialAccount requireOwned(UUID userId, UUID accountId) {
        return accounts.findByIdAndUserId(accountId, userId)
                .orElseThrow(() -> new NotFoundException("Account not found."));
    }

    @Transactional(readOnly = true)
    public FinancialAccount requireActive(UUID userId, UUID accountId) {
        FinancialAccount account = requireOwned(userId, accountId);
        if (!account.isActive()) {
            throw new BadRequestException("Account is archived. Reactivate it before adding transactions.");
        }
        return account;
    }

    @Transactional(readOnly = true)
    public List<FinancialAccount> findActiveByLastFour(UUID userId, String lastFour) {
        return accounts.findByUserIdAndActiveTrueOrderByCreatedAt(userId).stream()
                .filter(a -> lastFour.equals(a.getLastFour()))
                .toList();
    }

    /** For banks that mask all but three digits (ICICI: "XX123"): accounts whose last four end with them. */
    @Transactional(readOnly = true)
    public List<FinancialAccount> findActiveByLastDigits(UUID userId, String lastDigits) {
        return accounts.findByUserIdAndActiveTrueOrderByCreatedAt(userId).stream()
                .filter(a -> a.getLastFour() != null && a.getLastFour().endsWith(lastDigits))
                .toList();
    }

    @Transactional(readOnly = true)
    public Map<UUID, FinancialAccount> allForUser(UUID userId) {
        return accounts.findByUserIdOrderByCreatedAt(userId).stream()
                .collect(Collectors.toMap(FinancialAccount::getId, Function.identity()));
    }

    @Transactional(readOnly = true)
    public List<FinancialAccount> activeCards(UUID userId) {
        return accounts.findByUserIdAndActiveTrueOrderByCreatedAt(userId).stream()
                .filter(a -> a.getAccountType() == AccountType.CREDIT_CARD)
                .toList();
    }

    @Transactional(readOnly = true)
    public Map<UUID, CreditCardDetails> cardDetails(List<FinancialAccount> found) {
        return cards.findByAccountIdIn(found.stream().map(FinancialAccount::getId).toList()).stream()
                .collect(Collectors.toMap(CreditCardDetails::getAccountId, Function.identity()));
    }

    /**
     * Bank, cash and wallet: what you hold (opening + credits − debits). Credit card: what you owe
     * (opening + debits − credits). Counts transactions from the opening-balance date, or all of them.
     */
    @Transactional(readOnly = true)
    public BigDecimal currentBalance(FinancialAccount account, ZoneId zone) {
        Instant since = account.getOpeningBalanceDate() == null
                ? null
                : account.getOpeningBalanceDate().atStartOfDay(zone).toInstant();
        AccountActivity.Flows flows = activity.flows(account.getId(), since);
        BigDecimal balance = account.getAccountType() == AccountType.CREDIT_CARD
                ? account.getOpeningBalance().add(flows.debits()).subtract(flows.credits())
                : account.getOpeningBalance().add(flows.credits()).subtract(flows.debits());
        return balance.setScale(2);
    }

    @Transactional(readOnly = true)
    public List<AccountResponse> list(CurrentUser user, boolean includeArchived) {
        List<FinancialAccount> found = includeArchived
                ? accounts.findByUserIdOrderByCreatedAt(user.id())
                : accounts.findByUserIdAndActiveTrueOrderByCreatedAt(user.id());
        Map<UUID, CreditCardDetails> cardsById = cardDetails(found);
        return found.stream()
                .map(a -> AccountResponse.from(a, cardsById.get(a.getId()), currentBalance(a, user.zone())))
                .toList();
    }

    @Transactional(readOnly = true)
    public AccountResponse get(CurrentUser user, UUID accountId) {
        return toResponse(requireOwned(user.id(), accountId), user.zone());
    }

    @Transactional
    public CreateResult<AccountResponse> create(CurrentUser user, CreateAccountRequest request) {
        if (request.id() != null) {
            var existing = accounts.findById(request.id());
            if (existing.isPresent()) {
                if (!existing.get().getUserId().equals(user.id())) {
                    throw new ConflictException("This id is already in use.");
                }
                return new CreateResult<>(toResponse(existing.get(), user.zone()), false);
            }
        }
        FinancialAccount account = new FinancialAccount(
                request.id() != null ? request.id() : UUID.randomUUID(), user.id(), request.accountType());
        account.setAccountName(request.accountName().strip());
        account.setInstitution(blankToNull(request.institution()));
        account.setLastFour(request.lastFour());
        account.setCurrency(request.currency() != null ? request.currency() : user.defaultCurrency());
        if (request.openingBalance() != null) {
            account.setOpeningBalance(request.openingBalance().setScale(2));
        }
        account.setOpeningBalanceDate(request.openingBalanceDate());
        FinancialAccount saved = accounts.saveAndFlush(account);
        if (saved.getLastFour() != null) {
            events.publishEvent(new AccountsChangedEvent(user));
        }
        return new CreateResult<>(toResponse(saved, user.zone()), true);
    }

    @Transactional
    public AccountResponse update(CurrentUser user, UUID accountId, UpdateAccountRequest request) {
        FinancialAccount account = requireOwned(user.id(), accountId);
        if (request.accountName() != null) {
            account.setAccountName(request.accountName().strip());
        }
        if (request.institution() != null) {
            account.setInstitution(blankToNull(request.institution()));
        }
        if (request.lastFour() != null) {
            account.setLastFour(blankToNull(request.lastFour()));
        }
        if (request.openingBalance() != null) {
            account.setOpeningBalance(request.openingBalance().setScale(2));
        }
        if (request.openingBalanceDate() != null) {
            account.setOpeningBalanceDate(request.openingBalanceDate());
        }
        if (request.isActive() != null) {
            account.setActive(request.isActive());
        }
        accounts.flush();
        if (account.isActive() && account.getLastFour() != null
                && (request.lastFour() != null || Boolean.TRUE.equals(request.isActive()))) {
            events.publishEvent(new AccountsChangedEvent(user));
        }
        return toResponse(account, user.zone());
    }

    @Transactional
    public void archive(UUID userId, UUID accountId) {
        requireOwned(userId, accountId).setActive(false);
    }

    @Transactional
    public CreditCardDetailsResponse putCreditCardDetails(UUID userId, UUID accountId,
                                                          CreditCardDetailsRequest request) {
        FinancialAccount account = requireOwned(userId, accountId);
        if (account.getAccountType() != AccountType.CREDIT_CARD) {
            throw new BadRequestException("Credit card details can only be set on a CREDIT_CARD account.");
        }
        CreditCardDetails card = cards.findById(accountId).orElseGet(() -> new CreditCardDetails(accountId));
        card.replace(blankToNull(request.cardNetwork()),
                request.creditLimit() == null ? null : request.creditLimit().setScale(2),
                request.statementDay(), request.paymentDueDay(),
                request.annualFee() == null ? BigDecimal.ZERO.setScale(2) : request.annualFee().setScale(2));
        return CreditCardDetailsResponse.from(cards.save(card));
    }

    private AccountResponse toResponse(FinancialAccount account, ZoneId zone) {
        CreditCardDetails card = account.getAccountType() == AccountType.CREDIT_CARD
                ? cards.findById(account.getId()).orElse(null)
                : null;
        return AccountResponse.from(account, card, currentBalance(account, zone));
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }
}
