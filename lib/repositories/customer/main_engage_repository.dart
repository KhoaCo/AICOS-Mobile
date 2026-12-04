import '../../models/customer/customer_models.dart';
import '../../models/main_operations.dart' show jsonObject, jsonObjects;
import 'main_customer_repository.dart';

/// An order the member received and paid but has not rated yet.
class FeedbackPendingOrder {
  const FeedbackPendingOrder({
    required this.id,
    required this.code,
    required this.title,
    required this.at,
    required this.total,
  });
  final String id, code, title;
  final DateTime? at;
  final int total;
}

/// A rating the member sent, with the shop's reply when there is one.
class SentFeedback {
  const SentFeedback({
    required this.id,
    required this.orderId,
    required this.orderCode,
    required this.title,
    required this.rating,
    required this.comment,
    required this.at,
    this.reply,
    this.repliedAt,
  });
  final String id, orderId, orderCode, title, comment;
  final int rating;
  final DateTime? at, repliedAt;
  final String? reply;
}

/// The member's taste at the brand in use (`/customers/me/preferences`). Null fields mean "not chosen".
class TastePreferences {
  const TastePreferences({
    this.sugarPercent,
    this.ice,
    this.favoriteToppings = const [],
    this.notes,
  });
  final int? sugarPercent;
  final String? ice;
  final List<String> favoriteToppings;
  final String? notes;
}

/// Order feedback and taste preferences, through the same endpoints as the customer website, with the member's own token.
class MainEngageRepository {
  MainEngageRepository(this._customers);
  final MainCustomerRepository _customers;

  static const _malformed = 'Dữ liệu trả về không hợp lệ.';

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  static List<Map<String, dynamic>> _items(Object? json) =>
      json is List ? jsonObjects(json) : jsonObjects(jsonObject(json)['items']);

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toLocal() : null;

  static String _title(Object? items, String fallback) {
    final names = [
      for (final i in _items(items is List ? items : const []))
        if ((i['productName'] as String?)?.trim().isNotEmpty ?? false)
          '${i['productName']}${(i['quantity'] is num && (i['quantity'] as num) > 1) ? ' x${i['quantity']}' : ''}',
    ];
    return names.isEmpty ? fallback : names.join(', ');
  }

  static String _short(String code) =>
      code.length > 6 ? code.substring(code.length - 6) : code;

  Future<List<SentFeedback>> _sent() async {
    final json = await _customers.memberJson(
      'GET',
      '/api/v1/orders/feedbacks/mine?limit=100',
    );
    return [
      for (final f in _items(json))
        SentFeedback(
          id: f['id'] as String,
          orderId: (f['orderId'] as String?) ?? '',
          orderCode: (f['orderCode'] as String?) ?? '',
          title: _title(
            f['items'],
            'Đơn ${_short((f['orderCode'] as String?) ?? '')}',
          ),
          rating: (f['rating'] as num?)?.round() ?? 0,
          comment: (f['comment'] as String?)?.trim() ?? '',
          at: _date(f['createdAtUtc']),
          reply: (f['reply'] as String?)?.trim().isEmpty ?? true
              ? null
              : (f['reply'] as String).trim(),
          repliedAt: _date(f['repliedAtUtc']),
        ),
    ];
  }

  /// What the website shows: orders received (served, picked up or completed) and paid, not rated yet; and the ratings already sent.
  Future<({List<FeedbackPendingOrder> pending, List<SentFeedback> sent})>
  feedback() => _call(() async {
    final results = await Future.wait([
      _customers.memberJson('GET', '/api/v1/orders/mine'),
      _sent(),
    ]);
    final sent = results[1] as List<SentFeedback>;
    final mine = _items(results[0]);
    final rated = {for (final f in sent) f.orderId};
    final pending = [
      for (final o in mine)
        if ((o['status'] == 'Served' ||
                o['status'] == 'PickedUp' ||
                o['completedAtUtc'] != null) &&
            o['paymentStatus'] == 'Paid' &&
            !rated.contains(o['id']))
          FeedbackPendingOrder(
            id: o['id'] as String,
            code: (o['orderCode'] as String?) ?? '',
            title: _title(
              o['items'],
              'Đơn ${_short((o['orderCode'] as String?) ?? '')}',
            ),
            at: _date(o['completedAtUtc'] ?? o['createdAtUtc']),
            total: (o['finalAmount'] as num?)?.round() ?? 0,
          ),
    ];
    return (pending: pending, sent: sent);
  });

  /// Rates [orderId] 1–5 stars with an optional comment (`POST /orders/{id}/feedback`).
  Future<void> sendFeedback({
    required String orderId,
    required int rating,
    required String comment,
  }) => _call(() async {
    await _customers.memberJson(
      'POST',
      '/api/v1/orders/${Uri.encodeComponent(orderId)}/feedback',
      body: {
        'rating': rating,
        'comment': comment.trim().isEmpty ? null : comment.trim(),
      },
    );
  });

  Future<TastePreferences> preferences() => _call(() async {
    final p = jsonObject(
      await _customers.memberJson('GET', '/api/v1/customers/me/preferences'),
    );
    return TastePreferences(
      sugarPercent: (p['sugarPercent'] as num?)?.round(),
      ice: (p['ice'] as String?)?.trim().isEmpty ?? true
          ? null
          : p['ice'] as String,
      favoriteToppings: [
        for (final t in (p['favoriteToppings'] as List?) ?? const [])
          if (t is String) t,
      ],
      notes: (p['notes'] as String?)?.trim().isEmpty ?? true
          ? null
          : (p['notes'] as String).trim(),
    );
  });

  /// Saves the taste (`PUT /customers/me/preferences`); toppings the website saved are kept as they are.
  Future<void> savePreferences(TastePreferences value) => _call(() async {
    await _customers.memberJson(
      'PUT',
      '/api/v1/customers/me/preferences',
      body: {
        'sugarPercent': value.sugarPercent,
        'ice': value.ice,
        'favoriteToppings': value.favoriteToppings,
        'notes': value.notes?.trim().isEmpty ?? true
            ? null
            : value.notes!.trim(),
      },
    );
  });
}
