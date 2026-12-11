package com.hisab.user;

import java.time.Instant;
import java.util.UUID;

public record UserResponse(
        UUID id,
        String email,
        String displayName,
        String timezone,
        String defaultCurrency,
        Instant createdAt) {

    static UserResponse from(User user) {
        return new UserResponse(user.getId(), user.getEmail(), user.getDisplayName(), user.getTimezone(),
                user.getDefaultCurrency(), user.getCreatedAt());
    }
}
