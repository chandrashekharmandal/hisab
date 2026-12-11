import { parseMany } from '../src/lib/smsParser';
const samples = `
Sent Rs.500.00 From HDFC Bank A/C *1234 To Swiggy On 08/11/26 Ref 123456789012 Not You? Call 18002586161

Rs.1200.00 debited from a/c **1234 on 08-11-26 to VPA merchant@okaxis (UPI Ref No 629812345678). Not you? Call 1800...

Dear UPI user A/C X1234 debited by 250.0 on date 08Nov26 trf to ZOMATO Refno 330123456789. If not u? call 1800111109. -SBI

ICICI Bank Acct XX123 debited for Rs 450.00 on 08-Nov-26; AMAZON PAY credited. UPI:629812345679. Call 18002662 for dispute. SMS BLOCK 123 to 9215676766.

Rs.2,499.00 spent on HDFC Bank Card x4321 at AMAZON on 2026-11-08 Not You? Call 18002586161

INR 350.00 spent on Axis Bank Credit Card no. XX9876 at SWIGGY on 08-11-2026. Avl Lmt INR 1,20,000.

Rs 199.00 has been debited from your account XX1234 for NETFLIX via UPI-Autopay on 07-11-26. Ref 112233445566

EMI of Rs 5,000.00 for Loan A/c 12345678 has been debited from A/c XX1234 on 05-11-26. Info: BAJAJ FIN EMI

Rs.85000.00 credited to a/c XX1234 on 01-11-26 by a/c linked to VPA gale.agency@hdfc (UPI Ref No 630112233445). Salary

Paid ₹250 to Zomato using HDFC Bank XX1234. UPI transaction ID 412345678901

Sent Rs.100.00 from Kotak Bank AC X5678 to rapido@upi on 08-11-26.UPI Ref 629899887766. Not you, kotak.com/fraud

Your a/c XX1234 is credited with Rs.1,000.00 on 06-11-26 by IMPS Ref no 631012345678 from RAHUL SHARMA
`;
for (const p of parseMany(samples)) {
  const { raw, ...rest } = p;
  console.log(JSON.stringify(rest));
}
