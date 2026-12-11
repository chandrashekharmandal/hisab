package com.hisab.transaction;

import com.hisab.account.AccountService;
import com.hisab.account.AccountType;
import com.hisab.category.Category;
import com.hisab.category.CategoryService;
import com.hisab.category.DefaultCategories;
import com.hisab.common.web.BadRequestException;
import com.hisab.common.web.ConflictException;
import com.hisab.common.web.NotFoundException;
import com.hisab.transaction.TransactionDtos.LinkRequest;
import com.hisab.transaction.TransactionDtos.LinkResponse;
import com.hisab.user.CurrentUser;
import java.math.BigDecimal;
import java.util.EnumSet;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Links keep money that only moved between the user's own accounts out of income and expense totals, and tie a
 * refund to the purchase it reverses. Linking changes the legs' types in the same database transaction.
 */
@Service
public class TransactionLinkService {

    private static final Set<LinkType> PAIRING = EnumSet.of(LinkType.TRANSFER, LinkType.CARD_PAYMENT);

    private final TransactionService transactionService;
    private final TransactionRepository transactions;
    private final TransactionLinkRepository links;
    private final AccountService accountService;
    private final CategoryService categoryService;

    public TransactionLinkService(TransactionService transactionService, TransactionRepository transactions,
                                  TransactionLinkRepository links, AccountService accountService,
                                  CategoryService categoryService) {
        this.transactionService = transactionService;
        this.transactions = transactions;
        this.links = links;
        this.accountService = accountService;
        this.categoryService = categoryService;
    }

    @Transactional
    public LinkResponse link(CurrentUser user, UUID transactionId, LinkRequest request) {
        Transaction a = transactionService.requireOwned(user.id(), transactionId);
        Transaction b = transactionService.requireOwned(user.id(), request.otherTransactionId());
        if (a.getId().equals(b.getId())) {
            throw new BadRequestException("A transaction cannot be linked to itself.");
        }
        if (a.getDirection() == b.getDirection()) {
            throw new BadRequestException("A link needs one DEBIT and one CREDIT transaction.");
        }
        if (!a.getCurrency().equals(b.getCurrency())) {
            throw new BadRequestException("Linked transactions must have the same currency.");
        }
        Transaction debit = a.getDirection() == Direction.DEBIT ? a : b;
        Transaction credit = debit == a ? b : a;

        TransactionLink link = PAIRING.contains(request.linkType())
                ? pair(user, debit, credit, request.linkType())
                : refund(debit, credit);
        return LinkResponse.from(links.saveAndFlush(link));
    }

    /**
     * Pairs a bank-side card bill payment with its card-side credit: reuses an unlinked credit of the same amount
     * within three days, or creates one. Returns the credit leg's id.
     */
    @Transactional
    public UUID linkCardPayment(CurrentUser user, UUID debitId, UUID cardAccountId) {
        Transaction debit = transactionService.requireOwned(user.id(), debitId);
        java.time.Duration window = java.time.Duration.ofDays(3);
        UUID creditId = transactions.findUnlinkedCredits(user.id(), cardAccountId, debit.getAmount(),
                        debit.getTransactionAt().minus(window), debit.getTransactionAt().plus(window))
                .stream().findFirst().map(Transaction::getId)
                .orElseGet(() -> transactionService.createImported(user, new TransactionDtos.ImportedTransaction(
                        cardAccountId, debit.getAmount(), Direction.CREDIT, TransactionType.CARD_PAYMENT,
                        debit.getPaymentMethod(), "Card payment", null, debit.getTransactionAt(), null,
                        debit.getSource(), null, null)).transactionId());
        link(user, debitId, new LinkRequest(creditId, LinkType.CARD_PAYMENT));
        return creditId;
    }

    @Transactional
    public void unlink(CurrentUser user, UUID transactionId, UUID linkId) {
        transactionService.requireOwned(user.id(), transactionId);
        TransactionLink link = links.findForTransaction(user.id(), transactionId, linkId)
                .orElseThrow(() -> new NotFoundException("Link not found."));
        links.delete(link);
        if (PAIRING.contains(link.getLinkType())) {
            Transaction debit = transactionService.requireOwned(user.id(), link.getFromTransactionId());
            Transaction credit = transactionService.requireOwned(user.id(), link.getToTransactionId());
            debit.setTransactionType(TransactionType.EXPENSE);
            debit.setCategoryId(null);
            credit.setTransactionType(TransactionType.INCOME);
            credit.setCategoryId(null);
        }
    }

    private TransactionLink pair(CurrentUser user, Transaction debit, Transaction credit, LinkType linkType) {
        if (links.isLinked(debit.getId()) || links.isLinked(credit.getId())) {
            throw new ConflictException("One of these transactions is already linked. Unlink it first.");
        }
        if (debit.getAccountId().equals(credit.getAccountId())) {
            throw new BadRequestException("Both sides of a " + linkType + " must be on different accounts.");
        }
        if (debit.getAmount().compareTo(credit.getAmount()) != 0) {
            throw new BadRequestException("Both sides of a " + linkType + " must have the same amount.");
        }
        if (linkType == LinkType.CARD_PAYMENT) {
            if (accountService.requireOwned(user.id(), credit.getAccountId()).getAccountType()
                    != AccountType.CREDIT_CARD) {
                throw new BadRequestException("The CREDIT side of a card payment must be on a CREDIT_CARD account.");
            }
            if (accountService.requireOwned(user.id(), debit.getAccountId()).getAccountType()
                    == AccountType.CREDIT_CARD) {
                throw new BadRequestException("A card bill must be paid from a non-card account.");
            }
        }
        TransactionType type = linkType == LinkType.TRANSFER ? TransactionType.TRANSFER : TransactionType.CARD_PAYMENT;
        String categoryKey = linkType == LinkType.TRANSFER ? DefaultCategories.TRANSFERS : DefaultCategories.CARD_PAYMENTS;
        UUID categoryId = categoryService.findSystem(user.id(), categoryKey).map(Category::getId).orElse(null);
        for (Transaction leg : new Transaction[] {debit, credit}) {
            leg.setTransactionType(type);
            leg.setCategoryId(categoryId);
        }
        return new TransactionLink(user.id(), debit.getId(), credit.getId(), linkType);
    }

    private TransactionLink refund(Transaction original, Transaction refund) {
        if (original.getTransactionType() != TransactionType.EXPENSE) {
            throw new BadRequestException("Only an EXPENSE can be refunded; the DEBIT side is "
                    + original.getTransactionType() + ".");
        }
        if (links.isLinked(refund.getId())) {
            throw new ConflictException("This refund is already linked. Unlink it first.");
        }
        BigDecimal remaining = original.getAmount().subtract(links.refundedAmount(original.getId()));
        if (refund.getAmount().compareTo(remaining) > 0) {
            throw new BadRequestException("Refunds would exceed the original amount. Remaining refundable: "
                    + remaining.setScale(2).toPlainString() + ".");
        }
        refund.setTransactionType(TransactionType.REFUND);
        refund.setCategoryId(original.getCategoryId());
        return new TransactionLink(original.getUserId(), original.getId(), refund.getId(), LinkType.REFUND);
    }
}
