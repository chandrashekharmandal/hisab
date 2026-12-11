package com.hisab.common.security;

import java.util.List;
import org.springframework.security.oauth2.core.DelegatingOAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2TokenValidator;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtClaimNames;
import org.springframework.security.oauth2.jwt.JwtClaimValidator;
import org.springframework.security.oauth2.jwt.JwtValidators;

/**
 * Firebase ID token rules: issuer and audience bound to the project, a non-empty subject, plus the default
 * exp/nbf checks. https://firebase.google.com/docs/auth/admin/verify-id-tokens#verify_id_tokens_using_a_third-party_jwt_library
 */
public final class FirebaseJwtValidators {

    private FirebaseJwtValidators() {
    }

    public static OAuth2TokenValidator<Jwt> forProject(String projectId) {
        return forIssuerAndAudience("https://securetoken.google.com/" + projectId, projectId);
    }

    public static OAuth2TokenValidator<Jwt> forIssuerAndAudience(String issuer, String audience) {
        OAuth2TokenValidator<Jwt> audienceValidator = new JwtClaimValidator<List<String>>(
                JwtClaimNames.AUD, aud -> aud != null && aud.contains(audience));
        OAuth2TokenValidator<Jwt> subject = new JwtClaimValidator<String>(
                JwtClaimNames.SUB, sub -> sub != null && !sub.isBlank() && sub.length() <= 128);
        return new DelegatingOAuth2TokenValidator<>(
                JwtValidators.createDefaultWithIssuer(issuer), audienceValidator, subject);
    }
}
