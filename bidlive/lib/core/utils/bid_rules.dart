// lib/core/utils/bid_rules.dart

/// IPL-inspired tiered fixed bid increment ladder.
class BidRules {
  static double nextIncrement(double currentBid) {
    if (currentBid < 100) return 5;
    if (currentBid < 500) return 25;
    if (currentBid < 2000) return 50;
    if (currentBid < 10000) return 100;
    return 250;
  }

  static double minimumNextBid(double currentBid) {
    return ((currentBid + nextIncrement(currentBid)) * 100).round() / 100;
  }

  static String tierLabel(double currentBid) {
    if (currentBid < 100) return 'Starter Tier';
    if (currentBid < 500) return 'Mid Tier';
    if (currentBid < 2000) return 'Pro Tier';
    if (currentBid < 10000) return 'Marquee Tier';
    return 'Elite Tier';
  }

  static List<double> quickBidOptions(double currentBid) {
    final step = nextIncrement(currentBid);
    final minBid = minimumNextBid(currentBid);
    return [
      minBid,
      minBid + step,
      minBid + (step * 2),
      minBid + (step * 4),
    ];
  }
}
