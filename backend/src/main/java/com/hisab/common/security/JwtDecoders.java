package com.hisab.common.security;

import com.nimbusds.jwt.JWTParser;
import java.nio.charset.StandardCharsets;
import java.text.ParseException;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.BadJwtException;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;

/**
 * Builds the token decoder. Firebase tokens are always accepted; locally signed dev tokens only when the dev profile
 * is active and a dev secret is configured. A dev secret outside the dev profile is a misconfiguration and stops
 * startup rather than silently opening a second way in.
 */
public final class JwtDecoders {

    public static final String DEV_ISSUER = "hisab-dev";
    static final int MIN_DEV_SECRET_LENGTH = 32;

    private JwtDecoders() {
    }

    public static JwtDecoder create(JwtDecoder firebaseDecoder, String devSecret, boolean devProfileActive) {
        if (devSecret == null || devSecret.isBlank()) {
            return firebaseDecoder;
        }
        if (!devProfileActive) {
            throw new IllegalStateException(
                    "HISAB_DEV_AUTH_SECRET is set but the 'dev' profile is not active. Refusing to start.");
        }
        if (devSecret.length() < MIN_DEV_SECRET_LENGTH) {
            throw new IllegalStateException("HISAB_DEV_AUTH_SECRET must be at least 32 characters.");
        }
        NimbusJwtDecoder devDecoder = NimbusJwtDecoder
                .withSecretKey(new SecretKeySpec(devSecret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"))
                .macAlgorithm(MacAlgorithm.HS256)
                .build();
        devDecoder.setJwtValidator(FirebaseJwtValidators.forIssuerAndAudience(DEV_ISSUER, DEV_ISSUER));
        return token -> DEV_ISSUER.equals(unverifiedIssuer(token))
                ? devDecoder.decode(token)
                : firebaseDecoder.decode(token);
    }

    /** Only routes the token to a decoder; the chosen decoder verifies the signature and every claim. */
    private static String unverifiedIssuer(String token) {
        try {
            return JWTParser.parse(token).getJWTClaimsSet().getIssuer();
        } catch (ParseException e) {
            throw new BadJwtException("Malformed token", e);
        }
    }
}
