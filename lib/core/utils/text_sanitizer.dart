/// Converts typographic Unicode characters that many PDF fonts can't draw
/// (non-breaking hyphens, curly quotes, special spaces) into plain ASCII.
class TextSanitizer {
  TextSanitizer._();

  static const Map<String, String> _replacements = {
    // Hyphens and dashes
    '\u2010': '-', // hyphen
    '\u2011': '-', // non-breaking hyphen (the one in your log)
    '\u2012': '-', // figure dash
    '\u2013': '-', // en dash
    '\u2014': '-', // em dash
    '\u2015': '-', // horizontal bar
    '\u2212': '-', // minus sign
    // Special spaces
    '\u00A0': ' ',
    '\u2007': ' ',
    '\u2008': ' ',
    '\u2009': ' ',
    '\u200A': ' ',
    '\u202F': ' ', // narrow no-break space
    // Curly quotes and ellipsis
    '\u2018': "'",
    '\u2019': "'",
    '\u201C': '"',
    '\u201D': '"',
    '\u2026': '...',
    // Invisible characters
    '\u200B': '',
    '\u200C': '',
    '\u200D': '',
    '\u2060': '',
    '\uFEFF': '',
  };

  static String normalize(String input) {
    var out = input;
    _replacements.forEach((from, to) {
      out = out.replaceAll(from, to);
    });
    return out;
  }
}