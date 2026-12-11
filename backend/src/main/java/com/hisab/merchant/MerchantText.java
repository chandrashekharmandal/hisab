package com.hisab.merchant;

import java.util.Locale;

public final class MerchantText {

    private MerchantText() {
    }

    /** "Swiggy*Order 1234", "SWIGGY  ORDER-1234" and "swiggy order 1234" all become "SWIGGY ORDER 1234". */
    public static String normalize(String raw) {
        if (raw == null) {
            return "";
        }
        return raw.toUpperCase(Locale.ROOT)
                .replace("'", "")
                .replaceAll("[^A-Z0-9]+", " ")
                .strip();
    }
}
