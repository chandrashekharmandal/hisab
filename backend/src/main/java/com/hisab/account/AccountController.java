package com.hisab.account;

import com.hisab.account.AccountDtos.AccountResponse;
import com.hisab.account.AccountDtos.CreateAccountRequest;
import com.hisab.account.AccountDtos.CreditCardDetailsRequest;
import com.hisab.account.AccountDtos.CreditCardDetailsResponse;
import com.hisab.account.AccountDtos.UpdateAccountRequest;
import com.hisab.user.CurrentUser;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/accounts")
public class AccountController {

    private final AccountService accountService;

    public AccountController(AccountService accountService) {
        this.accountService = accountService;
    }

    @GetMapping
    public List<AccountResponse> list(CurrentUser user,
                                      @RequestParam(defaultValue = "false") boolean includeArchived) {
        return accountService.list(user, includeArchived);
    }

    @PostMapping
    public ResponseEntity<AccountResponse> create(CurrentUser user, @Valid @RequestBody CreateAccountRequest request) {
        var result = accountService.create(user, request);
        return result.toResponse(result.value(), "/api/v1/accounts/" + result.value().id());
    }

    @GetMapping("/{id}")
    public AccountResponse get(CurrentUser user, @PathVariable UUID id) {
        return accountService.get(user, id);
    }

    @PatchMapping("/{id}")
    public AccountResponse update(CurrentUser user, @PathVariable UUID id,
                                  @Valid @RequestBody UpdateAccountRequest request) {
        return accountService.update(user, id, request);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void archive(CurrentUser user, @PathVariable UUID id) {
        accountService.archive(user.id(), id);
    }

    @PutMapping("/{id}/credit-card-details")
    public CreditCardDetailsResponse putCreditCardDetails(CurrentUser user, @PathVariable UUID id,
                                                          @Valid @RequestBody CreditCardDetailsRequest request) {
        return accountService.putCreditCardDetails(user.id(), id, request);
    }

    @PostMapping("/{id}/credit-card-details")
    public CreditCardDetailsResponse postCreditCardDetails(CurrentUser user, @PathVariable UUID id,
                                                           @Valid @RequestBody CreditCardDetailsRequest request) {
        return accountService.putCreditCardDetails(user.id(), id, request);
    }
}
