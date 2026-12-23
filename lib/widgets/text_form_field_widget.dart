import 'package:flutter/material.dart';
import 'package:perumahan/app/constant/color_const.dart';

class TextFormFieldWidget extends StatelessWidget {
  const TextFormFieldWidget({
    super.key,
    this.controller,
    this.prefix,
    this.suffix,
    this.hintText,
    this.keyboardType,
    this.obscureText = false,
    this.enabled,
    this.readOnly = false,
    this.padding = 0,
    this.onTap,
    this.width,
    this.textAlign = TextAlign.start,
    this.validator,
    this.autofillHints,
    this.textInputAction,
    this.onFieldSubmitted,
  });

  final TextEditingController? controller;
  final Widget? prefix;
  final Widget? suffix;
  final String? hintText;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool? enabled;
  final bool readOnly;
  final double padding;
  final Function()? onTap;
  final double? width;
  final TextAlign textAlign;
  final String? Function(String?)? validator;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: padding),
      child: SizedBox(
        width: width,
        child: TextFormField(
          validator: validator,
          autofillHints: autofillHints,
          textInputAction: textInputAction,
          onFieldSubmitted: onFieldSubmitted,
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          enabled: enabled,
          readOnly: readOnly,
          style: Theme.of(context).textTheme.bodyMedium,
          decoration: InputDecoration(
            filled: true,
            fillColor: ColorConst.primaryColor.withAlpha(30),
            border: OutlineInputBorder(
              borderSide: BorderSide.none,
              borderRadius: BorderRadius.circular(12),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: ColorConst.primaryColor,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            hintText: hintText,
            hintStyle: Theme.of(context).textTheme.bodyMedium,
            prefixIcon: prefix,
            suffixIcon: suffix,
          ),
          onTap: onTap,
          textAlign: textAlign,
        ),
      ),
    );
  }
}
