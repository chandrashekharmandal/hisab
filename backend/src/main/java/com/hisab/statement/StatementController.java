package com.hisab.statement;

import com.hisab.statement.StatementDtos.ImportResponse;
import com.hisab.statement.StatementDtos.PreviewResponse;
import com.hisab.statement.StatementDtos.RowSelection;
import com.hisab.user.CurrentUser;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1/statements")
public class StatementController {

    private final StatementService statementService;

    public StatementController(StatementService statementService) {
        this.statementService = statementService;
    }

    @PostMapping(value = "/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ImportResponse> upload(CurrentUser user,
                                                 @RequestParam("file") MultipartFile file,
                                                 @RequestParam("accountId") UUID accountId,
                                                 @RequestParam(value = "password", required = false) String password) {
        var result = statementService.upload(user, accountId, file, password);
        return result.toResponse(result.value(), "/api/v1/statements/" + result.value().id());
    }

    @GetMapping
    public List<ImportResponse> list(CurrentUser user) {
        return statementService.list(user);
    }

    @GetMapping("/{id}")
    public ImportResponse get(CurrentUser user, @PathVariable UUID id) {
        return statementService.get(user, id);
    }

    @GetMapping("/{id}/preview")
    public PreviewResponse preview(CurrentUser user, @PathVariable UUID id) {
        return statementService.preview(user, id);
    }

    @PatchMapping("/{id}/rows")
    public PreviewResponse select(CurrentUser user, @PathVariable UUID id,
                                  @Valid @RequestBody List<@Valid RowSelection> selections) {
        return statementService.select(user, id, selections);
    }

    @PostMapping("/{id}/confirm")
    public ImportResponse confirm(CurrentUser user, @PathVariable UUID id) {
        return statementService.confirm(user, id);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(CurrentUser user, @PathVariable UUID id) {
        statementService.delete(user, id);
    }
}
