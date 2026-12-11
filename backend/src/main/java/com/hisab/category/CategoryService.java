package com.hisab.category;

import com.hisab.category.CategoryDtos.CategoryResponse;
import com.hisab.category.CategoryDtos.CreateCategoryRequest;
import com.hisab.category.CategoryDtos.UpdateCategoryRequest;
import com.hisab.common.web.ConflictException;
import com.hisab.common.web.NotFoundException;
import com.hisab.user.UserRegisteredEvent;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.context.event.EventListener;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CategoryService {

    private final CategoryRepository categories;

    public CategoryService(CategoryRepository categories) {
        this.categories = categories;
    }

    @EventListener
    @Order(1)
    public void seedDefaults(UserRegisteredEvent event) {
        categories.saveAll(DefaultCategories.ALL.stream()
                .map(seed -> new Category(event.userId(), seed.name(), seed.type(), seed.icon(), seed.color(),
                        seed.key()))
                .toList());
    }

    @Transactional(readOnly = true)
    public Category requireOwned(UUID userId, UUID categoryId) {
        return categories.findByIdAndUserId(categoryId, userId)
                .orElseThrow(() -> new NotFoundException("Category not found."));
    }

    @Transactional(readOnly = true)
    public Optional<Category> findOwned(UUID userId, UUID categoryId) {
        return categoryId == null ? Optional.empty() : categories.findByIdAndUserId(categoryId, userId);
    }

    @Transactional(readOnly = true)
    public Optional<Category> findSystem(UUID userId, String systemKey) {
        return categories.findByUserIdAndSystemKey(userId, systemKey);
    }

    @Transactional(readOnly = true)
    public Map<UUID, Category> allForUser(UUID userId) {
        return categories.findByUserIdOrderByCategoryTypeAscNameAsc(userId).stream()
                .collect(Collectors.toMap(Category::getId, Function.identity()));
    }

    @Transactional(readOnly = true)
    public Map<String, UUID> systemCategoryIds(UUID userId) {
        return categories.findByUserIdOrderByCategoryTypeAscNameAsc(userId).stream()
                .filter(c -> c.getSystemKey() != null)
                .collect(Collectors.toMap(Category::getSystemKey, Category::getId));
    }

    @Transactional(readOnly = true)
    public List<CategoryResponse> list(UUID userId) {
        return categories.findByUserIdOrderByCategoryTypeAscNameAsc(userId).stream()
                .map(CategoryResponse::from)
                .toList();
    }

    @Transactional
    public CategoryResponse create(UUID userId, CreateCategoryRequest request) {
        String name = request.name().strip();
        if (categories.existsByUserIdAndNameIgnoreCase(userId, name)) {
            throw new ConflictException("A category with this name already exists.");
        }
        Category category = new Category(userId, name, request.categoryType(), blankToNull(request.icon()),
                request.color(), null);
        return CategoryResponse.from(categories.save(category));
    }

    @Transactional
    public CategoryResponse update(UUID userId, UUID categoryId, UpdateCategoryRequest request) {
        Category category = requireOwned(userId, categoryId);
        if (request.name() != null) {
            String name = request.name().strip();
            if (categories.existsByUserIdAndNameIgnoreCaseAndIdNot(userId, name, categoryId)) {
                throw new ConflictException("A category with this name already exists.");
            }
            category.setName(name);
        }
        if (request.icon() != null) {
            category.setIcon(blankToNull(request.icon()));
        }
        if (request.color() != null) {
            category.setColor(request.color());
        }
        return CategoryResponse.from(category);
    }

    /**
     * Transactions, merchants and rules that used it become uncategorised (ON DELETE SET NULL). Budgets reference
     * categories with ON DELETE RESTRICT, so a category with budgets cannot be deleted.
     */
    @Transactional
    public void delete(UUID userId, UUID categoryId) {
        categories.delete(requireOwned(userId, categoryId));
        try {
            categories.flush();
        } catch (org.springframework.dao.DataIntegrityViolationException e) {
            throw new ConflictException("This category has budgets. Delete those budgets first.");
        }
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }
}
