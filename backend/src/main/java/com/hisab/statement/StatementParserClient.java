package com.hisab.statement;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import java.time.LocalDate;
import java.util.List;

/** The internal Python parser service. The file and password are sent per call and kept by neither side. */
public interface StatementParserClient {

    ParseResponse parse(byte[] content, String fileName, String password);

    @JsonIgnoreProperties(ignoreUnknown = true)
    record ParseResponse(String detectedFormat, LocalDate periodStart, LocalDate periodEnd, List<ParsedRow> rows) {
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    record ParsedRow(Integer rowNumber, LocalDate transactionDate, String amount, String direction,
                     String description, String reference, String runningBalance) {
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    record ParseError(String code, String message) {
    }
}
