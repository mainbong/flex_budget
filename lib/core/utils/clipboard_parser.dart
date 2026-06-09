class ParsedTransaction {
  final double amount;
  final DateTime date;
  final String category;
  final String memo;

  ParsedTransaction({
    required this.amount,
    required this.date,
    required this.category,
    required this.memo,
  });
}

class ClipboardParser {
  /// Parses Korean credit card SMS/Push notification formats.
  ///
  /// Examples:
  /// - "[Web발신] 신한카드 승인 sher.lock 12,500원 06/02 12:30 일시불 홈플러스"
  /// - "[KB국민카드] 10,000원 승인 06/02 12:30 홈플러스"
  /// - "삼성카드 승인 50,000원 06/02 12:30 가맹점명"
  static ParsedTransaction? parse(String text) {
    try {
      // 1. Extract Amount (looks for e.g. "12,500원" or "10000원")
      final amountRegex = RegExp(r'([\d,]+)\s*원');
      final amountMatch = amountRegex.firstMatch(text);
      if (amountMatch == null) return null;

      final amountStr = amountMatch.group(1)!.replaceAll(',', '');
      final amount = double.tryParse(amountStr);
      if (amount == null) return null;

      // 2. Extract Date (looks for e.g. "06/02" or "6/2")
      final dateRegex = RegExp(r'(\d{1,2})/(\d{1,2})');
      final dateMatch = dateRegex.firstMatch(text);
      DateTime date = DateTime.now();
      if (dateMatch != null) {
        final month = int.parse(dateMatch.group(1)!);
        final day = int.parse(dateMatch.group(2)!);
        // Use current year
        date = DateTime(DateTime.now().year, month, day);
      }

      // 3. Extract Merchant (tries to guess merchant name from the end of string or after card name)
      // Usually the text ends with the merchant name, or it's the last word.
      // Let's clean the string and extract the last non-empty word that is not a date, time, or card keyword.
      final words = text.split(RegExp(r'\s+'));
      String memo = '카드결제';
      if (words.isNotEmpty) {
        // Find a word that is at the end of the text
        // E.g. "일시불 홈플러스" -> "홈플러스"
        final cleanWords = words
            .map((w) => w.trim())
            .where((w) =>
                w.isNotEmpty &&
                !w.contains('원') &&
                !w.contains('/') &&
                !w.contains(':') &&
                !w.contains('승인') &&
                !w.contains('카드') &&
                !w.contains('일시불') &&
                !w.contains('Web발신'))
            .toList();
        if (cleanWords.isNotEmpty) {
          memo = cleanWords.last;
        }
      }

      // Guess category based on merchant or default
      String category = '기타';
      if (memo.contains('식당') || memo.contains('커피') || memo.contains('카페') || memo.contains('스타벅스') || memo.contains('푸드')) {
        category = '식비';
      } else if (memo.contains('택시') || memo.contains('버스') || memo.contains('철도') || memo.contains('주유')) {
        category = '교통비';
      } else if (memo.contains('마트') || memo.contains('홈플러스') || memo.contains('이마트') || memo.contains('편의점') || memo.contains('GS25') || memo.contains('CU')) {
        category = '생활용품';
      }

      return ParsedTransaction(
        amount: amount,
        date: date,
        category: category,
        memo: memo,
      );
    } catch (_) {
      return null;
    }
  }
}
