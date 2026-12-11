package com.hisab.support;

import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.MockMvcRequestBuilders;
import tools.jackson.databind.json.JsonMapper;

/** Thin MockMvc helpers so tests read as API calls. */
public final class Api {

    private static final JsonMapper JSON = JsonMapper.builder().build();

    private final MockMvc mvc;

    public Api(MockMvc mvc) {
        this.mvc = mvc;
    }

    /** Signs a token for {@code subject} and registers the user (seeding categories and merchant rules). */
    public String register(String subject) throws Exception {
        String token = TestJwts.forSubject(subject).email(subject + "@example.com").sign();
        mvc.perform(MockMvcRequestBuilders.post("/api/v1/auth/sync").header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().is2xxSuccessful());
        return token;
    }

    public ResultActions get(String token, String url) throws Exception {
        return mvc.perform(auth(MockMvcRequestBuilders.get(url), token));
    }

    public ResultActions post(String token, String url, String json) throws Exception {
        return mvc.perform(withBody(MockMvcRequestBuilders.post(url), token, json));
    }

    public ResultActions patch(String token, String url, String json) throws Exception {
        return mvc.perform(withBody(MockMvcRequestBuilders.patch(url), token, json));
    }

    public ResultActions put(String token, String url, String json) throws Exception {
        return mvc.perform(withBody(MockMvcRequestBuilders.put(url), token, json));
    }

    public ResultActions delete(String token, String url) throws Exception {
        return mvc.perform(auth(MockMvcRequestBuilders.delete(url), token));
    }

    public String createAccount(String token, String name, String type, String lastFour) throws Exception {
        String body = json("accountName", name, "accountType", type, "lastFour", lastFour);
        return read(post(token, "/api/v1/accounts", body).andExpect(status().isCreated()), "$.id");
    }

    public String createTransaction(String token, String json) throws Exception {
        return read(post(token, "/api/v1/transactions", json).andExpect(status().isCreated()), "$.id");
    }

    public String categoryId(String token, String systemKey) throws Exception {
        List<String> ids = JsonPath.read(body(get(token, "/api/v1/categories")),
                "$[?(@.systemKey == '" + systemKey + "')].id");
        return ids.getFirst();
    }

    /** Ordered map for nested JSON bodies: {@code json("parsed", map("amount", "1.00"))}. */
    public static Map<String, Object> map(Object... keyValues) {
        Map<String, Object> map = new LinkedHashMap<>();
        for (int i = 0; i < keyValues.length; i += 2) {
            map.put((String) keyValues[i], keyValues[i + 1]);
        }
        return map;
    }

    /** {@code json("a", 1, "b", "x")} → {@code {"a":1,"b":"x"}}. Null values are written as JSON null. */
    public static String json(Object... keyValues) {
        return JSON.writeValueAsString(map(keyValues));
    }

    public static String toJson(Object value) {
        return JSON.writeValueAsString(value);
    }

    public static <T> T read(ResultActions result, String path) throws Exception {
        return JsonPath.read(body(result), path);
    }

    public static String body(ResultActions result) throws Exception {
        return result.andReturn().getResponse().getContentAsString();
    }

    private static MockHttpServletRequestBuilder auth(MockHttpServletRequestBuilder request, String token) {
        return request.header(HttpHeaders.AUTHORIZATION, "Bearer " + token);
    }

    private static MockHttpServletRequestBuilder withBody(MockHttpServletRequestBuilder request, String token,
                                                          String json) {
        return auth(request, token).contentType(MediaType.APPLICATION_JSON).content(json);
    }
}
