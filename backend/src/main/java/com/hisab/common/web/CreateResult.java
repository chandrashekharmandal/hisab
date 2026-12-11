package com.hisab.common.web;

import java.net.URI;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

/** Outcome of an idempotent create: a retried request with the same client id returns the existing resource. */
public record CreateResult<T>(T value, boolean created) {

    public <R> ResponseEntity<R> toResponse(R body, String location) {
        return created
                ? ResponseEntity.created(URI.create(location)).body(body)
                : ResponseEntity.status(HttpStatus.OK).body(body);
    }
}
