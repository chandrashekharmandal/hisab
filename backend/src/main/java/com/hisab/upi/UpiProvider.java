package com.hisab.upi;

public enum UpiProvider {
    GOOGLE_PAY("Google Pay"),
    PHONEPE("PhonePe"),
    PAYTM("Paytm"),
    BHIM("BHIM"),
    AMAZON_PAY("Amazon Pay"),
    CRED("CRED"),
    WHATSAPP_PAY("WhatsApp Pay"),
    MOBIKWIK("MobiKwik"),
    SUPER_MONEY("super.money"),
    NAVI("Navi"),
    POP("POP"),
    OTHER("UPI app");

    private final String label;

    UpiProvider(String label) {
        this.label = label;
    }

    public String label() {
        return label;
    }
}
