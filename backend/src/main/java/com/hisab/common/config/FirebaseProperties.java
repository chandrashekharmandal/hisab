package com.hisab.common.config;

import jakarta.validation.constraints.NotBlank;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

@Validated
@ConfigurationProperties(prefix = "hisab.firebase")
public record FirebaseProperties(@NotBlank String projectId) {

    public String issuer() {
        return "https://securetoken.google.com/" + projectId;
    }
}
