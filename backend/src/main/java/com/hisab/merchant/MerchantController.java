package com.hisab.merchant;

import com.hisab.merchant.MerchantDtos.CreateMerchantRequest;
import com.hisab.merchant.MerchantDtos.MerchantResponse;
import com.hisab.user.CurrentUser;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** The apps and shops Hisab recognises for the caller: the built-in list plus their own. */
@RestController
@RequestMapping("/api/v1/merchants")
public class MerchantController {

    private final MerchantService merchants;

    public MerchantController(MerchantService merchants) {
        this.merchants = merchants;
    }

    @GetMapping
    public List<MerchantResponse> list(CurrentUser user) {
        return merchants.list(user.id());
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public MerchantResponse create(CurrentUser user, @Valid @RequestBody CreateMerchantRequest request) {
        return merchants.create(user.id(), request);
    }
}
