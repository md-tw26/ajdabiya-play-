// AjdabiyaPlay color system.
// Values mirror the AjdabiyaPlay design system; change them in both places together.
import 'dart:ui' show Color;

/// The raw palette: every swatch the system owns, and nothing else.
///
/// Widgets should not read these directly. Use `Theme.of(context).colorScheme`
/// for Material roles and `context.appColors` for everything else, so that the
/// light theme and future re-tints keep working.
///
/// Reading a ramp: **500 is the exact brand value**. 300 and lighter read as
/// AA text on every dark surface; 700 and darker read as AA text on every
/// light surface. The steps in between are for fills and graphics.
abstract final class AppPalette {
  // ── Brand — exact values from the brand brief ────────────────────────────
  /// Primary Purple. Solid fills, primary actions, outgoing chat bubbles.
  static const Color purple = purple500;

  /// Brand Magenta. Counters and badges: the pink that carries white text.
  static const Color magenta = magenta500;

  /// Brand Pink. Likes and social energy. A graphic color — not for small text.
  static const Color pink = pink500;

  /// Brand Red. The LIVE marker only. Never an error.
  static const Color red = red500;

  /// Brand Orange. Energy: trending, challenges, streaks.
  static const Color orange = orange500;

  /// Brand Yellow. Achievement: ratings, trophies, the captain's armband.
  static const Color yellow = yellow500;

  /// Accent Blue. Verified marks; its tints are the link color.
  static const Color blue = blue500;

  // ── Status — exact values from the brand brief ───────────────────────────
  static const Color success = success500;
  static const Color warning = warning500;
  static const Color error = error500;
  static const Color info = info500;

  // ── Neutrals — the eight dark-theme greys of the brief, plus their light counterparts ──
  static const Color white = neutral0;
  static const Color black = neutral1000;
  static const Color neutral0 = Color(0xFFFFFFFF);
  static const Color neutral50 = Color(0xFFFAFAFA);
  static const Color neutral100 = Color(0xFFF5F5F5);
  static const Color neutral150 = Color(0xFFEFEFEF);
  static const Color neutral200 = Color(0xFFE5E5E5);
  static const Color neutral300 = Color(0xFFDBDBDB);
  static const Color neutral350 = Color(0xFFC7C7C7);
  static const Color neutral400 = Color(0xFFA8A8A8);
  static const Color neutral500 = Color(0xFF737373);
  static const Color neutral600 = Color(0xFF525252);
  static const Color neutral700 = Color(0xFF3A3A3A);
  static const Color neutral750 = Color(0xFF333333);
  static const Color neutral800 = Color(0xFF2A2A2A);
  static const Color neutral850 = Color(0xFF262626);
  static const Color neutral900 = Color(0xFF1C1C1C);
  static const Color neutral950 = Color(0xFF121212);
  static const Color neutral1000 = Color(0xFF000000);

  // ── purple ────────────────────────────────────────────────────────────────
  static const Color purple50 = Color(0xFFFFF3FF);
  static const Color purple100 = Color(0xFFF5DAFF);
  static const Color purple200 = Color(0xFFE4B3FF);
  static const Color purple300 = Color(0xFFC780FE);
  static const Color purple400 = Color(0xFFA45DD9);
  static const Color purple500 = Color(0xFF833AB4); // exact brand value
  static const Color purple600 = Color(0xFF762BA5);
  static const Color purple700 = Color(0xFF671E94);
  static const Color purple800 = Color(0xFF4E1072);
  static const Color purple900 = Color(0xFF370E51);
  static const Color purple950 = Color(0xFF250938);

  // ── magenta ───────────────────────────────────────────────────────────────
  static const Color magenta50 = Color(0xFFFFF3FE);
  static const Color magenta100 = Color(0xFFFFD8EF);
  static const Color magenta200 = Color(0xFFFFADD9);
  static const Color magenta300 = Color(0xFFFB6CB7);
  static const Color magenta400 = Color(0xFFDE519D);
  static const Color magenta500 = Color(0xFFC13584); // exact brand value
  static const Color magenta600 = Color(0xFFAE2074);
  static const Color magenta700 = Color(0xFF990A63);
  static const Color magenta800 = Color(0xFF710046);
  static const Color magenta900 = Color(0xFF500032);
  static const Color magenta950 = Color(0xFF350120);

  // ── pink ──────────────────────────────────────────────────────────────────
  static const Color pink50 = Color(0xFFFFF4F8);
  static const Color pink100 = Color(0xFFFFD9E2);
  static const Color pink200 = Color(0xFFFFB0C2);
  static const Color pink300 = Color(0xFFFF6E97);
  static const Color pink400 = Color(0xFFF8497E);
  static const Color pink500 = Color(0xFFE1306C); // exact brand value
  static const Color pink600 = Color(0xFFCB0D5B);
  static const Color pink700 = Color(0xFFAE0047);
  static const Color pink800 = Color(0xFF7C002F);
  static const Color pink900 = Color(0xFF57001E);
  static const Color pink950 = Color(0xFF380011);

  // ── red ───────────────────────────────────────────────────────────────────
  static const Color red50 = Color(0xFFFFF4F0);
  static const Color red100 = Color(0xFFFFDBD3);
  static const Color red200 = Color(0xFFFFB3A6);
  static const Color red300 = Color(0xFFFF7464);
  static const Color red400 = Color(0xFFFF5245);
  static const Color red500 = Color(0xFFFD1D1D); // exact brand value
  static const Color red600 = Color(0xFFDE0000);
  static const Color red700 = Color(0xFFBB0000);
  static const Color red800 = Color(0xFF840000);
  static const Color red900 = Color(0xFF5B0000);
  static const Color red950 = Color(0xFF3A0000);

  // ── orange ────────────────────────────────────────────────────────────────
  static const Color orange50 = Color(0xFFFFF5EA);
  static const Color orange100 = Color(0xFFFFE7D6);
  static const Color orange200 = Color(0xFFFFD1B7);
  static const Color orange300 = Color(0xFFFFB28B);
  static const Color orange400 = Color(0xFFFF945D);
  static const Color orange500 = Color(0xFFF77737); // exact brand value
  static const Color orange600 = Color(0xFFD55808);
  static const Color orange700 = Color(0xFFB13C00);
  static const Color orange800 = Color(0xFF7F2100);
  static const Color orange900 = Color(0xFF561200);
  static const Color orange950 = Color(0xFF350600);

  // ── yellow ────────────────────────────────────────────────────────────────
  static const Color yellow50 = Color(0xFFFFF6E2);
  static const Color yellow100 = Color(0xFFFFEECA);
  static const Color yellow200 = Color(0xFFFFE2AF);
  static const Color yellow300 = Color(0xFFFFD087);
  static const Color yellow400 = Color(0xFFFFC05C);
  static const Color yellow500 = Color(0xFFFCAF45); // exact brand value
  static const Color yellow600 = Color(0xFFC97F00);
  static const Color yellow700 = Color(0xFF915500);
  static const Color yellow800 = Color(0xFF653800);
  static const Color yellow900 = Color(0xFF442200);
  static const Color yellow950 = Color(0xFF2A1100);

  // ── blue ──────────────────────────────────────────────────────────────────
  static const Color blue50 = Color(0xFFEFF8FF);
  static const Color blue100 = Color(0xFFD4E4FF);
  static const Color blue200 = Color(0xFFACC5FF);
  static const Color blue300 = Color(0xFF789BFF);
  static const Color blue400 = Color(0xFF577AFF);
  static const Color blue500 = Color(0xFF405DE6); // exact brand value
  static const Color blue600 = Color(0xFF344CD4);
  static const Color blue700 = Color(0xFF293DBE);
  static const Color blue800 = Color(0xFF1B2792);
  static const Color blue900 = Color(0xFF111C66);
  static const Color blue950 = Color(0xFF091145);

  // ── success ───────────────────────────────────────────────────────────────
  static const Color success50 = Color(0xFFE2FDE6);
  static const Color success100 = Color(0xFFC5FACE);
  static const Color success200 = Color(0xFF95F4A9);
  static const Color success300 = Color(0xFF54E77F);
  static const Color success400 = Color(0xFF3ED66E);
  static const Color success500 = Color(0xFF22C55E); // exact brand value
  static const Color success600 = Color(0xFF009C36);
  static const Color success700 = Color(0xFF00741F);
  static const Color success800 = Color(0xFF004F0D);
  static const Color success900 = Color(0xFF003302);
  static const Color success950 = Color(0xFF001D00);

  // ── warning ───────────────────────────────────────────────────────────────
  static const Color warning50 = Color(0xFFFFF6E0);
  static const Color warning100 = Color(0xFFFFECC7);
  static const Color warning200 = Color(0xFFFFDCA5);
  static const Color warning300 = Color(0xFFFFC671);
  static const Color warning400 = Color(0xFFFFB132);
  static const Color warning500 = Color(0xFFF59E0B); // exact brand value
  static const Color warning600 = Color(0xFFC67600);
  static const Color warning700 = Color(0xFF925400);
  static const Color warning800 = Color(0xFF663700);
  static const Color warning900 = Color(0xFF452200);
  static const Color warning950 = Color(0xFF2A1100);

  // ── error ─────────────────────────────────────────────────────────────────
  static const Color error50 = Color(0xFFFFF4F1);
  static const Color error100 = Color(0xFFFFDAD5);
  static const Color error200 = Color(0xFFFFB2AA);
  static const Color error300 = Color(0xFFFF736C);
  static const Color error400 = Color(0xFFFF5552);
  static const Color error500 = Color(0xFFEF4444); // exact brand value
  static const Color error600 = Color(0xFFD72930);
  static const Color error700 = Color(0xFFBB0B1E);
  static const Color error800 = Color(0xFF860004);
  static const Color error900 = Color(0xFF5C0003);
  static const Color error950 = Color(0xFF390001);

  // ── info ──────────────────────────────────────────────────────────────────
  static const Color info50 = Color(0xFFEBF9FF);
  static const Color info100 = Color(0xFFCDE5FF);
  static const Color info200 = Color(0xFF9EC9FF);
  static const Color info300 = Color(0xFF5EA0FF);
  static const Color info400 = Color(0xFF4991FF);
  static const Color info500 = Color(0xFF3B82F6); // exact brand value
  static const Color info600 = Color(0xFF266DDF);
  static const Color info700 = Color(0xFF1359C4);
  static const Color info800 = Color(0xFF003B92);
  static const Color info900 = Color(0xFF002663);
  static const Color info950 = Color(0xFF00153F);
}
