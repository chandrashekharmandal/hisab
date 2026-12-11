package com.hisab.ingestion;

import com.hisab.common.web.BadRequestException;
import com.hisab.common.web.ConflictException;
import com.hisab.common.web.NotFoundException;
import com.hisab.ingestion.IngestionDtos.SyncOperation;
import com.hisab.ingestion.IngestionDtos.SyncRequest;
import com.hisab.ingestion.IngestionDtos.SyncResponse;
import com.hisab.ingestion.IngestionDtos.SyncResult;
import com.hisab.transaction.TransactionDtos.CategorizeRequest;
import com.hisab.transaction.TransactionDtos.CreateTransactionRequest;
import com.hisab.transaction.TransactionDtos.ExcludeRequest;
import com.hisab.transaction.TransactionDtos.UpdateTransactionRequest;
import com.hisab.transaction.TransactionService;
import com.hisab.user.CurrentUser;
import jakarta.validation.ConstraintViolation;
import jakarta.validation.Validator;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Replays changes the app made while offline. Not transactional itself: each operation runs in the service's own
 * transaction, so a failing operation is reported and the rest still apply.
 */
@Service
public class OutboxSyncService {

    private static final Logger log = LoggerFactory.getLogger(OutboxSyncService.class);

    private final TransactionService transactionService;
    private final JsonMapper json;
    private final Validator validator;

    public OutboxSyncService(TransactionService transactionService, JsonMapper json, Validator validator) {
        this.transactionService = transactionService;
        this.json = json;
        this.validator = validator;
    }

    public SyncResponse apply(CurrentUser user, SyncRequest request) {
        return new SyncResponse(request.operations().stream().map(op -> applyOne(user, op)).toList());
    }

    private SyncResult applyOne(CurrentUser user, SyncOperation op) {
        try {
            return switch (op.type()) {
                case CREATE_TRANSACTION -> {
                    var result = transactionService.create(user, read(op.payload(), CreateTransactionRequest.class));
                    yield applied(op, result.created() ? 201 : 200, result.value().id());
                }
                case UPDATE_TRANSACTION -> applied(op, 200, transactionService.update(user, requireId(op),
                        read(op.payload(), UpdateTransactionRequest.class)).id());
                case DELETE_TRANSACTION -> {
                    try {
                        transactionService.delete(user, requireId(op));
                    } catch (NotFoundException alreadyGone) {
                        // The goal state (no such transaction) already holds.
                    }
                    yield applied(op, 204, op.transactionId());
                }
                case CATEGORIZE -> applied(op, 200, transactionService.categorize(user, requireId(op),
                        read(op.payload(), CategorizeRequest.class)).id());
                case EXCLUDE -> applied(op, 200, transactionService.exclude(user, requireId(op),
                        read(op.payload(), ExcludeRequest.class).excluded()).id());
            };
        } catch (NotFoundException e) {
            return failed(op, 404, e.getMessage());
        } catch (BadRequestException e) {
            return failed(op, 400, e.getMessage());
        } catch (JacksonException e) {
            return failed(op, 400, "payload is not valid for " + op.type() + ".");
        } catch (ConflictException e) {
            return failed(op, 409, e.getMessage());
        } catch (DataIntegrityViolationException e) {
            return failed(op, 409, "The operation conflicts with existing data.");
        } catch (RuntimeException e) {
            log.error("Outbox operation failed", e);
            return failed(op, 500, "An unexpected error occurred.");
        }
    }

    private <T> T read(JsonNode payload, Class<T> type) {
        if (payload == null || payload.isNull()) {
            throw new BadRequestException("payload is required.");
        }
        T value = json.treeToValue(payload, type);
        Set<ConstraintViolation<T>> violations = validator.validate(value);
        if (!violations.isEmpty()) {
            throw new BadRequestException(violations.stream()
                    .map(v -> v.getPropertyPath() + " " + v.getMessage())
                    .sorted()
                    .collect(Collectors.joining("; ")));
        }
        return value;
    }

    private static UUID requireId(SyncOperation op) {
        if (op.transactionId() == null) {
            throw new BadRequestException("transactionId is required for " + op.type() + ".");
        }
        return op.transactionId();
    }

    private static SyncResult applied(SyncOperation op, int httpStatus, UUID transactionId) {
        return new SyncResult(op.opId(), "APPLIED", httpStatus, null, transactionId);
    }

    private static SyncResult failed(SyncOperation op, int httpStatus, String detail) {
        return new SyncResult(op.opId(), "FAILED", httpStatus, detail, op.transactionId());
    }
}
