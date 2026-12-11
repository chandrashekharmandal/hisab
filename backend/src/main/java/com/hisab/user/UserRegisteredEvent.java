package com.hisab.user;

import java.util.UUID;

/** Published inside the registering transaction, so listeners' writes commit or roll back with the user row. */
public record UserRegisteredEvent(UUID userId) {
}
