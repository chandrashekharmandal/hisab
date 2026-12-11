package com.hisab.category;

import com.hisab.category.CategoryDtos.CategoryResponse;
import com.hisab.category.CategoryDtos.CreateCategoryRequest;
import com.hisab.category.CategoryDtos.UpdateCategoryRequest;
import com.hisab.user.CurrentUser;
import jakarta.validation.Valid;
import java.net.URI;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/categories")
public class CategoryController {

    private final CategoryService categoryService;

    public CategoryController(CategoryService categoryService) {
        this.categoryService = categoryService;
    }

    @GetMapping
    public List<CategoryResponse> list(CurrentUser user) {
        return categoryService.list(user.id());
    }

    @PostMapping
    public ResponseEntity<CategoryResponse> create(CurrentUser user,
                                                   @Valid @RequestBody CreateCategoryRequest request) {
        CategoryResponse created = categoryService.create(user.id(), request);
        return ResponseEntity.created(URI.create("/api/v1/categories/" + created.id())).body(created);
    }

    @PatchMapping("/{id}")
    public CategoryResponse update(CurrentUser user, @PathVariable UUID id,
                                   @Valid @RequestBody UpdateCategoryRequest request) {
        return categoryService.update(user.id(), id, request);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(CurrentUser user, @PathVariable UUID id) {
        categoryService.delete(user.id(), id);
    }
}
