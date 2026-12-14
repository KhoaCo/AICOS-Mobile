class MainBranch {
  const MainBranch({required this.id, required this.name});

  factory MainBranch.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final name = json['name'] as String;
    // `branches/active` sends status; `auth/my-branches` already returns only Active rows and omits it.
    final status = json['status'];
    if (id.isEmpty ||
        name.trim().isEmpty ||
        (status != null && status != 'Active')) {
      throw const FormatException('Chi nhánh không hợp lệ.');
    }
    return MainBranch(id: id, name: name);
  }

  final String id;
  final String name;
}
