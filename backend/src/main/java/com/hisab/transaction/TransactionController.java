package com.hisab.transaction;

import com.hisab.common.web.PageResponse;
import com.hisab.transaction.TransactionDtos.CategorizeRequest;
import com.hisab.transaction.TransactionDtos.CreateTransactionRequest;
import com.hisab.transaction.TransactionDtos.ExcludeRequest;
import com.hisab.transaction.TransactionDtos.LinkRequest;
import com.hisab.transaction.TransactionDtos.LinkResponse;
import com.hisab.transaction.TransactionDtos.TransactionResponse;
import com.hisab.transaction.TransactionDtos.UpdateTransactionRequest;
import com.hisab.user.CurrentUser;
import jakarta.validation.Valid;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/transactions")
public class TransactionController {

    private final TransactionService transactionService;
    private final TransactionLinkService linkService;

    public TransactionController(TransactionService transactionService, TransactionLinkService linkService) {
        this.transactionService = transactionService;
        this.linkService = linkService;
    }

    @GetMapping
    public PageResponse<TransactionResponse> list(
            CurrentUser user,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) UUID accountId,
            @RequestParam(required = false) UUID upiAppId,
            @RequestParam(required = false) UUID merchantId,
            @RequestParam(required = false) UUID categoryId,
            @RequestParam(required = false) TransactionType type,
            @RequestParam(required = false) Direction direction,
            @RequestParam(required = false) String merchant,
            @RequestParam(required = false) String q,
            @RequestParam(required = false) Boolean pending,
            @RequestParam(required = false) Boolean excluded,
            @RequestParam(required = false) Boolean possibleDuplicate,
            @RequestParam(required = false) String sort,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return transactionService.list(user, new TransactionQuery(from, to, accountId, upiAppId, merchantId, categoryId, type, direction,
                merchant, q, pending, excluded, possibleDuplicate, sort, page, size));
    }

    @PostMapping
    public ResponseEntity<TransactionResponse> create(CurrentUser user,
                                                      @Valid @RequestBody CreateTransactionRequest request) {
        var result = transactionService.create(user, request);
        return result.toResponse(result.value(), "/api/v1/transactions/" + result.value().id());
    }

    @GetMapping("/{id}")
    public TransactionResponse get(CurrentUser user, @PathVariable UUID id) {
        return transactionService.get(user, id);
    }

    @PatchMapping("/{id}")
    public TransactionResponse update(CurrentUser user, @PathVariable UUID id,
                                      @Valid @RequestBody UpdateTransactionRequest request) {
        return transactionService.update(user, id, request);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(CurrentUser user, @PathVariable UUID id) {
        transactionService.delete(user, id);
    }

    @PostMapping("/{id}/categorize")
    public TransactionResponse categorize(CurrentUser user, @PathVariable UUID id,
                                          @Valid @RequestBody CategorizeRequest request) {
        return transactionService.categorize(user, id, request);
    }

    @PostMapping("/{id}/exclude")
    public TransactionResponse exclude(CurrentUser user, @PathVariable UUID id,
                                       @Valid @RequestBody ExcludeRequest request) {
        return transactionService.exclude(user, id, request.excluded());
    }

    /** {@code OTHER} deletes this transaction, so the response is {@code 204}; otherwise the kept transaction. */
    @PostMapping("/{id}/resolve-duplicate")
    public ResponseEntity<TransactionResponse> resolveDuplicate(
            CurrentUser user, @PathVariable UUID id,
            @Valid @RequestBody TransactionDtos.ResolveDuplicateRequest request) {
        TransactionResponse kept = transactionService.resolveDuplicate(user, id, request.keep());
        return kept == null ? ResponseEntity.noContent().build() : ResponseEntity.ok(kept);
    }

    @PostMapping("/{id}/link")
    @ResponseStatus(HttpStatus.CREATED)
    public LinkResponse link(CurrentUser user, @PathVariable UUID id, @Valid @RequestBody LinkRequest request) {
        return linkService.link(user, id, request);
    }

    @DeleteMapping("/{id}/link/{linkId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void unlink(CurrentUser user, @PathVariable UUID id, @PathVariable UUID linkId) {
        linkService.unlink(user, id, linkId);
    }
}
