package com.hisab.statement;

import com.hisab.common.web.DependencyUnavailableException;

public class ParserUnavailableException extends DependencyUnavailableException {

    public ParserUnavailableException(String message, Throwable cause) {
        super(message, cause);
    }
}
