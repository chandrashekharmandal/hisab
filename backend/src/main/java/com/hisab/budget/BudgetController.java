package com.hisab.budget;

import com.hisab.budget.BudgetDtos.BudgetResponse;
import com.hisab.budget.BudgetDtos.CopyBudgetsRequest;
import com.hisab.budget.BudgetDtos.CreateBudgetRequest;
import com.hisab.budget.BudgetDtos.UpdateBudgetRequest;
import com.hisab.user.CurrentUser;
import jakarta.validation.Valid;
import java.net.URI;
import java.time.YearMonth;
import java.util.List;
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
@RequestMapping("/api/v1/budgets")
public class BudgetController {

    private final BudgetService budgetService;

    public BudgetController(BudgetService budgetService) {
        this.budgetService = budgetService;
    }

    @GetMapping
    public List<BudgetResponse> list(CurrentUser user,
                                     @RequestParam(required = false) @DateTimeFormat(pattern = "yyyy-MM") YearMonth month) {
        return budgetService.list(user, month != null ? month : YearMonth.now(user.zone()));
    }

    @PostMapping
    public ResponseEntity<BudgetResponse> create(CurrentUser user, @Valid @RequestBody CreateBudgetRequest request) {
        BudgetResponse created = budgetService.create(user, request);
        return ResponseEntity.created(URI.create("/api/v1/budgets/" + created.id())).body(created);
    }

    @PatchMapping("/{id}")
    public BudgetResponse update(CurrentUser user, @PathVariable UUID id,
                                 @Valid @RequestBody UpdateBudgetRequest request) {
        return budgetService.update(user, id, request.amount());
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(CurrentUser user, @PathVariable UUID id) {
        budgetService.delete(user, id);
    }

    @PostMapping("/copy")
    public List<BudgetResponse> copy(CurrentUser user, @Valid @RequestBody CopyBudgetsRequest request) {
        return budgetService.copy(user, request.fromMonth(), request.toMonth());
    }
}
