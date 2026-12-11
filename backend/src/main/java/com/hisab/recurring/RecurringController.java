package com.hisab.recurring;

import com.hisab.recurring.RecurringDtos.CreateRecurringRequest;
import com.hisab.recurring.RecurringDtos.RecurringResponse;
import com.hisab.recurring.RecurringDtos.Suggestion;
import com.hisab.recurring.RecurringDtos.UpdateRecurringRequest;
import com.hisab.user.CurrentUser;
import jakarta.validation.Valid;
import java.net.URI;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/recurring")
public class RecurringController {

    private final RecurringService recurringService;

    public RecurringController(RecurringService recurringService) {
        this.recurringService = recurringService;
    }

    @GetMapping
    public List<RecurringResponse> list(CurrentUser user) {
        return recurringService.list(user);
    }

    @PostMapping
    public ResponseEntity<RecurringResponse> create(CurrentUser user,
                                                    @Valid @RequestBody CreateRecurringRequest request) {
        RecurringResponse created = recurringService.create(user, request);
        return ResponseEntity.created(URI.create("/api/v1/recurring/" + created.id())).body(created);
    }

    @PatchMapping("/{id}")
    public RecurringResponse update(CurrentUser user, @PathVariable UUID id,
                                    @Valid @RequestBody UpdateRecurringRequest request) {
        return recurringService.update(user, id, request);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(CurrentUser user, @PathVariable UUID id) {
        recurringService.delete(user, id);
    }

    @PostMapping("/{id}/mark-paid")
    public RecurringResponse markPaid(CurrentUser user, @PathVariable UUID id) {
        return recurringService.markPaid(user, id);
    }

    @GetMapping("/suggestions")
    public List<Suggestion> suggestions(CurrentUser user) {
        return recurringService.suggestions(user);
    }
}
