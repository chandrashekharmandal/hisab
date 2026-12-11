package com.hisab.statement;

import java.io.InputStream;
import java.net.http.HttpClient;
import java.time.Duration;
import java.util.Set;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

@Component
class HttpStatementParserClient implements StatementParserClient {

    static final Set<String> KNOWN_CODES = Set.of(
            "PASSWORD_REQUIRED", "WRONG_PASSWORD", "UNSUPPORTED_FORMAT", "NO_TRANSACTIONS_FOUND", "CORRUPT_FILE");

    private final RestClient client;
    private final JsonMapper json;
    private final String internalToken;

    HttpStatementParserClient(JsonMapper json,
                              @Value("${hisab.processing.url}") String baseUrl,
                              @Value("${hisab.processing.internal-token:}") String internalToken) {
        JdkClientHttpRequestFactory factory = new JdkClientHttpRequestFactory(
                HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build());
        factory.setReadTimeout(Duration.ofSeconds(60));
        this.client = RestClient.builder().baseUrl(baseUrl).requestFactory(factory).build();
        this.json = json;
        this.internalToken = internalToken;
    }

    @Override
    public ParseResponse parse(byte[] content, String fileName, String password) {
        MultiValueMap<String, Object> parts = new LinkedMultiValueMap<>();
        parts.add("file", new ByteArrayResource(content) {
            @Override
            public String getFilename() {
                return fileName;
            }
        });
        if (password != null) {
            parts.add("password", password);
        }
        try {
            return client.post()
                    .uri("/parse")
                    .header("X-Internal-Token", internalToken)
                    .contentType(MediaType.MULTIPART_FORM_DATA)
                    .body(parts)
                    .retrieve()
                    .onStatus(status -> status.value() == 422,
                            (request, response) -> {
                                throw rejection(response.getBody());
                            })
                    .body(ParseResponse.class);
        } catch (ResourceAccessException e) {
            throw new ParserUnavailableException("Statement parser is not reachable.", e);
        } catch (RestClientException e) {
            throw new ParserUnavailableException("Statement parser failed.", e);
        }
    }

    private StatementRejectedException rejection(InputStream body) {
        try {
            ParseError error = json.readValue(body, ParseError.class);
            String code = KNOWN_CODES.contains(error.code()) ? error.code() : "UNSUPPORTED_FORMAT";
            return new StatementRejectedException(code, error.message() == null
                    ? "The statement could not be read." : error.message());
        } catch (JacksonException e) {
            return new StatementRejectedException("UNSUPPORTED_FORMAT", "The statement could not be read.");
        }
    }
}
