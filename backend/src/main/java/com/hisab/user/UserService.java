package com.hisab.user;

import com.hisab.common.web.NotFoundException;
import java.time.ZoneId;
import java.util.Objects;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class UserService {

    static final String FIREBASE = "FIREBASE";
    private static final int MAX_DISPLAY_NAME = 100;
    private static final int MAX_EMAIL = 255;

    private final UserRepository users;
    private final ApplicationEventPublisher events;

    public UserService(UserRepository users, ApplicationEventPublisher events) {
        this.users = users;
        this.events = events;
    }

    public record Identity(String subject, String email, String name) {
    }

    public record SyncResult(User user, boolean created) {
    }

    @Transactional
    public SyncResult sync(Identity identity) {
        String email = truncate(identity.email(), MAX_EMAIL);
        int inserted = users.insertIfAbsent(FIREBASE, identity.subject(), email,
                truncate(identity.name(), MAX_DISPLAY_NAME));
        User user = users.findByAuthProviderAndAuthSubject(FIREBASE, identity.subject()).orElseThrow();
        if (inserted == 1) {
            events.publishEvent(new UserRegisteredEvent(user.getId()));
        } else if (email != null && !Objects.equals(email, user.getEmail())) {
            user.setEmail(email);
        }
        return new SyncResult(user, inserted == 1);
    }

    @Transactional(readOnly = true)
    public CurrentUser currentUser(String subject) {
        User user = find(subject);
        return new CurrentUser(user.getId(), ZoneId.of(user.getTimezone()), user.getDefaultCurrency());
    }

    @Transactional(readOnly = true)
    public User current(String subject) {
        return find(subject);
    }

    @Transactional
    public User update(String subject, UpdateUserRequest request) {
        User user = find(subject);
        if (request.displayName() != null) {
            user.setDisplayName(request.displayName().strip());
        }
        if (request.timezone() != null) {
            user.setTimezone(request.timezone());
        }
        return user;
    }

    @Transactional
    public void delete(String subject) {
        users.delete(find(subject));
    }

    private User find(String subject) {
        return users.findByAuthProviderAndAuthSubject(FIREBASE, subject)
                .orElseThrow(() -> new NotFoundException("User is not registered. Call POST /api/v1/auth/sync first."));
    }

    private static String truncate(String value, int max) {
        if (value == null || value.isBlank()) {
            return null;
        }
        String trimmed = value.strip();
        return trimmed.length() <= max ? trimmed : trimmed.substring(0, max);
    }
}
