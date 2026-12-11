package com.hisab.category;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.UUID;

public final class CategoryDtos {

    private CategoryDtos() {
    }

    public record CreateCategoryRequest(
            @NotBlank @Size(max = 100) String name,
            @NotNull CategoryType categoryType,
            @Size(max = 50) String icon,
            @Pattern(regexp = "#[0-9A-Fa-f]{6}", message = "must be a hex colour like #4CAF50") String color) {
    }

    public record UpdateCategoryRequest(
            @Size(min = 1, max = 100) @Pattern(regexp = ".*\\S.*", message = "must not be blank") String name,
            @Size(max = 50) String icon,
            @Pattern(regexp = "#[0-9A-Fa-f]{6}", message = "must be a hex colour like #4CAF50") String color) {
    }

    public record CategoryResponse(
            UUID id,
            String name,
            CategoryType categoryType,
            String icon,
            String color,
            String systemKey,
            boolean isSystem) {

        static CategoryResponse from(Category category) {
            return new CategoryResponse(category.getId(), category.getName(), category.getCategoryType(),
                    category.getIcon(), category.getColor(), category.getSystemKey(),
                    category.getSystemKey() != null);
        }
    }
}
