import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:perumahan/app/constant/color_const.dart';

ThemeData lightTheme = ThemeData(
  cupertinoOverrideTheme:
      MaterialBasedCupertinoThemeData(materialTheme: ThemeData()),
  checkboxTheme: CheckboxThemeData(
    checkColor: WidgetStatePropertyAll(ColorConst.primaryColor),
    fillColor: WidgetStatePropertyAll(ColorConst.white),
    side: BorderSide(color: ColorConst.textBlack),
  ),
  tabBarTheme: TabBarTheme(
      indicatorColor: ColorConst.lightGreen,
      overlayColor: WidgetStatePropertyAll(ColorConst.lightGreen),
      labelStyle:
          TextStyle(fontWeight: FontWeight.bold, color: ColorConst.textBlack),
      unselectedLabelStyle:
          TextStyle(color: ColorConst.lightGreen, fontWeight: FontWeight.bold)),
  switchTheme: SwitchThemeData(
    overlayColor: WidgetStatePropertyAll(ColorConst.primaryColor),
    trackColor: WidgetStatePropertyAll(ColorConst.lightGreen),
    trackOutlineColor: WidgetStatePropertyAll(Colors.white),
    thumbColor: WidgetStatePropertyAll(Colors.white),
  ),
  appBarTheme: AppBarTheme(
    backgroundColor: ColorConst.white,
    iconTheme: IconThemeData(color: ColorConst.primaryColor, size: 20.h),
    actionsIconTheme: IconThemeData(color: ColorConst.primaryColor),
    toolbarHeight: 50.h,
    surfaceTintColor: Colors.white,
    centerTitle: false,
  ),
  datePickerTheme: DatePickerThemeData(
    backgroundColor: Colors.white,
    todayBackgroundColor: WidgetStatePropertyAll(ColorConst.primaryColor),
    rangeSelectionBackgroundColor: ColorConst.primaryColor,
    todayBorder: BorderSide(color: ColorConst.primaryColor),
    headerBackgroundColor: ColorConst.white,
    rangePickerBackgroundColor: ColorConst.primaryColor,
    surfaceTintColor: ColorConst.white,
    rangePickerSurfaceTintColor: ColorConst.white,
    todayForegroundColor: WidgetStatePropertyAll(ColorConst.white),
    rangePickerHeaderForegroundColor: ColorConst.primaryColor,
    rangeSelectionOverlayColor: WidgetStatePropertyAll(ColorConst.primaryColor),
    inputDecorationTheme: InputDecorationTheme(
      focusColor: ColorConst.primaryColor,
      fillColor: ColorConst.primaryColor,
      filled: true,
      focusedBorder: const OutlineInputBorder(
        borderSide: BorderSide(
          color: Colors.blue,
        ),
      ),
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    ),
  ),
  useMaterial3: true,
  dialogTheme: DialogTheme(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    ),
  ),
  brightness: Brightness.light,
  primaryColor: ColorConst.primaryColor,
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: ColorConst.primaryColor,
  ),
  radioTheme: RadioThemeData(
    fillColor: WidgetStatePropertyAll(ColorConst.lightGreen),
  ),
  textSelectionTheme: TextSelectionThemeData(
    cursorColor: ColorConst.primaryColor,
    selectionHandleColor: ColorConst.textBluePrimary,
    selectionColor: ColorConst.textBluePrimary,
  ),
  progressIndicatorTheme:
      ProgressIndicatorThemeData(color: ColorConst.primaryColor),
  textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
    foregroundColor: ColorConst.textBluePrimary,
  )),
  fontFamily: GoogleFonts.roboto().fontFamily,
  buttonTheme: const ButtonThemeData(textTheme: ButtonTextTheme.normal),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      minimumSize: Size(double.infinity, 45.h), // Ukuran minimum
      maximumSize:
          Size(double.infinity, 50.h), // Batasi ukuran maksimum (opsional)
      foregroundColor: ColorConst.white,
      backgroundColor: ColorConst.primaryColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(5.0),
      ),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    isDense: true,
    filled: true,
    focusColor: ColorConst.primaryColor,
    border: OutlineInputBorder(
      borderSide: BorderSide(color: ColorConst.borderSideColor),
      borderRadius: BorderRadius.circular(10),
    ),
    floatingLabelStyle: const TextStyle(color: Colors.black),
    focusedBorder: OutlineInputBorder(
      borderSide: BorderSide(
        color: ColorConst.primaryColor,
      ),
    ),
  ),
  scaffoldBackgroundColor: ColorConst.backgroundSoftGrey,
);

ThemeData darkTheme = ThemeData(brightness: Brightness.dark);
