import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/flow_entrance.dart';
import '../../../core/widgets/common.dart';
import 'auth_controller.dart';
import 'login_background.dart';
import 'unit_selector_sheet.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.controller});

  final AuthController controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  static const _sheetOverlap = 28.0;

  final _formKey = GlobalKey<FormState>();
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  bool _obscurePassword = true;
  bool _rememberUser = false;

  @override
  void initState() {
    super.initState();
    final rememberedEmail = widget.controller.rememberedEmail;
    _emailController = TextEditingController(text: rememberedEmail);
    _passwordController = TextEditingController();
    _rememberUser = rememberedEmail != null && rememberedEmail.isNotEmpty;
  }

  @override
  void dispose() {
    _shake.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final completed = await widget.controller.signIn(
      email: _emailController.text,
      password: _passwordController.text,
      rememberUser: _rememberUser,
    );
    if (!mounted) return;
    if (!completed) {
      if (!MediaQuery.disableAnimationsOf(context)) _shake.forward(from: 0);
      return;
    }

    if (widget.controller.status == AuthStatus.selectingUnit) {
      await showModalBottomSheet<void>(
        sheetAnimationStyle: AnimationStyle(
          duration: AppMotion.of(context, AppMotion.content),
          reverseDuration: AppMotion.of(context, AppMotion.quick),
        ),
        context: context,
        isDismissible: false,
        enableDrag: false,
        isScrollControlled: true,
        builder: (_) => UnitSelectorSheet(controller: widget.controller),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    // Con el teclado abierto la banda se encoge para dejar ver el formulario.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final heroHeight = typing
        ? topInset + 84
        : math.max(220.0, screen.height * .34);
    final duration = AppMotion.of(context, AppMotion.emphasis);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: SingleChildScrollView(
          child: Stack(
            children: [
              AnimatedContainer(
                duration: duration,
                curve: AppMotion.enter,
                height: heroHeight + _sheetOverlap,
                child: _BrandHeader(
                  compact: typing,
                  padding: EdgeInsets.fromLTRB(
                    24,
                    topInset + 12,
                    24,
                    _sheetOverlap + 12,
                  ),
                ),
              ),
              Column(
                children: [
                  AnimatedContainer(
                    duration: duration,
                    curve: AppMotion.enter,
                    height: heroHeight,
                  ),
                  FlowEntrance(
                    duration: AppMotion.emphasis,
                    distance: AppMotion.emphasisDistance,
                    child: _FormSheet(
                      shake: _shake,
                      child: _LoginForm(
                        formKey: _formKey,
                        emailController: _emailController,
                        passwordController: _passwordController,
                        obscurePassword: _obscurePassword,
                        rememberUser: _rememberUser,
                        onTogglePassword: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        onRememberChanged: (value) =>
                            setState(() => _rememberUser = value),
                        onSubmit: _submit,
                        controller: widget.controller,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoja del formulario que sube sobre la banda; se sacude si el acceso falla.
class _FormSheet extends StatelessWidget {
  const _FormSheet({required this.shake, required this.child});

  final Animation<double> shake;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        20,
        32,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: context.colors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: AnimatedBuilder(
            animation: shake,
            child: child,
            builder: (context, child) => Transform.translate(
              offset: Offset(
                math.sin(shake.value * math.pi * 6) * 8 * (1 - shake.value),
                0,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.padding, required this.compact});

  /// Con el teclado abierto: símbolo y nombre en un solo renglón.
  final bool compact;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const LoginBackground(),
        Padding(
          padding: padding,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Flex(
                direction: compact ? Axis.horizontal : Axis.vertical,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/branding/core_visit_point.png',
                    width: compact ? 44 : 96,
                    height: compact ? 44 : 96,
                    excludeFromSemantics: true,
                  ),
                  Text(
                    'Core Visit Point',
                    style: TextStyle(
                      color: AppColors.onBrand,
                      fontSize: compact ? 20 : 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.4,
                    ),
                  ),
                  if (!compact) ...const [
                    SizedBox(height: 4),
                    Text(
                      'Registro de visitas médicas',
                      style: TextStyle(color: AppColors.onBrand, fontSize: 14),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LoginForm extends StatelessWidget {
  const _LoginForm({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.obscurePassword,
    required this.rememberUser,
    required this.onTogglePassword,
    required this.onRememberChanged,
    required this.onSubmit,
    required this.controller,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool obscurePassword;
  final bool rememberUser;
  final VoidCallback onTogglePassword;
  final ValueChanged<bool> onRememberChanged;
  final VoidCallback onSubmit;
  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: AutofillGroup(
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Te damos la bienvenida',
                style: TextStyle(
                  color: context.colors.textStrong,
                  fontSize: 26,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.6,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Inicia sesión con las credenciales de tu usuario.',
                style: TextStyle(color: context.colors.textMuted, fontSize: 15),
              ),
              const SizedBox(height: 24),
              MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FieldLabel('Correo electrónico'),
                    TextFormField(
                      key: const Key('emailField'),
                      controller: emailController,
                      enabled: !controller.isBusy,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [
                        AutofillHints.username,
                        AutofillHints.email,
                      ],
                      decoration: const InputDecoration(
                        hintText: 'nombre@empresa.com',
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        if (email.isEmpty) {
                          return 'Ingresa tu correo electrónico.';
                        }
                        if (!RegExp(
                          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                        ).hasMatch(email)) {
                          return 'Ingresa un correo válido.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const FieldLabel('Contraseña'),
              TextFormField(
                key: const Key('passwordField'),
                controller: passwordController,
                enabled: !controller.isBusy,
                obscureText: obscurePassword,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => onSubmit(),
                decoration: InputDecoration(
                  hintText: 'Ingresa tu contraseña',
                  suffixIcon: IconButton(
                    tooltip: obscurePassword
                        ? 'Mostrar contraseña'
                        : 'Ocultar contraseña',
                    onPressed: onTogglePassword,
                    icon: Icon(
                      obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Ingresa tu contraseña.'
                    : null,
              ),
              const SizedBox(height: 6),
              CheckboxListTile(
                key: const Key('rememberUserCheckbox'),
                value: rememberUser,
                enabled: !controller.isBusy,
                onChanged: (value) => onRememberChanged(value ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                visualDensity: const VisualDensity(horizontal: -4),
                dense: true,
                title: const Text(
                  'Recordar usuario',
                  style: TextStyle(fontSize: 14),
                ),
              ),
              if (controller.errorMessage case final message?) ...[
                const SizedBox(height: 10),
                ErrorNotice(message: message),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                key: const Key('loginButton'),
                label: 'Iniciar sesión',
                busy: controller.isBusy,
                busyLabel: 'Verificando acceso',
                onPressed: onSubmit,
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 15,
                    color: context.colors.textMuted,
                  ),
                  SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      'Acceso seguro para personal autorizado',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.colors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
