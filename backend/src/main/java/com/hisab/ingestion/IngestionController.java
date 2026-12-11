package com.hisab.ingestion;

import com.hisab.ingestion.IngestionDtos.AssignRequest;
import com.hisab.ingestion.IngestionDtos.IngestEventsRequest;
import com.hisab.ingestion.IngestionDtos.IngestEventsResponse;
import com.hisab.ingestion.IngestionDtos.RulesResponse;
import com.hisab.ingestion.IngestionDtos.StatusResponse;
import com.hisab.ingestion.IngestionDtos.SyncRequest;
import com.hisab.ingestion.IngestionDtos.SyncResponse;
import com.hisab.transaction.TransactionDtos.TransactionResponse;
import com.hisab.user.CurrentUser;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/ingestion")
public class IngestionController {

    private final IngestionService ingestionService;
    private final OutboxSyncService syncService;

    public IngestionController(IngestionService ingestionService, OutboxSyncService syncService) {
        this.ingestionService = ingestionService;
        this.syncService = syncService;
    }

    @PostMapping("/events")
    public IngestEventsResponse events(CurrentUser user, @Valid @RequestBody IngestEventsRequest request) {
        return ingestionService.ingest(user, request);
    }

    @PostMapping("/sync")
    public SyncResponse sync(CurrentUser user, @Valid @RequestBody SyncRequest request) {
        return syncService.apply(user, request);
    }

    @GetMapping("/status")
    public StatusResponse status(CurrentUser user) {
        return ingestionService.status(user);
    }

    @PostMapping("/events/{id}/assign")
    public TransactionResponse assign(CurrentUser user, @PathVariable UUID id,
                                      @Valid @RequestBody AssignRequest request) {
        return ingestionService.assign(user, id, request.accountId());
    }

    @GetMapping("/rules")
    public RulesResponse rules(CurrentUser user) {
        return ingestionService.rules();
    }
}
