import 'package:flutter/material.dart';

/// Experimental warm editorial colors, used only by Today and Focus.
/// The app theme and its evergreen tokens remain unchanged elsewhere.
@immutable
class EditorialPalette {
  const EditorialPalette({required this.dark});

  final bool dark;

  static EditorialPalette of(BuildContext context) =>
      EditorialPalette(dark: Theme.of(context).brightness == Brightness.dark);

  Color get canvas => Color(dark ? 0xFF1B181D : 0xFFF8F4EC);
  Color get surface => Color(dark ? 0xFF26212B : 0xFFFFFCF6);
  Color get ink => Color(dark ? 0xFFF4ECF2 : 0xFF292631);
  Color get inkMuted => Color(dark ? 0xFFC5B9C7 : 0xFF645B67);
  Color get line => Color(dark ? 0xFF483F4C : 0xFFDDD5C9);
  Color get outline => Color(dark ? 0xFF9D8F9F : 0xFF897D79);
  Color get accent => Color(dark ? 0xFFB9A9E4 : 0xFF56517C);
  Color get accentSoft => Color(dark ? 0xFF352D43 : 0xFFECE8F5);
  Color get onAccent => Color(dark ? 0xFF251A37 : 0xFFFFFCFB);
  Color get accentInk => Color(dark ? 0xFFD7C9F5 : 0xFF4F466F);
  Color get danger => Color(dark ? 0xFFF6ADB5 : 0xFF993F4C);
  Color get dangerSoft => Color(dark ? 0xFF442D35 : 0xFFF3E7E6);
}
