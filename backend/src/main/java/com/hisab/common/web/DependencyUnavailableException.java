package com.hisab.common.web;

/** A downstream service the request needs is down (HTTP 503). */
public class DependencyUnavailableException extends RuntimeException {

    public DependencyUnavailableException(String message, Throwable cause) {
        super(message, cause);
    }
}
