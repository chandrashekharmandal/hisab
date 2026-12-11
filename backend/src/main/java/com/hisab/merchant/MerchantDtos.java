package com.hisab.merchant;

import com.hisab.category.Category;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.UUID;

public final class MerchantDtos {

    private MerchantDtos() {
    }

    /** {@code keyword} is the text to look for in SMS/statement narrations; defaults to the name. */
    public record CreateMerchantRequest(
            @NotBlank @Size(max = 100) String name,
            UUID categoryId,
            @Size(max = 100) String keyword) {
    }

    public record MerchantResponse(UUID id, String name, UUID categoryId, String categoryName, String categoryColor) {

        static MerchantResponse from(Merchant merchant, Category category) {
            return new MerchantResponse(merchant.getId(), merchant.getCanonicalName(),
                    category == null ? null : category.getId(),
                    category == null ? null : category.getName(),
                    category == null ? null : category.getColor());
        }
    }
}
