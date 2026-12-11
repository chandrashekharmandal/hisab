package com.hisab.common.web;

/** A request that is well-formed but breaks a business rule the client can fix. */
public class BadRequestException extends RuntimeException {

    public BadRequestException(String message) {
        super(message);
    }
}
