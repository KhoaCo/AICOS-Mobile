/// Backend main DTOs stay separate from demo StaffSession/shift/permissions.
class MainIdentity {
  const MainIdentity({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.tenantId,
    required this.branchId,
    required this.mustChangePassword,
    this.additionalRoles = const {},
  });

  factory MainIdentity.fromJson(Map<String, dynamic> json) => MainIdentity(
    id: json['id'] as String,
    fullName: json['fullName'] as String,
    email: json['email'] as String,
    role: json['role'] as String,
    tenantId: json['tenantId'] as String?,
    branchId: json['branchId'] as String?,
    mustChangePassword: json['mustChangePassword'] as bool,
    additionalRoles: (json['roles'] as List? ?? const [])
        .cast<String>()
        .toSet(),
  );

  final String id;
  final String fullName;
  final String email;
  final String role;
  final String? tenantId;
  final String? branchId;
  final bool mustChangePassword;
  final Set<String> additionalRoles;
  Set<String> get roles => Set.unmodifiable({role, ...additionalRoles});
  bool hasRole(String value) => roles.contains(value);

  bool get isSupportedStaff =>
      roles.any(
        {'Cashier', 'Barista', 'BranchManager', 'BrandAdmin'}.contains,
      ) &&
      tenantId != null &&
      (hasRole('BrandAdmin') || branchId != null);
  bool get canOperateCounter =>
      roles.any({'Cashier', 'BranchManager', 'BrandAdmin'}.contains);
  bool get canPrepare =>
      roles.any({'Barista', 'BranchManager', 'BrandAdmin'}.contains);

  /// Only a manager may decide what happens to a cup whose custody ran out.
  bool get isManager => roles.any({'BranchManager', 'BrandAdmin'}.contains);

  String get roleLabel => switch (role) {
    'Cashier' => 'Thu ngân',
    'Barista' => 'Nhân viên pha chế',
    'BranchManager' => 'Quản lý chi nhánh',
    'BrandAdmin' => 'Quản trị thương hiệu',
    _ => canOperateCounter ? 'Thu ngân' : 'Chưa hỗ trợ vai trò này',
  };
}

class MainAuthTokens {
  MainAuthTokens.fromJson(Map<String, dynamic> json)
    : accessToken = json['accessToken'] as String,
      refreshToken = json['refreshToken'] as String,
      expiresAt = DateTime.parse(json['accessTokenExpiresAtUtc'] as String),
      user = MainIdentity.fromJson(json['user'] as Map<String, dynamic>) {
    if (accessToken.isEmpty ||
        refreshToken.isEmpty ||
        !expiresAt.isUtc ||
        json['tokenType'] != 'Bearer') {
      throw const FormatException('Phản hồi xác thực không hợp lệ.');
    }
  }

  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final MainIdentity user;
}
