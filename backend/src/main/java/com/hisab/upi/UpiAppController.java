package com.hisab.upi;

import com.hisab.upi.UpiAppDtos.CreateUpiAppRequest;
import com.hisab.upi.UpiAppDtos.UpdateUpiAppRequest;
import com.hisab.upi.UpiAppDtos.UpiAppResponse;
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
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/upi-apps")
public class UpiAppController {

    private final UpiAppService upiApps;

    public UpiAppController(UpiAppService upiApps) {
        this.upiApps = upiApps;
    }

    @GetMapping
    public List<UpiAppResponse> list(CurrentUser user) {
        return upiApps.list(user);
    }

    @PostMapping
    public ResponseEntity<UpiAppResponse> create(CurrentUser user, @Valid @RequestBody CreateUpiAppRequest request) {
        var result = upiApps.create(user, request);
        return result.toResponse(result.value(), "/api/v1/upi-apps/" + result.value().id());
    }

    @GetMapping("/{id}")
    public UpiAppResponse get(CurrentUser user, @PathVariable UUID id) {
        return upiApps.get(user, id);
    }

    @PatchMapping("/{id}")
    public UpiAppResponse update(CurrentUser user, @PathVariable UUID id,
                                 @Valid @RequestBody UpdateUpiAppRequest request) {
        return upiApps.update(user, id, request);
    }

    /** Transactions tagged with the app keep their payment method and lose only the tag. */
    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(CurrentUser user, @PathVariable UUID id) {
        upiApps.delete(user.id(), id);
    }
}
