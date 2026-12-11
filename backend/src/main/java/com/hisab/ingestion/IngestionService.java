package com.hisab.ingestion;

import com.hisab.account.AccountService;
import com.hisab.account.AccountsChangedEvent;
import com.hisab.account.AccountType;
import com.hisab.account.FinancialAccount;
import com.hisab.common.web.ConflictException;
import com.hisab.common.web.NotFoundException;
import com.hisab.ingestion.IngestionDtos.AttentionEvent;
import com.hisab.ingestion.IngestionDtos.EventResult;
import com.hisab.ingestion.IngestionDtos.IngestEventsRequest;
import com.hisab.ingestion.IngestionDtos.IngestEventsResponse;
import com.hisab.ingestion.IngestionDtos.Institution;
import com.hisab.ingestion.IngestionDtos.ParsedSms;
import com.hisab.ingestion.IngestionDtos.RulesResponse;
import com.hisab.ingestion.IngestionDtos.SmsEvent;
import com.hisab.ingestion.IngestionDtos.SourceStatus;
import com.hisab.ingestion.IngestionDtos.StatusResponse;
import com.hisab.merchant.MerchantText;
import com.hisab.transaction.Direction;
import com.hisab.transaction.PaymentMethod;
import com.hisab.transaction.TransactionDtos.ImportOutcome;
import com.hisab.transaction.TransactionDtos.ImportedTransaction;
import com.hisab.transaction.TransactionDtos.TransactionResponse;
import com.hisab.transaction.TransactionLinkService;
import com.hisab.transaction.TransactionService;
import com.hisab.transaction.TransactionSource;
import com.hisab.transaction.TransactionType;
import com.hisab.user.CurrentUser;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.json.JsonMapper;

/**
 * Turns device-parsed SMS events into transactions. Each event is processed in its own database transaction, so one
 * bad event never loses the rest of the batch, and every event leaves an audit row (without the SMS text).
 */
@Service
public class IngestionService {

    private static final Logger log = LoggerFactory.getLogger(IngestionService.class);
    private static final Duration FUTURE_TOLERANCE = Duration.ofDays(1);
    private static final List<IngestionStatus> ATTENTION =
            List.of(IngestionStatus.NEEDS_ACCOUNT, IngestionStatus.FAILED, IngestionStatus.IGNORED);

    static final List<Institution> INSTITUTIONS = List.of(
            new Institution("Axis Bank", List.of("AXISBK", "AXISBN", "AXISCR")),
            new Institution("HDFC Bank", List.of("HDFCBK", "HDFCBN")),
            new Institution("ICICI Bank", List.of("ICICIB", "ICICIT")),
            new Institution("State Bank of India", List.of("SBIINB", "SBIUPI", "SBICRD", "ATMSBI", "CBSSBI")),
            new Institution("Kotak Mahindra Bank", List.of("KOTAKB", "KOTAKM")));

    private final IngestionSourceRepository sources;
    private final IngestionEventRepository events;
    private final AccountService accountService;
    private final TransactionService transactionService;
    private final TransactionLinkService linkService;
    private final JsonMapper json;
    private final TransactionTemplate newTransaction;

    public IngestionService(IngestionSourceRepository sources, IngestionEventRepository events,
                            AccountService accountService, TransactionService transactionService,
                            TransactionLinkService linkService, JsonMapper json,
                            PlatformTransactionManager transactionManager) {
        this.sources = sources;
        this.events = events;
        this.accountService = accountService;
        this.transactionService = transactionService;
        this.linkService = linkService;
        this.json = json;
        this.newTransaction = new TransactionTemplate(transactionManager);
        this.newTransaction.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    record Validated(BigDecimal amount, Direction direction, TransactionType type, PaymentMethod method,
                     Instant transactionAt, String errorCode) {

        static Validated rejected(String errorCode) {
            return new Validated(null, null, null, null, null, errorCode);
        }
    }

    public IngestEventsResponse ingest(CurrentUser user, IngestEventsRequest request) {
        UUID sourceId = newTransaction.execute(status -> upsertSource(user, request).getId());
        List<EventResult> results = new ArrayList<>();
        for (SmsEvent event : request.events()) {
            results.add(processSafely(user, sourceId, event));
        }
        return new IngestEventsResponse(results);
    }

    @Transactional
    public TransactionResponse assign(CurrentUser user, UUID eventId, UUID accountId) {
        IngestionEvent event = events.findByIdAndUserId(eventId, user.id())
                .orElseThrow(() -> new NotFoundException("Ingestion event not found."));
        if (event.getStatus() != IngestionStatus.NEEDS_ACCOUNT) {
            throw new ConflictException("Only events waiting for an account can be assigned.");
        }
        FinancialAccount account = accountService.requireActive(user.id(), accountId);
        ParsedSms parsed = json.readValue(event.getParsedPayload(), ParsedSms.class);
        Validated validated = validate(user, parsed, event.getReceivedAt());
        EventResult result = createTransaction(user, event, account, validated, parsed, event.getId().toString());
        return transactionService.get(user, result.transactionId());
    }

    /** After a new or changed account, turns waiting SMS events that now match exactly one account into transactions. */
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onAccountsChanged(AccountsChangedEvent event) {
        int created = rematch(event.user());
        if (created > 0) {
            log.info("Matched {} waiting SMS events to accounts", created);
        }
    }

    /** Retries every NEEDS_ACCOUNT event of the user, each in its own transaction. Returns how many got a transaction. */
    public int rematch(CurrentUser user) {
        List<UUID> waiting = events.findByUserIdAndStatusOrderByReceivedAtAsc(user.id(), IngestionStatus.NEEDS_ACCOUNT)
                .stream().map(IngestionEvent::getId).toList();
        int created = 0;
        for (UUID id : waiting) {
            try {
                Boolean done = newTransaction.execute(status -> {
                    IngestionEvent event = events.findById(id).orElse(null);
                    if (event == null || event.getStatus() != IngestionStatus.NEEDS_ACCOUNT) {
                        return false;
                    }
                    ParsedSms parsed = json.readValue(event.getParsedPayload(), ParsedSms.class);
                    Optional<FinancialAccount> account = matchAccount(user, parsed);
                    if (account.isEmpty()) {
                        return false;
                    }
                    Validated validated = validate(user, parsed, event.getReceivedAt());
                    if (validated.errorCode() != null) {
                        event.complete(IngestionStatus.IGNORED, validated.errorCode(), null);
                        return false;
                    }
                    EventResult result = createTransaction(user, event, account.get(), validated, parsed,
                            event.getId().toString());
                    return result.status() == IngestionStatus.CREATED;
                });
                if (Boolean.TRUE.equals(done)) {
                    created++;
                }
            } catch (RuntimeException e) {
                log.warn("Re-matching an SMS event failed: {}", e.getClass().getSimpleName());
            }
        }
        return created;
    }

    @Transactional(readOnly = true)
    public StatusResponse status(CurrentUser user) {
        Map<UUID, Map<IngestionStatus, Long>> counts = new HashMap<>();
        for (IngestionEventRepository.StatusCount row : events.countBySourceAndStatus(user.id())) {
            counts.computeIfAbsent(row.getSourceId(), k -> new EnumMap<>(IngestionStatus.class))
                    .put(row.getStatus(), row.getCount());
        }
        List<SourceStatus> sourceStatuses = sources.findByUserIdOrderByLastSeenAtDesc(user.id()).stream()
                .map(s -> new SourceStatus(s.getId(), s.getSourceType(), s.getDeviceId(), s.getDeviceName(),
                        s.getLastSeenAt(), counts.getOrDefault(s.getId(), Map.of())))
                .toList();
        List<AttentionEvent> attention = events.findTop50ByUserIdAndStatusInOrderByCreatedAtDesc(user.id(), ATTENTION)
                .stream()
                .map(e -> new AttentionEvent(e.getId(), e.getSender(), e.getReceivedAt(), e.getStatus(),
                        e.getErrorCode(), json.readTree(e.getParsedPayload()), e.getTransactionId()))
                .toList();
        return new StatusResponse(sourceStatuses, attention);
    }

    public RulesResponse rules() {
        return new RulesResponse(INSTITUTIONS);
    }

    private IngestionSource upsertSource(CurrentUser user, IngestEventsRequest request) {
        IngestionSource source = sources.findByUserIdAndSourceTypeAndDeviceId(
                        user.id(), IngestionSource.ANDROID_SMS, request.deviceId())
                .orElseGet(() -> new IngestionSource(user.id(), IngestionSource.ANDROID_SMS, request.deviceId()));
        source.seen(request.deviceName(), Instant.now());
        return sources.save(source);
    }

    private EventResult processSafely(CurrentUser user, UUID sourceId, SmsEvent event) {
        try {
            return newTransaction.execute(status -> process(user, sourceId, event));
        } catch (DataIntegrityViolationException concurrentDuplicate) {
            return events.findBySourceIdAndEventHash(sourceId, event.eventHash())
                    .map(existing -> new EventResult(event.eventId(), IngestionStatus.DUPLICATE,
                            existing.getTransactionId(), null, null))
                    .orElseGet(() -> new EventResult(event.eventId(), IngestionStatus.FAILED, null, null,
                            "CONFLICT"));
        } catch (RuntimeException e) {
            log.warn("Ingestion event failed: {}", e.getClass().getSimpleName());
            try {
                newTransaction.executeWithoutResult(status -> {
                    IngestionEvent failed = newEvent(user, sourceId, event);
                    failed.complete(IngestionStatus.FAILED, "PROCESSING_ERROR", null);
                    events.save(failed);
                });
            } catch (RuntimeException ignored) {
                log.warn("Could not record failed ingestion event");
            }
            return new EventResult(event.eventId(), IngestionStatus.FAILED, null, null, "PROCESSING_ERROR");
        }
    }

    private EventResult process(CurrentUser user, UUID sourceId, SmsEvent smsEvent) {
        Optional<IngestionEvent> existing = events.findBySourceIdAndEventHash(sourceId, smsEvent.eventHash());
        if (existing.isPresent()) {
            return new EventResult(smsEvent.eventId(), IngestionStatus.DUPLICATE, existing.get().getTransactionId(),
                    null, null);
        }
        IngestionEvent event = events.saveAndFlush(newEvent(user, sourceId, smsEvent));
        Validated validated = validate(user, smsEvent.parsed(), smsEvent.receivedAt().toInstant());
        if (validated.errorCode() != null) {
            event.complete(IngestionStatus.IGNORED, validated.errorCode(), null);
            return new EventResult(smsEvent.eventId(), IngestionStatus.IGNORED, null, null, validated.errorCode());
        }
        Optional<FinancialAccount> account = matchAccount(user, smsEvent.parsed());
        if (account.isEmpty()) {
            event.complete(IngestionStatus.NEEDS_ACCOUNT, null, null);
            return new EventResult(smsEvent.eventId(), IngestionStatus.NEEDS_ACCOUNT, null, null, null);
        }
        return createTransaction(user, event, account.get(), validated, smsEvent.parsed(), smsEvent.eventId());
    }

    private IngestionEvent newEvent(CurrentUser user, UUID sourceId, SmsEvent smsEvent) {
        return new IngestionEvent(user.id(), sourceId, smsEvent.eventId(), smsEvent.eventHash(), smsEvent.sender(),
                smsEvent.receivedAt().toInstant(), json.writeValueAsString(smsEvent.parsed()));
    }

    private EventResult createTransaction(CurrentUser user, IngestionEvent event, FinancialAccount account,
                                          Validated v, ParsedSms parsed, String clientEventId) {
        ImportOutcome outcome = transactionService.createImported(user, new ImportedTransaction(
                account.getId(), v.amount(), v.direction(), v.type(), v.method(), parsed.merchant(), null,
                v.transactionAt(), parsed.referenceNumber(), TransactionSource.SMS, event.getId(), null));
        if (outcome.duplicate()) {
            event.complete(IngestionStatus.DUPLICATE, null, outcome.transactionId());
            return new EventResult(clientEventId, IngestionStatus.DUPLICATE, outcome.transactionId(), null, null);
        }
        if (v.type() == TransactionType.CARD_PAYMENT && parsed.counterpartyLastFour() != null
                && account.getAccountType() != AccountType.CREDIT_CARD) {
            accountService.findActiveByLastFour(user.id(), parsed.counterpartyLastFour()).stream()
                    .filter(a -> a.getAccountType() == AccountType.CREDIT_CARD
                            && a.getCurrency().equals(account.getCurrency()))
                    .findFirst()
                    .ifPresent(card -> linkService.linkCardPayment(user, outcome.transactionId(), card.getId()));
        }
        event.complete(IngestionStatus.CREATED, null, outcome.transactionId());
        return new EventResult(clientEventId, IngestionStatus.CREATED, outcome.transactionId(),
                outcome.possibleDuplicateOf(), null);
    }

    Validated validate(CurrentUser user, ParsedSms parsed, Instant receivedAt) {
        BigDecimal amount = parseAmount(parsed.amount());
        if (amount == null) {
            return Validated.rejected("INVALID_AMOUNT");
        }
        Direction direction = parseEnum(Direction.class, parsed.direction());
        if (direction == null) {
            return Validated.rejected("INVALID_DIRECTION");
        }
        TransactionType type = parsed.transactionType() == null
                ? (direction == Direction.DEBIT ? TransactionType.EXPENSE : TransactionType.INCOME)
                : parseEnum(TransactionType.class, parsed.transactionType());
        if (type == null) {
            return Validated.rejected("INVALID_TRANSACTION_TYPE");
        }
        if (!type.allows(direction)) {
            return Validated.rejected("TYPE_DIRECTION_MISMATCH");
        }
        PaymentMethod method = Optional.ofNullable(parseEnum(PaymentMethod.class, parsed.paymentMethod()))
                .orElse(PaymentMethod.OTHER);
        Instant at = receivedAt;
        LocalDate date = parseDate(parsed.transactionDate());
        if (date != null && !date.equals(receivedAt.atZone(user.zone()).toLocalDate())) {
            at = date.atTime(LocalTime.NOON).atZone(user.zone()).toInstant();
        }
        if (at.isAfter(Instant.now().plus(FUTURE_TOLERANCE))) {
            return Validated.rejected("INVALID_DATE");
        }
        return new Validated(amount.setScale(2), direction, type, method, at, null);
    }

    private Optional<FinancialAccount> matchAccount(CurrentUser user, ParsedSms parsed) {
        String digits = parsed.lastFour();
        if (digits == null || !digits.matches("\\d{3,4}")) {
            return Optional.empty();
        }
        List<FinancialAccount> candidates = digits.length() == 4
                ? accountService.findActiveByLastFour(user.id(), digits)
                : accountService.findActiveByLastDigits(user.id(), digits);
        if (candidates.size() == 1) {
            return Optional.of(candidates.getFirst());
        }
        String institution = MerchantText.normalize(parsed.institution());
        if (candidates.size() > 1 && !institution.isEmpty()) {
            String key = institution.split(" ")[0];
            List<FinancialAccount> narrowed = candidates.stream()
                    .filter(a -> MerchantText.normalize(a.getInstitution() + " " + a.getAccountName()).contains(key))
                    .toList();
            if (narrowed.size() == 1) {
                return Optional.of(narrowed.getFirst());
            }
        }
        return Optional.empty();
    }

    private static BigDecimal parseAmount(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            BigDecimal amount = new BigDecimal(raw.strip());
            boolean valid = amount.signum() > 0 && amount.stripTrailingZeros().scale() <= 2
                    && amount.setScale(2, java.math.RoundingMode.UNNECESSARY).precision() <= 14;
            return valid ? amount : null;
        } catch (NumberFormatException | ArithmeticException e) {
            return null;
        }
    }

    private static <E extends Enum<E>> E parseEnum(Class<E> type, String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            return Enum.valueOf(type, raw.strip().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private static LocalDate parseDate(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            return LocalDate.parse(raw.strip());
        } catch (DateTimeParseException e) {
            return null;
        }
    }
}
