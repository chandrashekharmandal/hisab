package com.hisab.account;

import com.hisab.user.CurrentUser;

/**
 * Published after an account is created, reactivated or gets new last digits, so SMS events that were waiting for a
 * matching account can be retried.
 */
public record AccountsChangedEvent(CurrentUser user) {
}
