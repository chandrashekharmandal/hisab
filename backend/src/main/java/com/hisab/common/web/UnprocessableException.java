package com.hisab.common.web;

/** Well-formed input the server cannot process; {@code code} tells the client which case it was (HTTP 422). */
public class UnprocessableException extends RuntimeException {

    private final String code;

    public UnprocessableException(String code, String message) {
        super(message);
        this.code = code;
    }

    public String getCode() {
        return code;
    }
}
