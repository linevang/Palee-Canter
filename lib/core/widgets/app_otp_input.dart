import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

enum OtpInputStatus {
  normal,
  success,
  error,
}

class AppOtpInput extends StatefulWidget {
  const AppOtpInput({
    super.key,
    required this.controller,
    this.length = 6,
    this.status = OtpInputStatus.normal,
    this.autofocus = true,
    this.enabled = true,
    this.onChanged,
    this.onCompleted,
  });

  final TextEditingController controller;
  final int length;
  final OtpInputStatus status;
  final bool autofocus;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;

  @override
  State<AppOtpInput> createState() => _AppOtpInputState();
}

class _AppOtpInputState extends State<AppOtpInput>
    with TickerProviderStateMixin {
  late final FocusNode _focusNode;
  late final AnimationController _shakeController;
  late final AnimationController _cursorController;
  String _lastCompleted = '';

  static const _successFill = Color(0x2422C55E); // rgba(34, 197, 94, 0.14)
  static const _errorFill = Color(0x24EF4444); // rgba(239, 68, 68, 0.14)

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode()..addListener(_onFocusChange);
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _cursorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    )..repeat(reverse: true);

    widget.controller.addListener(_onTextChange);

    if (widget.autofocus && widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(covariant AppOtpInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChange);
      widget.controller.addListener(_onTextChange);
    }
    if (widget.status == OtpInputStatus.error &&
        oldWidget.status != OtpInputStatus.error) {
      _triggerShake();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChange);
    _focusNode
      ..removeListener(_onFocusChange)
      ..dispose();
    _shakeController.dispose();
    _cursorController.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  void _onTextChange() {
    final text = widget.controller.text;
    widget.onChanged?.call(text);

    if (text.length == widget.length && text != _lastCompleted) {
      _lastCompleted = text;
      scheduleMicrotask(() {
        if (mounted) widget.onCompleted?.call(text);
      });
    } else if (text.length < widget.length) {
      _lastCompleted = '';
    }

    if (mounted) setState(() {});
  }

  void _triggerShake() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _shakeController.forward(from: 0);
  }

  double _shakeOffset(double t) {
    // 5px damped horizontal shake over 300ms
    return math.sin(t * math.pi * 4) * 5.0 * (1.0 - t);
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.controller.text;
    final hasFocus = _focusNode.hasFocus;
    final activeIndex = math.min(code.length, widget.length - 1);

    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(_shakeOffset(_shakeController.value), 0),
          child: child,
        );
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 8.0;
          final totalGap = gap * (widget.length - 1);
          final slotWidth = ((constraints.maxWidth - totalGap) / widget.length)
              .clamp(42.0, 54.0);

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.enabled ? () => _focusNode.requestFocus() : null,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Hidden single TextField for seamless paste, backspace, and SMS autofill
                SizedBox(
                  width: 1,
                  height: 1,
                  child: Opacity(
                    opacity: 0,
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _focusNode,
                      enabled: widget.enabled,
                      autofocus: widget.autofocus,
                      maxLength: widget.length,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(widget.length),
                      ],
                      decoration: const InputDecoration(
                        counterText: '',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(widget.length, (index) {
                    final isFilled = index < code.length;
                    final digit = isFilled ? code[index] : '';
                    final isActive =
                        hasFocus && widget.enabled && index == activeIndex;

                    Color bgColor;
                    Color textColor;
                    switch (widget.status) {
                      case OtpInputStatus.success:
                        bgColor = _successFill;
                        textColor = AppColors.greenLight;
                      case OtpInputStatus.error:
                        bgColor = _errorFill;
                        textColor = AppColors.redLight;
                      case OtpInputStatus.normal:
                        bgColor = (isFilled || isActive)
                            ? AppColors.surfaceElevated
                            : AppColors.surface;
                        textColor = AppColors.textPrimary;
                    }

                    return Padding(
                      padding: EdgeInsets.only(
                        right: index == widget.length - 1 ? 0 : gap,
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        width: slotWidth,
                        height: 58,
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (isFilled)
                              Text(
                                digit,
                                style: TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              )
                            else if (isActive)
                              FadeTransition(
                                opacity: _cursorController,
                                child: Container(
                                  width: 2,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: AppColors.textPrimary,
                                    borderRadius: BorderRadius.circular(1),
                                  ),
                                ),
                              ),
                            if (isActive &&
                                widget.status == OtpInputStatus.normal)
                              Positioned(
                                bottom: 6,
                                child: Container(
                                  width: 18,
                                  height: 2.5,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
