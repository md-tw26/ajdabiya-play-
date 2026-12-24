/// What a shared link points at.
enum LinkKind {
  post('p'),
  match('m'),
  venue('v'),
  tournament('t'),
  person('u');

  const LinkKind(this.letter);

  /// The first part of the address: `/p/…` is a post, `/u/…` a person.
  final String letter;
}

final RegExp _place = RegExp(r'^/([pmvtu])/([A-Za-z0-9_.-]+)/?$');

/// Reads the item out of a link: `ajdabiyaplay://open/p/ID` from the button on a
/// shared page, `https://…/p/ID`, or only `/p/ID`. Null for anything else.
(LinkKind, String)? readLink(String address) {
  final Uri? uri = Uri.tryParse(address.trim());
  final RegExpMatch? m = uri == null ? null : _place.firstMatch(uri.path);
  if (m == null) {
    return null;
  }
  return (LinkKind.values.firstWhere((LinkKind k) => k.letter == m.group(1)), m.group(2)!);
}
