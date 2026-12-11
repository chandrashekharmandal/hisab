package com.hisab.user;

import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface UserRepository extends JpaRepository<User, UUID> {

    Optional<User> findByAuthProviderAndAuthSubject(String authProvider, String authSubject);

    /** Concurrent first syncs for the same identity both succeed; only one row is created. */
    @Modifying
    @Query(value = """
            INSERT INTO users (auth_provider, auth_subject, email, display_name)
            VALUES (:provider, :subject, :email, :displayName)
            ON CONFLICT (auth_provider, auth_subject) DO NOTHING
            """, nativeQuery = true)
    int insertIfAbsent(@Param("provider") String provider,
                       @Param("subject") String subject,
                       @Param("email") String email,
                       @Param("displayName") String displayName);
}
