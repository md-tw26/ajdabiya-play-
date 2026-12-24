/// A string in both languages. Plain Dart so data models can hold it.
///
/// In widgets: `bi.of(context)` (see app/l10n.dart).
class Bi {
  const Bi(this.ar, this.en);

  final String ar;
  final String en;

  String pick({required bool arabic}) => arabic ? ar : en;

  @override
  String toString() => ar;
}
