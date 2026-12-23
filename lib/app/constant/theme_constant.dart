import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:perumahan/app/constant/color_const.dart';

ThemeData lightTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF176B55),
    primary: const Color(0xFF176B55),
    secondary: const Color(0xFF176B55),
    surface: Colors.white,
    surfaceTint: Colors.transparent,
  ),
  cardTheme: CardThemeData(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  ),
  checkboxTheme: CheckboxThemeData(
    checkColor: WidgetStatePropertyAll(ColorConst.primaryColor),
    fillColor: WidgetStatePropertyAll(ColorConst.white),
    side: BorderSide(color: ColorConst.textBlack),
  ),
  tabBarTheme: TabBarThemeData(
      indicatorColor: ColorConst.lightGreen,
      overlayColor: WidgetStatePropertyAll(ColorConst.lightGreen),
      labelStyle:
          TextStyle(fontWeight: FontWeight.bold, color: ColorConst.textBlack),
      unselectedLabelStyle:
          TextStyle(color: ColorConst.lightGreen, fontWeight: FontWeight.bold)),
  switchTheme: SwitchThemeData(
    overlayColor: WidgetStatePropertyAll(ColorConst.primaryColor),
    trackColor: WidgetStatePropertyAll(ColorConst.lightGreen),
    trackOutlineColor: const WidgetStatePropertyAll(Colors.white),
    thumbColor: const WidgetStatePropertyAll(Colors.white),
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
  dialogTheme: DialogThemeData(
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
  fontFamily: 'Roboto',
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
  scaffoldBackgroundColor: const Color(0xFFF6F8F7),
);

ThemeData darkTheme = ThemeData(brightness: Brightness.dark);
