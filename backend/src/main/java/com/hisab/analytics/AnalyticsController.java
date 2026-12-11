package com.hisab.analytics;

import com.hisab.analytics.AnalyticsDtos.CategorySlice;
import com.hisab.analytics.AnalyticsDtos.DayFlow;
import com.hisab.analytics.AnalyticsDtos.MerchantSlice;
import com.hisab.analytics.AnalyticsDtos.MonthSavings;
import com.hisab.analytics.AnalyticsDtos.MonthTotals;
import com.hisab.analytics.AnalyticsDtos.Summary;
import com.hisab.analytics.AnalyticsDtos.UpcomingPayment;
import com.hisab.user.CurrentUser;
import java.time.YearMonth;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/analytics")
public class AnalyticsController {

    private final AnalyticsService analytics;

    public AnalyticsController(AnalyticsService analytics) {
        this.analytics = analytics;
    }

    @GetMapping("/summary")
    public Summary summary(CurrentUser user,
                           @RequestParam(required = false) @DateTimeFormat(pattern = "yyyy-MM") YearMonth month) {
        return analytics.summary(user, orCurrent(user, month));
    }

    @GetMapping("/category-breakdown")
    public List<CategorySlice> categoryBreakdown(
            CurrentUser user, @RequestParam(required = false) @DateTimeFormat(pattern = "yyyy-MM") YearMonth month) {
        return analytics.categoryBreakdown(user, orCurrent(user, month));
    }

    /** Spend per merchant/app (Flipkart, Swiggy, ...), optionally for one UPI app or category. */
    @GetMapping("/merchant-breakdown")
    public List<MerchantSlice> merchantBreakdown(
            CurrentUser user, @RequestParam(required = false) @DateTimeFormat(pattern = "yyyy-MM") YearMonth month,
            @RequestParam(required = false) UUID upiAppId, @RequestParam(required = false) UUID categoryId) {
        return analytics.merchantBreakdown(user, orCurrent(user, month), upiAppId, categoryId);
    }

    @GetMapping("/monthly-trend")
    public List<MonthTotals> monthlyTrend(CurrentUser user, @RequestParam(defaultValue = "6") int months) {
        return analytics.monthlyTrend(user, months);
    }

    @GetMapping("/cash-flow")
    public List<DayFlow> cashFlow(CurrentUser user,
                                  @RequestParam(required = false) @DateTimeFormat(pattern = "yyyy-MM") YearMonth month) {
        return analytics.cashFlow(user, orCurrent(user, month));
    }

    @GetMapping("/net-savings")
    public List<MonthSavings> netSavings(CurrentUser user, @RequestParam(defaultValue = "12") int months) {
        return analytics.netSavings(user, months);
    }

    @GetMapping("/upcoming-payments")
    public List<UpcomingPayment> upcomingPayments(CurrentUser user, @RequestParam(defaultValue = "30") int days) {
        return analytics.upcomingPayments(user, days);
    }

    private static YearMonth orCurrent(CurrentUser user, YearMonth month) {
        return month != null ? month : YearMonth.now(user.zone());
    }
}
