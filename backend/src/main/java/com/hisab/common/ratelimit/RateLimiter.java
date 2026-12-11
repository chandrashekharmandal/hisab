package com.hisab.common.ratelimit;

import java.time.Clock;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/** Fixed one-minute window per key. In-memory: fine for one backend instance, which is the MVP deployment. */
@Component
public class RateLimiter {

    private static final long WINDOW_MILLIS = 60_000;

    private final int perMinute;
    private final Clock clock;
    private final Map<String, Window> windows = new ConcurrentHashMap<>();

    @Autowired
    public RateLimiter(@Value("${hisab.rate-limit.per-minute:60}") int perMinute) {
        this(perMinute, Clock.systemUTC());
    }

    RateLimiter(int perMinute, Clock clock) {
        this.perMinute = perMinute;
        this.clock = clock;
    }

    /** @return 0 if allowed, otherwise the seconds until the window resets. */
    public long tryAcquire(String key) {
        long now = clock.millis();
        Window window = windows.compute(key, (k, current) ->
                current == null || now - current.start >= WINDOW_MILLIS ? new Window(now, 1) : current.increment());
        if (window.count <= perMinute) {
            return 0;
        }
        return Math.max(1, (window.start + WINDOW_MILLIS - now + 999) / 1000);
    }

    public void reset() {
        windows.clear();
    }

    private record Window(long start, int count) {
        Window increment() {
            return new Window(start, count + 1);
        }
    }
}
