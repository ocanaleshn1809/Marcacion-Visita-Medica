class UnitAccess {
  const UnitAccess({
    required this.unitCode,
    required this.unitName,
    required this.roleCode,
    required this.roleName,
  });

  factory UnitAccess.fromJson(Map<String, dynamic> json) => UnitAccess(
    unitCode: json['unit_code'] as String? ?? '',
    unitName: json['unit_name'] as String? ?? '',
    roleCode: json['role_code'] as String? ?? '',
    roleName: json['role_name'] as String? ?? '',
  );

  final String unitCode;
  final String unitName;
  final String roleCode;
  final String roleName;
}

class LoginResult {
  const LoginResult({
    required this.accessToken,
    this.refreshToken,
    required this.units,
    required this.requiresUnitSelection,
  });

  factory LoginResult.fromJson(
    Map<String, dynamic> json, {
    String? refreshToken,
  }) => LoginResult(
    accessToken: json['access_token'] as String? ?? '',
    refreshToken: refreshToken,
    units: (json['units'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(UnitAccess.fromJson)
        .toList(),
    requiresUnitSelection: json['requires_unit_selection'] as bool? ?? false,
  );

  final String accessToken;
  final String? refreshToken;
  final List<UnitAccess> units;
  final bool requiresUnitSelection;
}

class SelectedUnitResult {
  const SelectedUnitResult({
    required this.accessToken,
    this.refreshToken,
    required this.activeUnit,
    required this.activeRole,
  });

  factory SelectedUnitResult.fromJson(
    Map<String, dynamic> json, {
    String? refreshToken,
  }) => SelectedUnitResult(
    accessToken: json['access_token'] as String? ?? '',
    refreshToken: refreshToken,
    activeUnit: json['active_unit'] as String? ?? '',
    activeRole: json['active_role'] as String? ?? '',
  );

  final String accessToken;
  final String? refreshToken;
  final String activeUnit;
  final String activeRole;
}

/// Token de acceso (dura minutos) y el de renovación (un día).
typedef SessionTokens = ({String accessToken, String? refreshToken});

class UserSession {
  const UserSession({
    required this.accessToken,
    this.refreshToken,
    this.activeUnit,
    this.activeRole,
    this.roleName,
  });

  final String accessToken;

  /// Permite pedir otro token de acceso sin volver a escribir la contraseña.
  final String? refreshToken;
  final String? activeUnit;
  final String? activeRole;

  /// Nombre del rol tal como lo muestra Interactive Core.
  final String? roleName;

  UserSession renewedWith(SessionTokens tokens) => UserSession(
    accessToken: tokens.accessToken,
    refreshToken: tokens.refreshToken ?? refreshToken,
    activeUnit: activeUnit,
    activeRole: activeRole,
    roleName: roleName,
  );

  /// Perfil para mostrar. Las sesiones guardadas por versiones anteriores solo
  /// tienen el código del rol.
  String? get profileLabel {
    final name = roleName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return activeRole == 'MEDICAL_VISITOR' ? 'Visitador Médico' : null;
  }
}
