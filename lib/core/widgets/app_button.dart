import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum AppButtonVariant {
  primary,
  destructive,
  secondaryGreen,
  secondaryRed,
  neutral,
}

class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.icon,
    this.height = AppSpacing.buttonHeight,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final IconData? icon;
  final double height;
  final bool expand;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  Color _backgroundColor() {
    if (!_enabled) {
      return AppColors.surfaceElevated;
    }
    switch (widget.variant) {
      case AppButtonVariant.primary:
        return _pressed ? AppColors.greenPressed : AppColors.green;
      case AppButtonVariant.destructive:
        return _pressed ? AppColors.redPressed : AppColors.red;
      case AppButtonVariant.secondaryGreen:
        return AppColors.greenTint;
      case AppButtonVariant.secondaryRed:
        return AppColors.redTint;
      case AppButtonVariant.neutral:
        return _pressed ? AppColors.surfacePressed : AppColors.surfaceElevated;
    }
  }

  Color _foregroundColor() {
    if (!_enabled) {
      return AppColors.textSecondary;
    }
    switch (widget.variant) {
      case AppButtonVariant.primary:
      case AppButtonVariant.destructive:
      case AppButtonVariant.neutral:
        return AppColors.textPrimary;
      case AppButtonVariant.secondaryGreen:
        return AppColors.greenLight;
      case AppButtonVariant.secondaryRed:
        return AppColors.redLight;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final fg = _foregroundColor();

    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 110),
      height: widget.height,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: _backgroundColor(),
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
      ),
      child: Center(
        widthFactor: widget.expand ? null : 1,
        child: widget.isLoading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: fg,
                ),
              )
            : Row(
                mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 19, color: fg),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
      onTap: _enabled ? widget.onPressed : null,
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 110),
          child: widget.expand
              ? SizedBox(width: double.infinity, child: content)
              : content,
        ),
      ),
    );
  }
}
