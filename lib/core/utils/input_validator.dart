/// Centralized input validation for EJBL Bigasan.
///
/// Enforces required/length/numeric bounds and blocks foul words (English &
/// Filipino/Tagalog) and gibberish/keyboard-mash entries while allowing
/// legitimate Philippine rice-store terminology, codes, and abbreviations.
class InputValidator {
  InputValidator._();

  // Whole-word foul terms (English + Filipino/Tagalog/Bisaya).
  // Checked against normalized tokens to avoid false positives on benign words.
  static const Set<String> _foulWords = {
    // English
    'fuck', 'fucker', 'fucking', 'fucked', 'fck', 'fuk', 'fvck', 'fack',
    'motherfucker',
    'mf', 'mofo', 'shit', 'shitty', 'bullshit', 'bitch', 'bitches', 'asshole',
    'bastard', 'cunt', 'dick', 'dickhead', 'pussy', 'whore', 'slut', 'cock',
    'crap', 'wtf', 'stfu', 'nigger', 'nigga', 'faggot', 'retard', 'retarded',
    'dumbass', 'jackass', 'douche', 'douchebag', 'prick', 'twat', 'wanker',
    // Filipino / Tagalog / Bisaya
    'puta', 'putangina', 'putang', 'tangina', 'tanginamo', 'tanginang',
    'potangina', 'pota', 'kingina', 'ngina', 'gago', 'gaga', 'gagu',
    'tarantado', 'tarantada', 'tanga', 'bobo', 'bubo', 'ulol', 'ulul',
    'inutil', 'pakyu', 'pakyo', 'pakshet', 'paksit', 'lintik', 'leche',
    'letse', 'hinayupak', 'kupal', 'burat', 'tite', 'titi', 'puke', 'puki',
    'kantot', 'kantutan', 'jakol', 'pokpok', 'siraulo', 'bwisit', 'buwisit',
    'punyeta', 'pucha', 'putcha', 'yawa', 'piste', 'pisti', 'giatay', 'atay',
    'buang', 'bogo', 'bilat', 'oten', 'utin', 'hayop', 'hayup',
  };

  // Multi-word foul phrases (checked on space-normalized lowercase text).
  static const List<String> _foulPhrases = [
    'putang ina',
    'tang ina',
    'potang ina',
    'hayop ka',
    'animal ka',
    'son of a bitch',
    'fuck you',
    'fuck off',
    'eat shit',
    'piece of shit',
  ];

  // Known keyboard-mash sequences (4+ consecutive keys on QWERTY rows/columns).
  static const List<String> _keyboardMashes = [
    'qwerty', 'wertyu', 'ertyui', 'rtyuio', 'tyuiop',
    'qwer', 'wert', 'erty', 'rtyu', 'tyui', 'yuio', 'uiop',
    'asdf', 'sdfg', 'dfgh', 'fghj', 'ghjk', 'hjkl',
    'zxcv', 'xcvb', 'cvbn', 'vbnm',
    'qazw', 'wsxe', 'edcr', 'rfvt', 'tgby', 'yhnu', 'ujmi',
    'poiu', 'oiuy', 'iuyt', 'uytr', 'ytre', 'trew', 'rewq',
    'lkjh', 'kjhg', 'jhgf', 'hgfd', 'gfds', 'fdsa',
    'mnbv', 'nbvc', 'bvcx', 'vcxz',
  ];

  // Exact short gibberish / keyboard-mash tokens (not real business words).
  static const Set<String> _gibberishTokens = {
    'asd', 'sdf', 'dfg', 'fgh', 'ghj', 'hjk', 'jkl',
    'dsa', 'fds', 'gfd', 'hgf', 'jhg', 'kjh', 'lkj',
    'qwe', 'wer', 'ert', 'rty', 'tyu', 'yui', 'uio', 'iop',
    'zxc', 'xcv', 'cvb', 'vbn', 'bnm',
    'awd', 'daw', 'wasd', 'qaz', 'wsx', 'edc', 'rfv', 'tgb', 'yhn', 'ujm',
    'asda', 'sada', 'dasa', 'dsad', 'asds', 'sads', 'fsda', 'dsaf', 'sdfa',
    'blah', 'bleh', 'hehe', 'haha', 'hoho', 'jaja', 'keke', 'asdfg',
  };

  // Legitimate words with low unique-letter counts or home-row-only letters.
  static const Set<String> _gibberishExemptWords = {
    'banana', 'papaya', 'salads', 'cassava', 'alfalfa',
  };

  // Legitimate short/consonant business & rice codes exempt from vowel checks.
  static const Set<String> _allowedBusinessTokens = {
    'ejbl', 'bir', 'gl', 'crj', 'cdj', 'gj', 'si', 'nsi', 'or', 'dr', 'po',
    'tin', 'rdo', 'php', 'kg', 'kgs', 'pcs', 'bpi', 'bdo', 'gcash', 'maya',
    'instapay', 'pesonet', 'opex', 'cogs', 'ar', 'ap', 'pos', 'fifo',
    'cp', 'mc', 'ph', 'dn', 'sc', 'c4', 'rc', 'ns', 'jr', 'sr', 'st', 'blk',
    'brgy', 'ph5e', 'own', 'draw', 'ref', 'inv', 'no', 'mgr', 'inc', 'corp',
    'opc', 'ltd', 'co', 'ave', 'rd', 'ext', 'subd', 'lot',
  };

  // Letter pairs that practically never occur in English or Filipino words.
  static const List<String> _impossibleBigrams = [
    'jq', 'qj', 'qx', 'qz', 'vx', 'vz', 'wx', 'xj', 'xq', 'xz',
    'yj', 'jy', 'jz', 'zj', 'fg', 'fj', 'fk', 'fv', 'fx', 'fz',
    'jf', 'jg', 'jk', 'jl', 'jm', 'jn', 'jp', 'jr', 'js', 'jt', 'jv', 'jw', 'jx',
    'cj', 'cv', 'cx', 'cz', 'gx', 'gz', 'hx', 'hz', 'kj', 'kx', 'kz',
    'mx', 'mz', 'px', 'pz', 'bk', 'bx', 'bz', 'dx', 'dz',
    'vb', 'vc', 'vd', 'vf', 'vg', 'vh', 'vj', 'vk', 'vm', 'vn', 'vp', 'vq', 'vr', 'vs', 'vt', 'vw',
    'xb', 'xd', 'xf', 'xg', 'xh', 'xk', 'xl', 'xm', 'xn', 'xr', 'xv', 'xw',
    'zf', 'zg', 'zk', 'zm', 'zp', 'zq', 'zr', 'zv', 'zw', 'zx',
    'qf', 'qg', 'qk', 'qp', 'qv', 'qw',
  ];

  static final RegExp _emailRegex =
      RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');
  static final RegExp _codeRegex = RegExp(r'^[A-Za-z0-9][A-Za-z0-9\-_/.# ]*$');
  static final RegExp _repeatedLetterRegex = RegExp(r'([a-z])\1{2,}');
  static final RegExp _repeatedCharRegex = RegExp(r'(.)\1{3,}');
  static final RegExp _repeatedPairRegex = RegExp(r'([a-z]{2,3})\1{2,}');
  static final RegExp _exactRepeatWordRegex = RegExp(r'^([a-z]{2,4})\1+$');
  static final RegExp _asdfOnlyRegex = RegExp(r'^[asdf]{4,}$');
  static final RegExp _homeRowOnlyRegex = RegExp(r'^[asdfghjkl]{6,}$');
  static final RegExp _bottomRowOnlyRegex = RegExp(r'^[zxcvbnm]{4,}$');
  static final RegExp _nonVowelClusterRegex = RegExp(r'[^aeiou]{5,}');
  static final RegExp _strictVowelRegex = RegExp(r'[aeiou]');

  /// Normalizes leetspeak and repeated letters for profanity inspection.
  static String _normalizeForProfanity(String input) {
    final lower = input.toLowerCase();
    final leet = lower
        .replaceAll('@', 'a')
        .replaceAll('4', 'a')
        .replaceAll('3', 'e')
        .replaceAll('1', 'i')
        .replaceAll('!', 'i')
        .replaceAll('0', 'o')
        .replaceAll(r'$', 's')
        .replaceAll('5', 's')
        .replaceAll('7', 't');
    // Collapse 3+ repeated letters down to 1 (e.g., fuuuuck -> fuck, puuuuta -> puta)
    return leet.replaceAllMapped(RegExp(r'([a-z])\1{2,}'), (m) => m.group(1)!);
  }

  /// Returns true if [input] contains English or Filipino foul words.
  static bool containsFoulWords(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return false;

    final candidates = <String>[
      trimmed.toLowerCase().replaceAll(RegExp(r'[^a-z]+'), ' ').trim(),
      _normalizeForProfanity(trimmed).replaceAll(RegExp(r'[^a-z]+'), ' ').trim(),
    ];

    for (final spaced in candidates) {
      if (spaced.isEmpty) continue;

      for (final phrase in _foulPhrases) {
        if (spaced.contains(phrase)) return true;
      }

      final words = spaced.split(RegExp(r'\s+'));
      for (final w in words) {
        if (_foulWords.contains(w)) return true;
        // Also check collapsing double letters (e.g., "puutta" -> "puta")
        final dedup =
            w.replaceAllMapped(RegExp(r'([a-z])\1+'), (m) => m.group(1)!);
        if (dedup.length >= 4 && _foulWords.contains(dedup)) return true;
      }
    }

    return false;
  }

  /// Returns true if [input] appears to be keyboard mash, symbol spam, or gibberish.
  static bool isGibberish(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return false;

    final lower = trimmed.toLowerCase();

    // 1. Must contain at least one letter (rejects symbol-only like "@@@###" or "---")
    final lettersOnly = lower.replaceAll(RegExp(r'[^a-z]'), '');
    if (lettersOnly.isEmpty) return true;

    // 2. Reject 3+ repeated identical letters (e.g., "aaa", "heeeey") or 4+ repeated chars
    if (_repeatedLetterRegex.hasMatch(lower) ||
        _repeatedCharRegex.hasMatch(lower)) {
      return true;
    }

    // 3. Reject keyboard row/column mashes (e.g., "asdfgh", "qwerty", "zxcvb")
    for (final mash in _keyboardMashes) {
      if (lower.contains(mash)) return true;
    }

    // 4. Reject repeated short pattern spam (e.g., "ababab", "hahaha", "blablabla")
    if (_repeatedPairRegex.hasMatch(lettersOnly)) return true;

    // 5. Token-level linguistic sanity checks
    final tokens = lower
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.isNotEmpty)
        .toList();

    for (final token in tokens) {
      if (_allowedBusinessTokens.contains(token)) continue;
      if (_gibberishExemptWords.contains(token)) continue;

      final alpha = token.replaceAll(RegExp(r'[^a-z]'), '');
      if (alpha.isEmpty) continue;

      // Exact short keyboard-mash / nonsense tokens (e.g., "asd", "qwe", "dsad")
      if (_gibberishTokens.contains(alpha)) return true;

      // Repeated chunk words (e.g., "asdasd", "qweqwe", "awdawd", "blabla")
      if (alpha.length >= 6 && _exactRepeatWordRegex.hasMatch(alpha)) {
        return true;
      }

      // Single-cluster / single-row keyboard mashes (e.g., "dsadasas", "laksjd", "zxcvbn")
      if (_asdfOnlyRegex.hasMatch(alpha)) return true;
      if (_homeRowOnlyRegex.hasMatch(alpha)) return true;
      if (_bottomRowOnlyRegex.hasMatch(alpha)) return true;

      // Very low unique-character diversity on 6+ letter words (e.g., "dsadasas", "sadasd")
      final uniqueLetters = alpha.split('').toSet().length;
      if (alpha.length >= 6 && uniqueLetters <= 3) return true;

      // 5+ consecutive non-vowel letters (e.g., "myjyrfg", "bcdfgh", "xkcdz")
      if (_nonVowelClusterRegex.hasMatch(alpha)) return true;

      // 4+ letter word with zero real vowels a/e/i/o/u (e.g., "myjyrfg", "sdfg", "kjsd")
      if (alpha.length >= 4 && !_strictVowelRegex.hasMatch(alpha)) return true;

      // Impossible English/Filipino letter pairs (random letter spam like "myjyrfg", "ajfkg")
      for (final bigram in _impossibleBigrams) {
        if (alpha.contains(bigram)) return true;
      }
    }

    return false;
  }

  /// Validates general descriptive text (descriptions, reasons, addresses, notes).
  static String? validateText(
    String? value, {
    required String fieldName,
    bool required = true,
    int minLength = 2,
    int maxLength = 200,
  }) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return required ? '$fieldName is required.' : null;
    }
    if (trimmed.length < minLength) {
      return '$fieldName must be at least $minLength characters.';
    }
    if (trimmed.length > maxLength) {
      return '$fieldName must be at most $maxLength characters.';
    }
    if (containsFoulWords(trimmed)) {
      return '$fieldName contains inappropriate language.';
    }
    if (isGibberish(trimmed)) {
      return 'Please enter a valid, readable $fieldName.';
    }
    return null;
  }

  /// Validates a person, staff, supplier, rice variety, or business name.
  static String? validateName(
    String? value, {
    required String fieldName,
    bool required = true,
    int minLength = 2,
    int maxLength = 80,
  }) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return required ? '$fieldName is required.' : null;
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(trimmed)) {
      return '$fieldName must contain letters.';
    }
    return validateText(
      trimmed,
      fieldName: fieldName,
      required: required,
      minLength: minLength,
      maxLength: maxLength,
    );
  }

  /// Validates short alphanumeric codes (rice code, invoice no., payment ref).
  static String? validateCode(
    String? value, {
    required String fieldName,
    bool required = true,
    int minLength = 2,
    int maxLength = 40,
  }) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return required ? '$fieldName is required.' : null;
    }
    if (trimmed.length < minLength) {
      return '$fieldName must be at least $minLength characters.';
    }
    if (trimmed.length > maxLength) {
      return '$fieldName must be at most $maxLength characters.';
    }
    if (!_codeRegex.hasMatch(trimmed)) {
      return '$fieldName contains invalid characters.';
    }
    if (containsFoulWords(trimmed)) {
      return '$fieldName contains inappropriate language.';
    }
    if (_repeatedCharRegex.hasMatch(trimmed.toLowerCase())) {
      return 'Please enter a valid $fieldName.';
    }
    final lower = trimmed.toLowerCase();
    for (final mash in _keyboardMashes) {
      if (lower.contains(mash)) {
        return 'Please enter a valid $fieldName.';
      }
    }
    return null;
  }

  /// Validates an email address and blocks foul words.
  static String? validateEmail(String? value, {bool required = true}) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return required ? 'Email address is required.' : null;
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address.';
    }
    if (containsFoulWords(trimmed)) {
      return 'Email address contains inappropriate language.';
    }
    return null;
  }

  /// Validates a Philippine mobile or landline phone number.
  static String? validatePhone(String? value, {bool required = true}) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return required ? 'Phone number is required.' : null;
    }
    if (containsFoulWords(trimmed)) {
      return 'Phone number contains invalid text.';
    }
    if (!RegExp(r'^[0-9+\-\s()]+$').hasMatch(trimmed)) {
      return 'Phone number may only contain digits, +, -, spaces, or ().';
    }
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7 || digits.length > 15) {
      return 'Please enter a valid phone number (7–15 digits).';
    }
    // Reject all-identical digits like 00000000000 or 11111111111
    if (RegExp(r'^(\d)\1+$').hasMatch(digits)) {
      return 'Please enter a valid phone number.';
    }
    return null;
  }

  /// Validates a strictly positive numeric value (> 0).
  static String? validatePositiveNumber(
    String? value, {
    required String fieldName,
    double max = 100000000,
  }) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return '$fieldName is required.';
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      return '$fieldName must be a valid number.';
    }
    if (parsed <= 0) {
      return '$fieldName must be greater than 0.';
    }
    if (parsed > max) {
      return '$fieldName exceeds the maximum allowed value.';
    }
    return null;
  }

  /// Validates a non-negative numeric value (>= 0).
  static String? validateNonNegativeNumber(
    String? value, {
    required String fieldName,
    bool required = false,
    double max = 100000000,
  }) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return required ? '$fieldName is required.' : null;
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      return '$fieldName must be a valid number.';
    }
    if (parsed < 0) {
      return '$fieldName cannot be negative.';
    }
    if (parsed > max) {
      return '$fieldName exceeds the maximum allowed value.';
    }
    return null;
  }
}
