import 'package:flutter/material.dart';
import 'package:heliumapp/presentation/features/shared/controllers/basic_form_controller.dart';

class CredentialsFormController extends BasicFormController {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  @mustCallSuper
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
  }

  @mustCallSuper
  void clearForm() {
    emailController.clear();
    passwordController.clear();
  }
}
