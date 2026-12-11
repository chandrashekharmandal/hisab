package com.hisab.support;

import com.hisab.common.security.FirebaseJwtValidators;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;

/** Same validation rules as production, but keys come from {@link TestJwts} instead of Google's JWK set. */
@TestConfiguration(proxyBeanMethods = false)
public class TestSecurityConfiguration {

    @Bean
    @Primary
    JwtDecoder testJwtDecoder() {
        NimbusJwtDecoder decoder = NimbusJwtDecoder.withPublicKey(TestJwts.trustedPublicKey()).build();
        decoder.setJwtValidator(FirebaseJwtValidators.forProject(TestJwts.PROJECT_ID));
        return decoder;
    }
}
