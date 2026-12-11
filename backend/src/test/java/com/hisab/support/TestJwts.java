package com.hisab.support;

import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.source.ImmutableJWKSet;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.NoSuchAlgorithmException;
import java.security.interfaces.RSAPublicKey;
import java.time.Duration;
import java.time.Instant;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.springframework.security.oauth2.jose.jws.SignatureAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.security.oauth2.jwt.NimbusJwtEncoder;

/** Signs Firebase-shaped ID tokens with a key the test JwtDecoder trusts. */
public final class TestJwts {

    public static final String PROJECT_ID = "hisab-test";
    public static final String ISSUER = "https://securetoken.google.com/" + PROJECT_ID;

    private static final KeyPair TRUSTED_KEYS = generateKeyPair();
    private static final KeyPair UNTRUSTED_KEYS = generateKeyPair();

    private TestJwts() {
    }

    public static RSAPublicKey trustedPublicKey() {
        return (RSAPublicKey) TRUSTED_KEYS.getPublic();
    }

    public static String valid(String subject) {
        return forSubject(subject).sign();
    }

    public static Builder forSubject(String subject) {
        return new Builder(subject);
    }

    public static final class Builder {

        private final String subject;
        private String issuer = ISSUER;
        private List<String> audience = List.of(PROJECT_ID);
        private Instant issuedAt = Instant.now().minusSeconds(5);
        private Instant expiresAt = Instant.now().plus(Duration.ofHours(1));
        private KeyPair keys = TRUSTED_KEYS;
        private final Map<String, Object> claims = new HashMap<>();

        private Builder(String subject) {
            this.subject = subject;
        }

        public Builder issuer(String issuer) {
            this.issuer = issuer;
            return this;
        }

        public Builder audience(String audience) {
            this.audience = List.of(audience);
            return this;
        }

        public Builder expired() {
            this.issuedAt = Instant.now().minus(Duration.ofHours(2));
            this.expiresAt = Instant.now().minus(Duration.ofHours(1));
            return this;
        }

        public Builder signedByUntrustedKey() {
            this.keys = UNTRUSTED_KEYS;
            return this;
        }

        public Builder email(String email) {
            claims.put("email", email);
            return this;
        }

        public Builder name(String name) {
            claims.put("name", name);
            return this;
        }

        public String sign() {
            RSAKey jwk = new RSAKey.Builder((RSAPublicKey) keys.getPublic())
                    .privateKey(keys.getPrivate())
                    .keyID("test-key")
                    .build();
            NimbusJwtEncoder encoder = new NimbusJwtEncoder(new ImmutableJWKSet<>(new JWKSet(jwk)));
            JwsHeader header = JwsHeader.with(SignatureAlgorithm.RS256).keyId("test-key").build();
            JwtClaimsSet.Builder claimSet = JwtClaimsSet.builder()
                    .issuer(issuer)
                    .audience(audience)
                    .subject(subject)
                    .issuedAt(issuedAt)
                    .expiresAt(expiresAt);
            claims.forEach(claimSet::claim);
            return encoder.encode(JwtEncoderParameters.from(header, claimSet.build())).getTokenValue();
        }
    }

    private static KeyPair generateKeyPair() {
        try {
            KeyPairGenerator generator = KeyPairGenerator.getInstance("RSA");
            generator.initialize(2048);
            return generator.generateKeyPair();
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
