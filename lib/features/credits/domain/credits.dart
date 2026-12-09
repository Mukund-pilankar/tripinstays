class CreditTxn {
  final DateTime at;
  final int delta; // +purchase, -usage
  final String note;
  const CreditTxn(this.at, this.delta, this.note);
}

class CreditWallet {
  final int balance;
  final List<CreditTxn> history;
  const CreditWallet(this.balance, this.history);
}

class CreditPack {
  final String id;
  final int credits, priceInr;
  const CreditPack(this.id, this.credits, this.priceInr);
}

/// Credits per message by category (from API pricing config).
class CreditPricing {
  final int marketing, utility;
  const CreditPricing({this.marketing = 1, this.utility = 0});
  int estimate({required int recipients, required bool marketing}) => recipients * (marketing ? this.marketing : utility);
}

/// Bulk sends are blocked when the estimate exceeds the balance.
bool canAfford(CreditWallet w, int estimate) => w.balance >= estimate;
