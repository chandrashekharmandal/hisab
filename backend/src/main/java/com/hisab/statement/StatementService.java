package com.hisab.statement;

import com.hisab.account.AccountService;
import com.hisab.account.FinancialAccount;
import com.hisab.common.web.ConflictException;
import com.hisab.common.web.CreateResult;
import com.hisab.common.web.NotFoundException;
import com.hisab.statement.StatementDtos.ImportResponse;
import com.hisab.statement.StatementDtos.PreviewResponse;
import com.hisab.statement.StatementDtos.RowResponse;
import com.hisab.statement.StatementDtos.RowSelection;
import com.hisab.statement.StatementParserClient.ParseResponse;
import com.hisab.statement.StatementParserClient.ParsedRow;
import com.hisab.transaction.Direction;
import com.hisab.transaction.PaymentMethod;
import com.hisab.transaction.TransactionDtos.ImportOutcome;
import com.hisab.transaction.TransactionDtos.ImportedTransaction;
import com.hisab.transaction.TransactionService;
import com.hisab.transaction.TransactionSource;
import com.hisab.user.CurrentUser;
import java.io.IOException;
import java.math.BigDecimal;
import java.nio.file.Path;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

/**
 * Statement imports. Parsing happens outside any database transaction (it can take seconds); the parsed rows are
 * then stored together. The file is never written anywhere — only its hash is kept to stop re-imports.
 */
@Service
public class StatementService {

    private final StatementImportRepository imports;
    private final StatementImportRowRepository rows;
    private final StatementParserClient parser;
    private final AccountService accountService;
    private final TransactionService transactionService;
    private final TransactionTemplate transaction;

    public StatementService(StatementImportRepository imports, StatementImportRowRepository rows,
                            StatementParserClient parser, AccountService accountService,
                            TransactionService transactionService, PlatformTransactionManager transactionManager) {
        this.imports = imports;
        this.rows = rows;
        this.parser = parser;
        this.accountService = accountService;
        this.transactionService = transactionService;
        this.transaction = new TransactionTemplate(transactionManager);
    }

    public CreateResult<ImportResponse> upload(CurrentUser user, UUID accountId, MultipartFile file, String password) {
        FinancialAccount account = accountService.requireActive(user.id(), accountId);
        String fileName = safeFileName(file.getOriginalFilename());
        FileType fileType = FileType.fromFileName(fileName).orElseThrow(() -> new StatementRejectedException(
                "UNSUPPORTED_FORMAT", "Only PDF, CSV and XLSX statements are supported."));
        byte[] content = read(file);
        if (content.length == 0) {
            throw new StatementRejectedException("CORRUPT_FILE", "The file is empty.");
        }
        String sha256 = sha256(content);
        Optional<StatementImport> existing = imports.findByUserIdAndFileSha256(user.id(), sha256);
        if (existing.isPresent()) {
            return new CreateResult<>(summary(existing.get()), false);
        }

        ParseResponse parsed = parser.parse(content, fileName,
                password == null || password.isEmpty() ? null : password);
        List<ValidRow> valid = validRows(parsed);
        if (valid.isEmpty()) {
            throw new StatementRejectedException("NO_TRANSACTIONS_FOUND", "No transactions were found in the file.");
        }
        StatementImport saved = transaction.execute(status -> store(user, account, fileName, fileType, sha256,
                parsed.detectedFormat(), valid));
        return new CreateResult<>(summary(saved), true);
    }

    @Transactional(readOnly = true)
    public List<ImportResponse> list(CurrentUser user) {
        return imports.findByUserIdOrderByCreatedAtDesc(user.id()).stream().map(this::summary).toList();
    }

    @Transactional(readOnly = true)
    public ImportResponse get(CurrentUser user, UUID id) {
        return summary(requireOwned(user, id));
    }

    @Transactional(readOnly = true)
    public PreviewResponse preview(CurrentUser user, UUID id) {
        StatementImport statementImport = requireOwned(user, id);
        return new PreviewResponse(summary(statementImport),
                rows.findByImportIdOrderByRowNumber(id).stream().map(RowResponse::from).toList());
    }

    @Transactional
    public PreviewResponse select(CurrentUser user, UUID id, List<RowSelection> selections) {
        StatementImport statementImport = requireParsed(user, id);
        Map<UUID, StatementImportRow> byId = rows.findByImportIdOrderByRowNumber(id).stream()
                .collect(Collectors.toMap(StatementImportRow::getId, Function.identity()));
        for (RowSelection selection : selections) {
            StatementImportRow row = byId.get(selection.rowId());
            if (row == null) {
                throw new NotFoundException("Row not found in this import.");
            }
            row.setSelected(selection.selected());
        }
        rows.flush();
        return preview(user, statementImport.getId());
    }

    /** All selected rows become transactions, or none do. */
    @Transactional
    public ImportResponse confirm(CurrentUser user, UUID id) {
        StatementImport statementImport = requireParsed(user, id);
        int imported = 0;
        for (StatementImportRow row : rows.findByImportIdOrderByRowNumber(id)) {
            if (!row.isSelected()) {
                continue;
            }
            PaymentMethod method = StatementText.paymentMethod(row.getDescription());
            ImportOutcome outcome = transactionService.createImported(user, new ImportedTransaction(
                    statementImport.getAccountId(), row.getAmount(), row.getDirection(),
                    StatementText.transactionType(row.getDirection(), method), method,
                    StatementText.merchant(row.getDescription()), row.getDescription(),
                    row.getTransactionDate().atTime(LocalTime.NOON).atZone(user.zone()).toInstant(),
                    row.getReference(), TransactionSource.STATEMENT, null, statementImport.getId()));
            if (!outcome.duplicate()) {
                imported++;
            }
        }
        statementImport.confirm(imported);
        imports.flush();
        return summary(statementImport);
    }

    @Transactional
    public void delete(CurrentUser user, UUID id) {
        imports.delete(requireOwned(user, id));
    }

    private StatementImport store(CurrentUser user, FinancialAccount account, String fileName, FileType fileType,
                                  String sha256, String detectedFormat, List<ValidRow> valid) {
        LocalDate start = valid.stream().map(ValidRow::date).min(Comparator.naturalOrder()).orElse(null);
        LocalDate end = valid.stream().map(ValidRow::date).max(Comparator.naturalOrder()).orElse(null);
        StatementImport statementImport = imports.saveAndFlush(new StatementImport(user.id(), account.getId(),
                fileName, fileType, sha256, truncate(detectedFormat, 30), start, end));
        Set<UUID> claimed = new HashSet<>();
        List<StatementImportRow> toSave = new ArrayList<>();
        int rowNumber = 1;
        for (ValidRow row : valid) {
            UUID duplicateOf = transactionService.findStatementDuplicate(user, account.getId(), row.direction(),
                    row.amount(), row.reference(), row.date(), claimed).orElse(null);
            if (duplicateOf != null) {
                claimed.add(duplicateOf);
            }
            toSave.add(new StatementImportRow(statementImport.getId(), rowNumber++, row.date(), row.amount(),
                    row.direction(), row.description(), row.reference(), row.balance(), duplicateOf));
        }
        rows.saveAll(toSave);
        return statementImport;
    }

    private record ValidRow(LocalDate date, BigDecimal amount, Direction direction, String description,
                            String reference, BigDecimal balance) {
    }

    /** The parser is trusted to follow the contract but its rows are still checked before they are stored. */
    private static List<ValidRow> validRows(ParseResponse parsed) {
        if (parsed == null || parsed.rows() == null) {
            return List.of();
        }
        List<ValidRow> valid = new ArrayList<>();
        for (ParsedRow row : parsed.rows()) {
            BigDecimal amount = money(row.amount());
            Direction direction = "DEBIT".equals(row.direction()) ? Direction.DEBIT
                    : "CREDIT".equals(row.direction()) ? Direction.CREDIT : null;
            if (row.transactionDate() == null || amount == null || amount.signum() <= 0 || direction == null) {
                continue;
            }
            valid.add(new ValidRow(row.transactionDate(), amount, direction, truncate(row.description(), 2000),
                    truncate(blankToNull(row.reference()), 255), money(row.runningBalance())));
        }
        return valid;
    }

    private static BigDecimal money(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            BigDecimal value = new BigDecimal(raw.strip());
            return value.stripTrailingZeros().scale() > 2 || value.abs().compareTo(new BigDecimal("1e12")) >= 0
                    ? null
                    : value.setScale(2, java.math.RoundingMode.UNNECESSARY);
        } catch (NumberFormatException | ArithmeticException e) {
            return null;
        }
    }

    private StatementImport requireOwned(CurrentUser user, UUID id) {
        return imports.findByIdAndUserId(id, user.id())
                .orElseThrow(() -> new NotFoundException("Statement import not found."));
    }

    private StatementImport requireParsed(CurrentUser user, UUID id) {
        StatementImport statementImport = requireOwned(user, id);
        if (statementImport.getStatus() != StatementImport.Status.PARSED) {
            throw new ConflictException("This import has already been confirmed.");
        }
        return statementImport;
    }

    private ImportResponse summary(StatementImport s) {
        List<StatementImportRow> all = rows.findByImportIdOrderByRowNumber(s.getId());
        return new ImportResponse(s.getId(), s.getAccountId(), s.getFileName(), s.getFileType(), s.getStatus().name(),
                s.getDetectedFormat(), s.getPeriodStart(), s.getPeriodEnd(), all.size(),
                (int) all.stream().filter(r -> r.getDuplicateOf() != null).count(),
                (int) all.stream().filter(StatementImportRow::isSelected).count(),
                s.getImportedCount(), s.getCreatedAt());
    }

    private static byte[] read(MultipartFile file) {
        try {
            return file.getBytes();
        } catch (IOException e) {
            throw new StatementRejectedException("CORRUPT_FILE", "The file could not be read.");
        }
    }

    private static String safeFileName(String original) {
        String name = original == null ? "" : Path.of(original.replace('\\', '/')).getFileName().toString();
        name = name.replaceAll("[\\p{Cntrl}]", "").strip();
        if (name.isEmpty()) {
            throw new StatementRejectedException("UNSUPPORTED_FORMAT", "The file has no name.");
        }
        return truncate(name, 255);
    }

    private static String sha256(byte[] content) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(content));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private static String truncate(String value, int max) {
        return value == null || value.length() <= max ? value : value.substring(0, max);
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }
}
