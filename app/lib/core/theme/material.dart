// The single switch that decides where Material comes from.
//
// It MUST match what the rest of the app imports: Material's classes in
// `material_ui` and in `flutter/material.dart` are different types, so a
// ThemeData built from one cannot be handed to a MaterialApp from the other.
//
// Flutter 3.47 and later: Material ships as the `material_ui` package, which
// is what `flutter create` sets up (pubspec: `material_ui: ^1.1.0`).
// `package:flutter/material.dart` still works there but is deprecated.
// These files were checked against material_ui 1.11.0.
export 'package:material_ui/material_ui.dart';

// Flutter 3.35 – 3.44, or an app that still imports flutter/material.dart:
// delete the export above and use this one instead.
// export 'package:flutter/material.dart';
