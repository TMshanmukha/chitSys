class InterestPermissions {
  final bool manageUsers;
  final bool canDisburseLoans;
  final bool canCollect;
  final bool canEditCustomers;
  final bool canViewReports;
  final bool canExport;
  final bool canApproveCash;

  const InterestPermissions({
    this.manageUsers = false,
    this.canDisburseLoans = false,
    this.canCollect = false,
    this.canEditCustomers = false,
    this.canViewReports = false,
    this.canExport = false,
    this.canApproveCash = false,
  });

  factory InterestPermissions.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const InterestPermissions();
    bool b(String k) => json[k] == true || json[k] == 1;
    return InterestPermissions(
      manageUsers: b('manage_users'),
      canDisburseLoans: b('can_disburse_loans'),
      canCollect: b('can_collect'),
      canEditCustomers: b('can_edit_customers'),
      canViewReports: b('can_view_reports'),
      canExport: b('can_export'),
      canApproveCash: b('can_approve_cash'),
    );
  }
}

class InterestProfile {
  final String role; // OWNER | MANAGER | AGENT | VIEWER
  final InterestPermissions permissions;
  final bool isActive;
  final bool mustChangePassword;
  final double? dailyTarget;

  const InterestProfile({
    required this.role,
    required this.permissions,
    this.isActive = true,
    this.mustChangePassword = false,
    this.dailyTarget,
  });

  factory InterestProfile.fromJson(Map<String, dynamic> json) {
    final permsRaw = json['permissions'];
    Map<String, dynamic>? permsMap;
    if (permsRaw is Map) {
      permsMap = Map<String, dynamic>.from(permsRaw);
    }
    return InterestProfile(
      role: (json['role']?.toString() ?? 'AGENT').toUpperCase(),
      permissions: InterestPermissions.fromJson(permsMap),
      isActive: json['is_active'] != false && json['is_active'] != 0,
      mustChangePassword: json['must_change_password'] == true || json['must_change_password'] == 1,
      dailyTarget: double.tryParse(json['daily_target']?.toString() ?? ''),
    );
  }
}

class UserModel {
  final int id;
  final String fullName;
  final String username;
  final String role; // SUPER_ADMIN | ADMIN | COLLECTION_AGENT
  final String assignedBusiness; // ALL | CHITFUND | INTEREST
  final String? phone;
  final String? createdAt;
  final InterestProfile? interestProfile;

  const UserModel({
    required this.id,
    required this.fullName,
    required this.username,
    required this.role,
    required this.assignedBusiness,
    this.phone,
    this.createdAt,
    this.interestProfile,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final ip = json['interest_profile'];
    return UserModel(
      id: (json['id'] is int) ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      fullName: json['full_name']?.toString() ?? json['username']?.toString() ?? 'User',
      username: json['username']?.toString() ?? '',
      role: (json['role']?.toString() ?? '').toUpperCase(),
      assignedBusiness: (json['assigned_business']?.toString() ?? 'CHITFUND').toUpperCase(),
      phone: json['phone']?.toString(),
      createdAt: json['created_at']?.toString(),
      interestProfile: ip is Map ? InterestProfile.fromJson(Map<String, dynamic>.from(ip)) : null,
    );
  }

  bool get isAdmin => role == 'SUPER_ADMIN' || role == 'ADMIN';
  bool get isSuperAdmin => role == 'SUPER_ADMIN';
  bool get isAgent => role == 'COLLECTION_AGENT';

  String get effectiveInterestRole {
    if (interestProfile != null && interestProfile!.role.isNotEmpty) {
      return interestProfile!.role;
    }
    return isAgent ? 'AGENT' : 'OWNER';
  }
}
