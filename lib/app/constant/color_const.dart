import 'package:flutter/material.dart';

class ColorConst {
  static Color white = hexToColor('#FFFFFF');
  static Color green = hexToColor('#3D6839');
  static Color whiteSoft = hexToColor('#F7F7F7');
  static Color whiteContainerTidakHadir = hexToColor('#F5F5F5');
  static Color textBlack = hexToColor('#000000');
  static Color redColor = hexToColor('#FF0101');
  static Color orangeColor = hexToColor('#FA6926');
  static Color pindahMandoranColor = hexToColor('#F9F0EB');
  static Color greyColor = hexToColor('#D9D9D9');
  static Color setStatusColor = hexToColor('#E9F6EB');
  static Color textGreyFieldEmpty = hexToColor('#7d7d7d');
  static Color softGrey = hexToColor('#d5d5d5');
  static Color textBluePrimary = hexToColor('#0067C5');
  static Color iconLightBlueColor = hexToColor('#3598EC');
  static Color cMediumBlack = const Color.fromRGBO(130, 130, 130, 1);
  static Color cSoftBlackColor = const Color.fromARGB(255, 240, 240, 240);
  static Color backgroundSoftGrey = hexToColor("#EDEDEE");
  static Color purpleColorSinkron = hexToColor("#C400FF");
  static Color borderSideColor = hexToColor('#9E9E9E');
  static Color primaryColor = hexToColor('#116834');
  static Color lightGreen = hexToColor('#4AAD4C');
  static Color greyConfirmation = hexToColor('#EAEAEB');
  static Color themeColor = const Color(
    0XFFF5F5F6,
  );

  // Main Color #2
  static const Color onPrimary = Color(0xFF198769);
  static const Color iconPrimaryColor = Color(0xFF116834);
  static const Color primaryVariant = Color(0xFF499F7A);
  static const Color secondary = Color(0xFFB3D8A8);
  static const Color tertiaryColor = Color(0xFFFBFFE4);
  static const Color primaryContainer = Color(0xFFA3DAC9);

  //background color
  static const Color surfaceContainerColor = Color(0xFFF9FAFC);
  static const Color surfaceColor = Color(0xFFF5F5F5);
  static const Color onSurfaceColor = Color(0xFF1D1B20);
  static const Color onSurfaceVariantColor = Color(0xFF514E54);
  static const Color surfaceBrightColor = Color(0xFFFFFFFF);
  static const Color transparent = Colors.transparent;

  //outline color
  static const Color outlineColor = Color(0xFF79747E);
  static const Color outlineVariantColor = Color(0xFFCAC4D0);
}

double defaultRadius = 5.0;
double defaultPaddingPage = 15.0;
double defaultMargin = 24.0;

FontWeight lightText = FontWeight.w300;
FontWeight regulerText = FontWeight.w400;
FontWeight mediumText = FontWeight.w500;
FontWeight semiBoldText = FontWeight.w600;
FontWeight boldText = FontWeight.w700;
FontWeight extraBoldText = FontWeight.w800;
FontWeight superBoldText = FontWeight.w900;

Color hexToColor(String hex) {
  assert(RegExp(r'^#([0-9a-fA-F]{6})|([0-9a-fA-F]{8})$').hasMatch(hex));

  return Color(int.parse(hex.substring(1), radix: 16) + (hex.length == 7 ? 0xFF000000 : 0x00000000));
}

Color getStatusColor(String status) {
  status = status.toUpperCase();
  if ([
    "SIO",
    "SIH",
    "P1",
    "P4",
    "SIT",
    "S2",
    "P4-04",
    "P4-07",
    "P4-09",
    "P4-03",
    "P4-02",
    "P4-05",
    "P4-01",
    "P4-06",
    "P4-08",
    "P4-10"
  ].contains(status)) {
    return ColorConst.purpleColorSinkron;
  }

  if (["H", "C"].contains(status)) return ColorConst.iconLightBlueColor;

  if (["PA"].contains(status)) return ColorConst.iconLightBlueColor;

  if (["T", "R"].contains(status)) return ColorConst.textGreyFieldEmpty;

  if (["H2", "H1"].contains(status)) return ColorConst.orangeColor;

  if (["M", "H1"].contains(status)) return ColorConst.redColor;

  return ColorConst.purpleColorSinkron;
}
