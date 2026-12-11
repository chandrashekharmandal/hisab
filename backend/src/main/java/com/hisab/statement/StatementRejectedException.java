package com.hisab.statement;

import com.hisab.common.web.UnprocessableException;

/** The file could not be turned into transactions; {@code code} is one of the contract's 422 codes. */
public class StatementRejectedException extends UnprocessableException {

    public StatementRejectedException(String code, String message) {
        super(code, message);
    }
}
