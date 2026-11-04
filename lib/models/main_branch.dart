class MainBranch {
  const MainBranch({required this.id, required this.name});

  factory MainBranch.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final name = json['name'] as String;
    if (id.isEmpty || name.trim().isEmpty || json['status'] != 'Active') {
      throw const FormatException('Chi nhánh không hợp lệ.');
    }
    return MainBranch(id: id, name: name);
  }

  final String id;
  final String name;
}
