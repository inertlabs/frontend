import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_bloc.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_event.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_state.dart';
import 'package:heliumapp/presentation/features/auth/widgets/auth_link_button.dart';
import 'package:heliumapp/presentation/features/shared/controllers/basic_form_controller.dart';
import 'package:heliumapp/presentation/core/views/base_page_screen_state.dart';
import 'package:heliumapp/presentation/ui/components/helium_elevated_button.dart';
import 'package:heliumapp/presentation/ui/components/helium_password_field.dart';
import 'package:heliumapp/presentation/ui/layout/unauthenticated_scaffold.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/platform_behavior.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String? uid;
  final String? token;

  const ResetPasswordScreen({super.key, this.uid, this.token});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends BasePageScreenState<ResetPasswordScreen> {
  @override
  String get screenTitle => AppLocalizations.of(context).resetPasswordTitle;

  @override
  bool get isAuthenticatedScreen => false;

  final BasicFormController _formController = BasicFormController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  @override
  void initState() {
    super.initState();

    setState(() {
      isLoading = false;
    });
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  @override
  List<BlocListener<dynamic, dynamic>> buildListeners(BuildContext context) {
    return [
      BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthLoggedIn) {
            TextInput.finishAutofillContext();
            showSnackBar(context, AppLocalizations.of(context).resetPasswordSuccessMessage, seconds: 4);

            if (!context.mounted) return;
            context.go(AppRoute.plannerScreen);
          } else if (state is AuthError) {
            showSnackBar(context, state.message!, type: SnackType.error, seconds: 4);
          }

          if (state is! AuthLoading) {
            setState(() {
              isSubmitting = false;
            });
          }
        },
      ),
    ];
  }

  @override
  Widget buildScaffold(BuildContext context) {
    return UnauthenticatedScaffold(child: buildMainArea(context));
  }

  @override
  Widget buildMainArea(BuildContext context) {
    final bool hasValidLink = widget.uid != null && widget.token != null;

    return AutofillGroup(
      child: Form(
        key: _formController.formKey,
        child: Column(
          children: [
            const SizedBox(height: 12),

            Text(
              screenTitle,
              style: AppStyles.featureText(context).copyWith(fontSize: Responsive.getFontSize(context, mobile: 22)),
            ),

            const SizedBox(height: AppConstants.centerCardSectionGap),

            Center(
              child: Container(
                width: AppConstants.authContainerSize,
                height: AppConstants.authContainerSize,
                decoration: BoxDecoration(
                  color: context.colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_reset,
                  size: Responsive.getIconSize(context, mobile: 60, tablet: 64, desktop: 68),
                  color: context.colorScheme.primary,
                ),
              ),
            ),

            const SizedBox(height: AppConstants.centerCardSectionGap),

            Text(
              hasValidLink
                  ? AppLocalizations.of(context).resetPasswordInstructions
                  : AppLocalizations.of(context).resetPasswordInvalidLinkMessage,
              style: AppStyles.headingText(context),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: AppConstants.centerCardSectionGap),

            if (hasValidLink) ...[
              HeliumPasswordField(
                hintText: AppLocalizations.of(context).resetPasswordNewPasswordHint,
                autofocus: PlatformBehavior.autofocusesOnOpen,
                controller: _passwordController,
                validator: BasicFormController.validatePassword,
                onFieldSubmitted: (value) => _onSubmit(),
                autofillHints: const [AutofillHints.newPassword],
              ),

              const SizedBox(height: AppConstants.itemGap),

              HeliumPasswordField(
                hintText: AppLocalizations.of(context).resetPasswordConfirmHint,
                prefixIcon: Icons.repeat,
                controller: _confirmPasswordController,
                validator: (value) => BasicFormController.validateConfirmPassword(_passwordController.text, value),
                onFieldSubmitted: (value) => _onSubmit(),
                autofillHints: const [AutofillHints.newPassword],
              ),

              const SizedBox(height: 16),

              BlocBuilder<AuthBloc, AuthState>(
                builder: (context, state) {
                  return SizedBox(
                    width: AppConstants.authButtonWidth,
                    child: HeliumElevatedButton(
                      buttonText: AppLocalizations.of(context).resetPasswordSubmitButton,
                      isLoading: isSubmitting,
                      onPressed: _onSubmit,
                    ),
                  );
                },
              ),

              const SizedBox(height: AppConstants.itemGap),
            ],

            AuthLinkButton(
              onPressed: () => context.go(AppRoute.signinScreen),
              label: AppLocalizations.of(context).authBackToSignInLink,
              icon: Icons.arrow_back,
            ),
          ],
        ),
      ),
    );
  }

  void _onSubmit() {
    if (isSubmitting) return;
    if (_formController.formKey.currentState?.validate() ?? false) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        isSubmitting = true;
      });

      context.read<AuthBloc>().add(
        ResetPasswordEvent(uid: widget.uid!, token: widget.token!, password: _passwordController.text),
      );
    }
  }
}
