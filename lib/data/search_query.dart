// FTS5 has its own query syntax, so input is tokenized and quoted, never passed raw.
List<String> parseQueryTokens(String query) {
  final tokens = <String>[];
  for (final raw in query.trim().split(RegExp(r'\s+'))) {
    if (raw.isEmpty) continue;
    for (final part in raw.split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))) {
      if (part.isNotEmpty) tokens.add(part.toLowerCase());
    }
  }
  return tokens;
}

String buildFtsMatch(List<String> tokens) {
  final parts = <String>[];
  for (var i = 0; i < tokens.length; i++) {
    final escaped = tokens[i].replaceAll('"', '""');
    final isLast = i == tokens.length - 1;
    parts.add(isLast ? '"$escaped"*' : '"$escaped"');
  }
  return parts.join(' ');
}
