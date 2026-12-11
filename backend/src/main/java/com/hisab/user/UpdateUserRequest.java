package com.hisab.user;

import com.hisab.common.web.ValidTimeZone;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record UpdateUserRequest(
        @Size(min = 1, max = 100) @Pattern(regexp = ".*\\S.*", message = "must not be blank") String displayName,
        @ValidTimeZone String timezone) {
}
