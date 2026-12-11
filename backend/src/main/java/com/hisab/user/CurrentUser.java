package com.hisab.user;

import java.time.ZoneId;
import java.util.UUID;

/** The registered user behind the request's token. Declare it as a controller parameter to require registration. */
public record CurrentUser(UUID id, ZoneId zone, String defaultCurrency) {
}
