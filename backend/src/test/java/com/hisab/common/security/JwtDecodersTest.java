package com.hisab.common.security;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;

class JwtDecodersTest {

    private static final String SECRET = "dev-secret-that-is-at-least-32-characters-long";
    private final JwtDecoder firebase = token -> Jwt.withTokenValue(token).header("alg", "RS256")
            .claim("sub", "firebase-user").build();

    @Test
    void withoutSecretOnlyFirebaseIsUsed() {
        assertThat(JwtDecoders.create(firebase, "", true)).isSameAs(firebase);
        assertThat(JwtDecoders.create(firebase, null, false)).isSameAs(firebase);
    }

    @Test
    void secretOutsideDevProfileStopsStartup() {
        assertThatThrownBy(() -> JwtDecoders.create(firebase, SECRET, false))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("Refusing to start");
    }

    @Test
    void shortSecretIsRejected() {
        assertThatThrownBy(() -> JwtDecoders.create(firebase, "too-short", true))
                .isInstanceOf(IllegalStateException.class);
    }

    @Test
    void validDevTokenIsAccepted() throws Exception {
        JwtDecoder decoder = JwtDecoders.create(firebase, SECRET, true);
        Jwt jwt = decoder.decode(devToken(SECRET, "hisab-dev", 3600));
        assertThat(jwt.getSubject()).isEqualTo("dev-user");
    }

    @Test
    void devTokenWithWrongSecretOrClaimsIsRejected() throws Exception {
        JwtDecoder decoder = JwtDecoders.create(firebase, SECRET, true);
        String otherSecret = "another-secret-that-is-at-least-32-characters";
        assertThatThrownBy(() -> decoder.decode(devToken(otherSecret, "hisab-dev", 3600)))
                .isInstanceOf(JwtException.class);
        assertThatThrownBy(() -> decoder.decode(devToken(SECRET, "someone-else", 3600)))
                .isInstanceOf(JwtException.class);
        assertThatThrownBy(() -> decoder.decode(devToken(SECRET, "hisab-dev", -3600)))
                .isInstanceOf(JwtException.class);
    }

    @Test
    void otherIssuersGoToFirebaseAndGarbageIsRejected() throws Exception {
        JwtDecoder decoder = JwtDecoders.create(firebase, SECRET, true);
        SignedJWT foreign = sign(SECRET, new JWTClaimsSet.Builder()
                .issuer("https://securetoken.google.com/p").subject("x").build());
        assertThat(decoder.decode(foreign.serialize()).getSubject()).isEqualTo("firebase-user");
        assertThatThrownBy(() -> decoder.decode("not-a-jwt")).isInstanceOf(JwtException.class);
    }

    private static String devToken(String secret, String audience, long expiresInSeconds) throws Exception {
        Instant now = Instant.now();
        return sign(secret, new JWTClaimsSet.Builder()
                .issuer("hisab-dev")
                .audience(audience)
                .subject("dev-user")
                .issueTime(Date.from(now.minusSeconds(Math.max(0, -expiresInSeconds) + 120)))
                .expirationTime(Date.from(now.plusSeconds(expiresInSeconds)))
                .build()).serialize();
    }

    private static SignedJWT sign(String secret, JWTClaimsSet claims) throws Exception {
        SignedJWT jwt = new SignedJWT(new JWSHeader(JWSAlgorithm.HS256), claims);
        jwt.sign(new MACSigner(secret.getBytes(StandardCharsets.UTF_8)));
        return jwt;
    }
}
