/// Compact menu row so the AI only suggests items sold at this branch (parity with web `AiMenuItem`).
class AiMenuItem {
  const AiMenuItem({
    required this.id,
    required this.name,
    required this.price,
    this.category,
    this.description,
    this.tags = const [],
    this.sizes = const [],
    this.sugarLevels = const [],
    this.iceLevels = const [],
    this.toppings = const [],
  });

  final String id;
  final String name;
  final int price;
  final String? category;
  final String? description;
  final List<String> tags;
  final List<AiOptionDelta> sizes;
  final List<String> sugarLevels;
  final List<String> iceLevels;
  final List<AiOptionDelta> toppings;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        if (category != null) 'category': category,
        if (description != null) 'description': description,
        if (tags.isNotEmpty) 'tags': tags,
        if (sizes.isNotEmpty) 'sizes': sizes.map((s) => s.toJson()).toList(),
        if (sugarLevels.isNotEmpty) 'sugarLevels': sugarLevels,
        if (iceLevels.isNotEmpty) 'iceLevels': iceLevels,
        if (toppings.isNotEmpty)
          'toppings': toppings.map((t) => t.toJson()).toList(),
      };
}

class AiOptionDelta {
  const AiOptionDelta({required this.label, required this.priceDelta});
  final String label;
  final int priceDelta;

  Map<String, dynamic> toJson() => {'label': label, 'priceDelta': priceDelta};
}

class AiSuggestion {
  const AiSuggestion({
    required this.productId,
    required this.name,
    required this.price,
    required this.reason,
  });

  final String productId;
  final String name;
  final int price;
  final String reason;

  factory AiSuggestion.fromJson(Map<String, dynamic> json) => AiSuggestion(
        productId: '${json['productId'] ?? ''}',
        name: '${json['name'] ?? ''}',
        price: (json['price'] as num?)?.round() ?? 0,
        reason: '${json['reason'] ?? ''}',
      );
}

class AiOrderDraft {
  const AiOrderDraft({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.estimatedLineTotal,
    required this.note,
  });

  final String productId;
  final String name;
  final int quantity;
  final int unitPrice;
  final int estimatedLineTotal;
  final String note;

  factory AiOrderDraft.fromJson(Map<String, dynamic> json) => AiOrderDraft(
        productId: '${json['productId'] ?? ''}',
        name: '${json['name'] ?? ''}',
        quantity: (json['quantity'] as num?)?.round() ?? 1,
        unitPrice: (json['unitPrice'] as num?)?.round() ?? 0,
        estimatedLineTotal: (json['estimatedLineTotal'] as num?)?.round() ?? 0,
        note: '${json['note'] ?? ''}',
      );
}

class AiReply {
  const AiReply({
    required this.reply,
    this.suggestions = const [],
    this.orderDraft,
  });

  final String reply;
  final List<AiSuggestion> suggestions;
  final AiOrderDraft? orderDraft;

  factory AiReply.fromJson(Map<String, dynamic> json) {
    final raw = json['suggestions'];
    final list = <AiSuggestion>[];
    if (raw is List) {
      for (final row in raw) {
        if (row is Map<String, dynamic>) {
          list.add(AiSuggestion.fromJson(row));
        } else if (row is Map) {
          list.add(AiSuggestion.fromJson(Map<String, dynamic>.from(row)));
        }
      }
    }
    AiOrderDraft? draft;
    final d = json['orderDraft'];
    if (d is Map<String, dynamic>) {
      draft = AiOrderDraft.fromJson(d);
    } else if (d is Map) {
      draft = AiOrderDraft.fromJson(Map<String, dynamic>.from(d));
    }
    return AiReply(
      reply: '${json['reply'] ?? ''}',
      suggestions: list,
      orderDraft: draft,
    );
  }
}

class AiChatMessage {
  const AiChatMessage({
    required this.role,
    required this.text,
    this.suggestions = const [],
    this.failed = false,
  });

  final String role; // user | ai
  final String text;
  final List<AiSuggestion> suggestions;
  final bool failed;
}
