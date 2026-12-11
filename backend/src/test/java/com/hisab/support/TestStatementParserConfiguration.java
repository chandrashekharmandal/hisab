package com.hisab.support;

import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;

@TestConfiguration(proxyBeanMethods = false)
public class TestStatementParserConfiguration {

    @Bean
    @Primary
    FakeStatementParser fakeStatementParser() {
        return new FakeStatementParser();
    }
}
