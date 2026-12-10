import 'dart:math' show min;

/// How well [query] matches [text], ignoring case: 0 when a word of [text]
/// starts with it, 1 when [text] contains it elsewhere, 2 for a near match,
/// or null for no match. An empty query matches everything with 0.
///
/// A near match allows one typo, or two when the query has 8 or more
/// characters. Queries under 4 characters must match exactly. A typo is a
/// missing, extra, wrong or swapped character.
int? matchRank(String query, String text) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return 0;
  final t = text.toLowerCase();
  final words = [
    for (final word in t.split(_separators))
      if (word.isNotEmpty) word,
  ];
  if (t.startsWith(q) || words.any((word) => word.startsWith(q))) return 0;
  if (t.contains(q)) return 1;
  final allowed = q.length >= 8
      ? 2
      : q.length >= 4
      ? 1
      : 0;
  if (allowed == 0) return null;
  for (final candidate in [t, ...words]) {
    final head = candidate.length > q.length
        ? candidate.substring(0, q.length)
        : candidate;
    if (_typos(q, head) <= allowed || _typos(q, candidate) <= allowed) {
      return 2;
    }
  }
  return null;
}

final _separators = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// The optimal string alignment distance between [a] and [b]: insertions,
/// deletions, substitutions and swaps of neighbors each count once.
int _typos(String a, String b) {
  final d = [
    for (var i = 0; i <= a.length; i++)
      [for (var j = 0; j <= b.length; j++) i == 0 ? j : (j == 0 ? i : 0)],
  ];
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var best = min(min(d[i - 1][j], d[i][j - 1]) + 1, d[i - 1][j - 1] + cost);
      if (i > 1 &&
          j > 1 &&
          a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) &&
          a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
        best = min(best, d[i - 2][j - 2] + 1);
      }
      d[i][j] = best;
    }
  }
  return d[a.length][b.length];
}

/// The items whose text matches [query], best first: word starts, then any
/// part, then near matches, each kept in its original order.
List<T> rankMatches<T>(
  String query,
  List<T> items,
  String Function(T item) textOf,
) {
  final ranked = [
    for (final (i, item) in items.indexed)
      if (matchRank(query, textOf(item)) case final rank?)
        (rank: rank, order: i, item: item),
  ]..sort((a, b) => a.rank != b.rank ? a.rank - b.rank : a.order - b.order);
  return [for (final entry in ranked) entry.item];
}
