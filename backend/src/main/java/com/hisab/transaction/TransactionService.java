package com.hisab.transaction;

import com.hisab.account.AccountService;
import com.hisab.account.FinancialAccount;
import com.hisab.category.Category;
import com.hisab.category.CategoryService;
import com.hisab.common.web.BadRequestException;
import com.hisab.common.web.ConflictException;
import com.hisab.common.web.CreateResult;
import com.hisab.common.web.NotFoundException;
import com.hisab.common.web.PageResponse;
import com.hisab.merchant.MerchantService;
import com.hisab.upi.UpiApp;
import com.hisab.upi.UpiAppService;
import com.hisab.transaction.TransactionDtos.CategorizeRequest;
import com.hisab.transaction.TransactionDtos.CategoryRef;
import com.hisab.transaction.TransactionDtos.CreateTransactionRequest;
import com.hisab.transaction.TransactionDtos.ImportOutcome;
import com.hisab.transaction.TransactionDtos.ImportedTransaction;
import com.hisab.transaction.TransactionDtos.Keep;
import com.hisab.transaction.TransactionDtos.LinkRef;
import com.hisab.transaction.TransactionDtos.TransactionResponse;
import com.hisab.transaction.TransactionDtos.UpdateTransactionRequest;
import com.hisab.user.CurrentUser;
import jakarta.persistence.criteria.Predicate;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TransactionService {

    static final int MAX_PAGE_SIZE = 100;
    private static final Duration FUTURE_TOLERANCE = Duration.ofDays(1);
    private static final Set<String> SORTABLE = Set.of("transactionAt", "amount");

    private final TransactionRepository transactions;
    private final TransactionLinkRepository links;
    private final AccountService accountService;
    private final CategoryService categoryService;
    private final MerchantService merchantService;
    private final DuplicateDetector duplicateDetector;
    private final UpiAppService upiAppService;

    public TransactionService(TransactionRepository transactions, TransactionLinkRepository links,
                              AccountService accountService, CategoryService categoryService,
                              MerchantService merchantService, DuplicateDetector duplicateDetector,
                              UpiAppService upiAppService) {
        this.transactions = transactions;
        this.links = links;
        this.accountService = accountService;
        this.categoryService = categoryService;
        this.merchantService = merchantService;
        this.duplicateDetector = duplicateDetector;
        this.upiAppService = upiAppService;
    }

    @Transactional
    public CreateResult<TransactionResponse> create(CurrentUser user, CreateTransactionRequest request) {
        if (request.id() != null) {
            Optional<Transaction> existing = transactions.findById(request.id());
            if (existing.isPresent()) {
                if (!existing.get().getUserId().equals(user.id())) {
                    throw new ConflictException("This id is already in use.");
                }
                return new CreateResult<>(toResponse(user, existing.get()), false);
            }
        }
        FinancialAccount account = requireActiveAccount(user.id(), request.accountId());
        requireDirectionFits(request.transactionType(), request.direction());

        Transaction t = new Transaction(request.id() != null ? request.id() : UUID.randomUUID(), user.id(),
                TransactionSource.MANUAL);
        t.setAccountId(account.getId());
        t.setCurrency(account.getCurrency());
        t.setAmount(request.amount().setScale(2));
        t.setDirection(request.direction());
        t.setTransactionType(request.transactionType());
        if (request.paymentMethod() != null) {
            t.setPaymentMethod(request.paymentMethod());
        }
        if (request.upiAppId() != null) {
            setUpiApp(user.id(), t, request.upiAppId(), request.paymentMethod() == null);
        }
        t.setDescription(blankToNull(request.description()));
        t.setTransactionAt(requireNotFuture(request.transactionAt()));
        t.setExternalTransactionId(blankToNull(request.externalTransactionId()));
        t.setPending(Boolean.TRUE.equals(request.isPending()));

        Optional<MerchantService.Match> match = applyMerchant(user, t, request.merchantName());
        if (request.categoryId() != null) {
            t.setCategoryId(requireFittingCategory(user.id(), request.categoryId(), t.getTransactionType()).getId());
        } else {
            match.flatMap(m -> categoryService.findOwned(user.id(), m.categoryId()))
                    .filter(c -> c.getCategoryType() == t.getTransactionType().categoryType())
                    .ifPresent(c -> t.setCategoryId(c.getId()));
        }
        requireUniqueReference(t);
        t.setFingerprint(Fingerprints.of(t, user.zone()));
        duplicateDetector.findPossibleDuplicate(t).ifPresent(t::setPossibleDuplicateOf);
        return new CreateResult<>(toResponse(user, transactions.saveAndFlush(t)), true);
    }

    /**
     * Creates a transaction from SMS ingestion or a statement. A repeated bank reference on the same account and
     * direction is reported as a duplicate instead of failing, so batch imports can continue.
     */
    @Transactional
    public ImportOutcome createImported(CurrentUser user, ImportedTransaction spec) {
        FinancialAccount account = accountService.requireActive(user.id(), spec.accountId());
        requireDirectionFits(spec.transactionType(), spec.direction());
        String reference = blankToNull(spec.externalTransactionId());
        if (reference != null) {
            Optional<Transaction> existing = transactions.findFirstByAccountIdAndDirectionAndExternalTransactionId(
                    account.getId(), spec.direction(), reference);
            if (existing.isPresent()) {
                return new ImportOutcome(existing.get().getId(), true, null);
            }
        }
        Transaction t = new Transaction(UUID.randomUUID(), user.id(), spec.source());
        t.setAccountId(account.getId());
        t.setCurrency(account.getCurrency());
        t.setAmount(spec.amount().setScale(2));
        t.setDirection(spec.direction());
        t.setTransactionType(spec.transactionType());
        t.setPaymentMethod(spec.paymentMethod() == null ? PaymentMethod.OTHER : spec.paymentMethod());
        t.setDescription(blankToNull(spec.description()));
        t.setTransactionAt(spec.transactionAt());
        t.setExternalTransactionId(reference);
        t.setIngestionEventId(spec.ingestionEventId());
        t.setStatementImportId(spec.statementImportId());
        applyMerchant(user, t, spec.merchantName())
                .flatMap(m -> categoryService.findOwned(user.id(), m.categoryId()))
                .filter(c -> c.getCategoryType() == t.getTransactionType().categoryType())
                .ifPresent(c -> t.setCategoryId(c.getId()));
        t.setFingerprint(Fingerprints.of(t, user.zone()));
        duplicateDetector.findPossibleDuplicate(t).ifPresent(t::setPossibleDuplicateOf);
        transactions.saveAndFlush(t);
        return new ImportOutcome(t.getId(), false, t.getPossibleDuplicateOf());
    }

    /**
     * An existing transaction a statement row most likely repeats: same reference and direction, otherwise same
     * amount and direction within a day. {@code claimed} holds transactions already matched to earlier rows.
     */
    @Transactional(readOnly = true)
    public Optional<UUID> findStatementDuplicate(CurrentUser user, UUID accountId, Direction direction,
                                                 java.math.BigDecimal amount, String reference,
                                                 java.time.LocalDate date, Set<UUID> claimed) {
        if (reference != null) {
            Optional<UUID> byReference = transactions
                    .findFirstByAccountIdAndDirectionAndExternalTransactionId(accountId, direction, reference)
                    .map(Transaction::getId)
                    .filter(id -> !claimed.contains(id));
            if (byReference.isPresent()) {
                return byReference;
            }
        }
        Instant from = date.minusDays(1).atStartOfDay(user.zone()).toInstant();
        Instant to = date.plusDays(2).atStartOfDay(user.zone()).toInstant();
        return transactions.findSimilar(user.id(), accountId, amount.setScale(2), direction, from, to,
                        new UUID(0, 0)).stream()
                .map(Transaction::getId)
                .filter(id -> !claimed.contains(id))
                .findFirst();
    }

    @Transactional
    public TransactionResponse resolveDuplicate(CurrentUser user, UUID id, Keep keep) {
        Transaction t = requireOwned(user.id(), id);
        if (t.getPossibleDuplicateOf() == null) {
            throw new ConflictException("This transaction is not flagged as a possible duplicate.");
        }
        switch (keep) {
            case BOTH -> t.setPossibleDuplicateOf(null);
            case THIS -> {
                transactions.findByIdAndUserId(t.getPossibleDuplicateOf(), user.id()).ifPresent(transactions::delete);
                t.setPossibleDuplicateOf(null);
            }
            case OTHER -> {
                transactions.delete(t);
                transactions.flush();
                return null;
            }
        }
        transactions.flush();
        return toResponse(user, t);
    }

    @Transactional(readOnly = true)
    public TransactionResponse get(CurrentUser user, UUID id) {
        return toResponse(user, requireOwned(user.id(), id));
    }

    @Transactional(readOnly = true)
    public PageResponse<TransactionResponse> list(CurrentUser user, TransactionQuery query) {
        if (query.page() < 0) {
            throw new BadRequestException("page must be 0 or greater.");
        }
        if (query.size() < 1) {
            throw new BadRequestException("size must be at least 1.");
        }
        if (query.from() != null && query.to() != null && query.from().isAfter(query.to())) {
            throw new BadRequestException("from must not be after to.");
        }
        PageRequest pageRequest = PageRequest.of(query.page(), Math.min(query.size(), MAX_PAGE_SIZE),
                parseSort(query.sort()));
        Page<Transaction> page = transactions.findAll(specification(user, query), pageRequest);
        return PageResponse.of(page, content -> toResponses(user, content));
    }

    @Transactional
    public TransactionResponse update(CurrentUser user, UUID id, UpdateTransactionRequest request) {
        Transaction t = requireOwned(user.id(), id);
        boolean structuralChange =
                (request.accountId() != null && !request.accountId().equals(t.getAccountId()))
                        || (request.amount() != null && request.amount().compareTo(t.getAmount()) != 0)
                        || (request.direction() != null && request.direction() != t.getDirection())
                        || (request.transactionType() != null && request.transactionType() != t.getTransactionType());
        if (structuralChange && links.isLinked(t.getId())) {
            throw new ConflictException(
                    "Unlink this transaction before changing its account, amount, direction or type.");
        }
        TransactionType previousType = t.getTransactionType();

        if (request.accountId() != null && !request.accountId().equals(t.getAccountId())) {
            FinancialAccount account = requireActiveAccount(user.id(), request.accountId());
            t.setAccountId(account.getId());
            t.setCurrency(account.getCurrency());
        }
        if (request.amount() != null) {
            t.setAmount(request.amount().setScale(2));
        }
        if (request.direction() != null) {
            t.setDirection(request.direction());
        }
        if (request.transactionType() != null) {
            t.setTransactionType(request.transactionType());
        }
        requireDirectionFits(t.getTransactionType(), t.getDirection());
        if (request.paymentMethod() != null) {
            t.setPaymentMethod(request.paymentMethod());
        }
        if (request.upiAppId() != null && !request.upiAppId().isEmpty()) {
            setUpiApp(user.id(), t, parseUpiAppId(request.upiAppId()), request.paymentMethod() == null);
        } else if (request.upiAppId() != null || t.getPaymentMethod() != PaymentMethod.UPI) {
            t.setUpiAppId(null);
        }
        if (request.merchantName() != null) {
            applyMerchant(user, t, request.merchantName());
        }
        if (request.description() != null) {
            t.setDescription(blankToNull(request.description()));
        }
        if (request.transactionAt() != null) {
            t.setTransactionAt(requireNotFuture(request.transactionAt()));
        }
        if (request.externalTransactionId() != null) {
            t.setExternalTransactionId(blankToNull(request.externalTransactionId()));
        }
        if (request.isPending() != null) {
            t.setPending(request.isPending());
        }
        if (request.categoryId() != null) {
            t.setCategoryId(requireFittingCategory(user.id(), request.categoryId(), t.getTransactionType()).getId());
        } else if (t.getTransactionType() != previousType && t.getCategoryId() != null) {
            categoryService.findOwned(user.id(), t.getCategoryId())
                    .filter(c -> c.getCategoryType() != t.getTransactionType().categoryType())
                    .ifPresent(c -> {
                        throw new BadRequestException("Category '" + c.getName() + "' does not fit a "
                                + t.getTransactionType() + " transaction. Send a fitting categoryId too.");
                    });
        }
        requireUniqueReference(t);
        t.setFingerprint(Fingerprints.of(t, user.zone()));
        transactions.flush();
        return toResponse(user, t);
    }

    @Transactional
    public void delete(CurrentUser user, UUID id) {
        transactions.delete(requireOwned(user.id(), id));
    }

    @Transactional
    public TransactionResponse categorize(CurrentUser user, UUID id, CategorizeRequest request) {
        Transaction t = requireOwned(user.id(), id);
        if (request.categoryId() == null) {
            t.setCategoryId(null);
        } else {
            Category category = requireFittingCategory(user.id(), request.categoryId(), t.getTransactionType());
            t.setCategoryId(category.getId());
            if (Boolean.TRUE.equals(request.rememberForMerchant()) && t.getMerchantName() != null) {
                t.setMerchantId(merchantService.remember(user.id(), t.getMerchantName(), category.getId()));
            }
        }
        transactions.flush();
        return toResponse(user, t);
    }

    @Transactional
    public TransactionResponse exclude(CurrentUser user, UUID id, boolean excluded) {
        Transaction t = requireOwned(user.id(), id);
        t.setExcluded(excluded);
        transactions.flush();
        return toResponse(user, t);
    }

    Transaction requireOwned(UUID userId, UUID id) {
        return transactions.findByIdAndUserId(id, userId)
                .orElseThrow(() -> new NotFoundException("Transaction not found."));
    }

    private Optional<MerchantService.Match> applyMerchant(CurrentUser user, Transaction t, String merchantName) {
        String name = blankToNull(merchantName);
        t.setMerchantName(name);
        Optional<MerchantService.Match> match = name == null
                ? Optional.empty()
                : merchantService.resolve(user.id(), name);
        t.setMerchantId(match.map(MerchantService.Match::merchantId).orElse(null));
        return match;
    }

    /** Tags the UPI app used. Implies UPI when no payment method was sent; any other method is rejected. */
    private void setUpiApp(UUID userId, Transaction t, UUID upiAppId, boolean inferMethod) {
        UpiApp app = upiAppService.requireOwned(userId, upiAppId);
        if (inferMethod) {
            t.setPaymentMethod(PaymentMethod.UPI);
        } else if (t.getPaymentMethod() != PaymentMethod.UPI) {
            throw new BadRequestException("A UPI app can only be set when paymentMethod is UPI.");
        }
        t.setUpiAppId(app.getId());
    }

    private static UUID parseUpiAppId(String id) {
        try {
            return UUID.fromString(id);
        } catch (IllegalArgumentException e) {
            throw new BadRequestException("upiAppId must be a UPI app id.");
        }
    }

    private FinancialAccount requireActiveAccount(UUID userId, UUID accountId) {
        return accountService.requireActive(userId, accountId);
    }

    private Category requireFittingCategory(UUID userId, UUID categoryId, TransactionType type) {
        Category category = categoryService.requireOwned(userId, categoryId);
        if (category.getCategoryType() != type.categoryType()) {
            throw new BadRequestException("Category '" + category.getName() + "' is a "
                    + category.getCategoryType() + " category and does not fit a " + type + " transaction.");
        }
        return category;
    }

    private static void requireDirectionFits(TransactionType type, Direction direction) {
        if (!type.allows(direction)) {
            throw new BadRequestException("A " + type + " transaction must be a " + type.requiredDirection() + ".");
        }
    }

    private static Instant requireNotFuture(OffsetDateTime transactionAt) {
        Instant instant = transactionAt.toInstant();
        if (instant.isAfter(Instant.now().plus(FUTURE_TOLERANCE))) {
            throw new BadRequestException("transactionAt cannot be more than a day in the future.");
        }
        return instant;
    }

    private void requireUniqueReference(Transaction t) {
        if (t.getExternalTransactionId() != null
                && transactions.existsByAccountIdAndDirectionAndExternalTransactionIdAndIdNot(
                t.getAccountId(), t.getDirection(), t.getExternalTransactionId(), t.getId())) {
            throw new ConflictException("A transaction with this reference already exists on this account.");
        }
    }

    private static Specification<Transaction> specification(CurrentUser user, TransactionQuery q) {
        return (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            predicates.add(cb.equal(root.get("userId"), user.id()));
            if (q.from() != null) {
                predicates.add(cb.greaterThanOrEqualTo(root.<Instant>get("transactionAt"),
                        q.from().atStartOfDay(user.zone()).toInstant()));
            }
            if (q.to() != null) {
                predicates.add(cb.lessThan(root.<Instant>get("transactionAt"),
                        q.to().plusDays(1).atStartOfDay(user.zone()).toInstant()));
            }
            if (q.accountId() != null) {
                predicates.add(cb.equal(root.get("accountId"), q.accountId()));
            }
            if (q.upiAppId() != null) {
                predicates.add(cb.equal(root.get("upiAppId"), q.upiAppId()));
            }
            if (q.merchantId() != null) {
                predicates.add(cb.equal(root.get("merchantId"), q.merchantId()));
            }
            if (q.categoryId() != null) {
                predicates.add(cb.equal(root.get("categoryId"), q.categoryId()));
            }
            if (q.type() != null) {
                predicates.add(cb.equal(root.get("transactionType"), q.type()));
            }
            if (q.direction() != null) {
                predicates.add(cb.equal(root.get("direction"), q.direction()));
            }
            if (q.pending() != null) {
                predicates.add(cb.equal(root.get("pending"), q.pending()));
            }
            if (q.excluded() != null) {
                predicates.add(cb.equal(root.get("excluded"), q.excluded()));
            }
            if (q.possibleDuplicate() != null) {
                predicates.add(q.possibleDuplicate()
                        ? cb.isNotNull(root.get("possibleDuplicateOf"))
                        : cb.isNull(root.get("possibleDuplicateOf")));
            }
            if (q.merchant() != null && !q.merchant().isBlank()) {
                predicates.add(cb.like(cb.lower(root.<String>get("merchantName")), containsPattern(q.merchant()),
                        '\\'));
            }
            if (q.q() != null && !q.q().isBlank()) {
                String pattern = containsPattern(q.q());
                predicates.add(cb.or(
                        cb.like(cb.lower(root.<String>get("merchantName")), pattern, '\\'),
                        cb.like(cb.lower(root.<String>get("description")), pattern, '\\')));
            }
            return cb.and(predicates.toArray(Predicate[]::new));
        };
    }

    private static String containsPattern(String text) {
        String escaped = text.strip().toLowerCase(Locale.ROOT)
                .replace("\\", "\\\\")
                .replace("%", "\\%")
                .replace("_", "\\_");
        return "%" + escaped + "%";
    }

    static Sort parseSort(String sort) {
        String field = "transactionAt";
        Sort.Direction direction = Sort.Direction.DESC;
        if (sort != null && !sort.isBlank()) {
            String[] parts = sort.split(",", -1);
            field = parts[0].strip();
            if (!SORTABLE.contains(field) || parts.length > 2) {
                throw new BadRequestException("sort must be transactionAt or amount, optionally followed by ,asc or ,desc.");
            }
            if (parts.length == 2) {
                direction = Sort.Direction.fromOptionalString(parts[1].strip())
                        .orElseThrow(() -> new BadRequestException("sort direction must be asc or desc."));
            }
        }
        return Sort.by(direction, field).and(Sort.by(Sort.Direction.DESC, "createdAt")).and(Sort.by("id"));
    }

    TransactionResponse toResponse(CurrentUser user, Transaction t) {
        return toResponses(user, List.of(t)).getFirst();
    }

    private List<TransactionResponse> toResponses(CurrentUser user, List<Transaction> items) {
        if (items.isEmpty()) {
            return List.of();
        }
        Map<UUID, FinancialAccount> accounts = accountService.allForUser(user.id());
        Map<UUID, Category> categories = categoryService.allForUser(user.id());
        Map<UUID, UpiApp> upiApps = upiAppService.allForUser(user.id());
        List<UUID> ids = items.stream().map(Transaction::getId).toList();
        Map<UUID, List<LinkRef>> linksById = new HashMap<>();
        for (TransactionLink link : links.findTouching(ids)) {
            linksById.computeIfAbsent(link.getFromTransactionId(), k -> new ArrayList<>())
                    .add(new LinkRef(link.getId(), link.getLinkType(), link.getToTransactionId(), "FROM"));
            linksById.computeIfAbsent(link.getToTransactionId(), k -> new ArrayList<>())
                    .add(new LinkRef(link.getId(), link.getLinkType(), link.getFromTransactionId(), "TO"));
        }
        return items.stream().map(t -> {
            FinancialAccount account = accounts.get(t.getAccountId());
            Category category = t.getCategoryId() == null ? null : categories.get(t.getCategoryId());
            UpiApp upiApp = t.getUpiAppId() == null ? null : upiApps.get(t.getUpiAppId());
            return new TransactionResponse(
                    t.getId(),
                    t.getAccountId(),
                    account == null ? null : account.getAccountName(),
                    t.getAmount(),
                    t.getCurrency(),
                    t.getDirection(),
                    t.getTransactionType(),
                    t.getPaymentMethod(),
                    t.getUpiAppId(),
                    upiApp == null ? null : upiApp.getDisplayName(),
                    t.getMerchantName(),
                    t.getMerchantId(),
                    category == null ? null : new CategoryRef(category.getId(), category.getName()),
                    t.getDescription(),
                    t.getTransactionAt().atZone(user.zone()).toOffsetDateTime(),
                    t.getSource(),
                    t.getExternalTransactionId(),
                    t.isPending(),
                    t.isExcluded(),
                    t.getPossibleDuplicateOf(),
                    linksById.getOrDefault(t.getId(), List.of()),
                    t.getCreatedAt(),
                    t.getUpdatedAt());
        }).collect(Collectors.toList());
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }
}
