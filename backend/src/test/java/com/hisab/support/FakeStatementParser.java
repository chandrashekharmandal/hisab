package com.hisab.support;

import com.hisab.statement.StatementParserClient;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.function.Function;

/** Stands in for the Python parser service in integration tests. */
public class FakeStatementParser implements StatementParserClient {

    public record Call(byte[] content, String fileName, String password) {
    }

    private final List<Call> calls = new CopyOnWriteArrayList<>();
    private volatile Function<Call, ParseResponse> behaviour;

    public FakeStatementParser() {
        reset();
    }

    public void respond(Function<Call, ParseResponse> behaviour) {
        this.behaviour = behaviour;
    }

    public List<Call> calls() {
        return calls;
    }

    public final void reset() {
        calls.clear();
        behaviour = call -> {
            throw new IllegalStateException("FakeStatementParser not configured for this test");
        };
    }

    @Override
    public ParseResponse parse(byte[] content, String fileName, String password) {
        Call call = new Call(content, fileName, password);
        calls.add(call);
        return behaviour.apply(call);
    }
}
