import '../models/customer/ai_models.dart';
import 'display_formatters.dart';

final _softCoffee = RegExp(
  r'latte|bạc xỉu|bac xiu|cà phê sữa|ca phe sua|cappuccino|cold brew|cà phê muối|matcha latte',
  caseSensitive: false,
);
final _bitterBlack = RegExp(
  r'cà phê đen|ca phe den|\bespresso\b|\bamericano\b',
  caseSensitive: false,
);
final _coffeeAsk = RegExp(
  r'cà phê|ca phe|cafe|coffee|latte|cappuccino|espresso|americano|bạc xỉu|cold brew',
  caseSensitive: false,
);
final _softAsk = RegExp(
  r'không đắng|ít đắng|không chát|không gắt|êm dịu|dễ uống',
  caseSensitive: false,
);
final _sideAsk = RegExp(
  r'ăn kèm|an kem|có gì ăn|đồ ăn kèm|ăn vặt|an vat|bánh mặn|bánh ngọt',
  caseSensitive: false,
);
final _foodSide = RegExp(
  r'bánh|banh|croissant|tiramisu|pate|hạt|hat |flan|ăn vặt|an vat|sừng|sung bo',
  caseSensitive: false,
);
final _drinkName = RegExp(
  r'cà phê|ca phe|latte|cappuccino|espresso|americano|cold brew|trà|tra |soda|nước|nuoc|matcha|sinh tố',
  caseSensitive: false,
);
final _pregnantAsk = RegExp(
  r'bà bầu|mẹ bầu|đang bầu|bầu bí|mang thai|mang tha\b|phụ nữ mang|cho bầu|dành cho bầu',
  caseSensitive: false,
);
final _caffeineName = RegExp(
  r'cà phê|ca phe|espresso|americano|latte|cappuccino|cold brew|matcha|trà sữa|tra sua|trà đào|tra dao|hồng trà|trà đen',
  caseSensitive: false,
);
final _caffeineFree = RegExp(
  r'hoa cúc|gừng|gung|nước ép|nuoc ep|soda|hạt điều|hat dieu|bánh mì|banh mi|croissant|không caffeine|khong caffeine',
  caseSensitive: false,
);
final _denial = RegExp(
  r'chưa có thông tin|không (có|rõ) thông tin|hỏi nhân viên.{0,40}(tư vấn|chi tiết)',
  caseSensitive: false,
);

String _sideReason(String name) {
  final n = name.toLowerCase();
  if (RegExp(r'tiramisu|socola|chocolate').hasMatch(n)) {
    return 'Bánh ngọt đậm — hợp cà phê đen / espresso';
  }
  if (RegExp(r'croissant|sừng|sung bo|bơ').hasMatch(n)) {
    return 'Bánh bơ nhẹ — hợp latte / cappuccino';
  }
  if (RegExp(r'mì que|mi que|pate|bánh mì|banh mi').hasMatch(n)) {
    return 'Mặn nhẹ kiểu Việt — hợp cà phê sữa / bạc xỉu';
  }
  if (RegExp(r'hạt|hat |điều|dieu').hasMatch(n)) {
    return 'Snack giòn — hợp trà trái cây / cold brew';
  }
  return 'Ăn kèm có trên menu chi nhánh này';
}

List<AiSuggestion> _localSoftCoffee(String q, List<AiMenuItem> menu) {
  if (!_softAsk.hasMatch(q) || !_coffeeAsk.hasMatch(q)) return const [];
  return menu
      .where((m) {
        final blob = '${m.name} ${m.description ?? ''}';
        return _softCoffee.hasMatch(blob) ||
            (_softCoffee.hasMatch(m.name) && !_bitterBlack.hasMatch(m.name));
      })
      .where(
        (m) => !_bitterBlack.hasMatch(m.name) || _softCoffee.hasMatch(m.name),
      )
      .take(3)
      .map(
        (m) => AiSuggestion(
          productId: m.id,
          name: m.name,
          price: m.price,
          reason: 'Êm hơn, ít đắng — hợp yêu cầu của bạn',
        ),
      )
      .toList();
}

List<AiSuggestion> _localSides(String q, List<AiMenuItem> menu) {
  if (!_sideAsk.hasMatch(q)) return const [];
  return menu
      .where(
        (m) =>
            _foodSide.hasMatch('${m.name} ${m.category ?? ''}') &&
            !_drinkName.hasMatch(m.name),
      )
      .take(3)
      .map(
        (m) => AiSuggestion(
          productId: m.id,
          name: m.name,
          price: m.price,
          reason: _sideReason(m.name),
        ),
      )
      .toList();
}

List<AiSuggestion> _localPregnancy(String q, List<AiMenuItem> menu) {
  if (!_pregnantAsk.hasMatch(q)) return const [];
  return menu
      .where((m) {
        final blob = '${m.name} ${m.description ?? ''} ${m.category ?? ''}';
        if (_caffeineName.hasMatch(m.name) &&
            !RegExp(
              r'không caffeine|khong caffeine|hoa cúc|gừng',
              caseSensitive: false,
            ).hasMatch(blob)) {
          return false;
        }
        return _caffeineFree.hasMatch(blob) || _foodSide.hasMatch(blob);
      })
      .take(3)
      .map(
        (m) => AiSuggestion(
          productId: m.id,
          name: m.name,
          price: m.price,
          reason: 'Không caffeine — phù hợp mẹ bầu / trẻ nhỏ',
        ),
      )
      .toList();
}

/// Reply for a question that has nothing to do with the shop (same text as the AI service).
const String offTopicReply =
    'Câu hỏi trên nằm ngoài phạm vi trả lời của mình. '
    'Bạn hãy hỏi về các món của quán, mình sẽ gợi ý món phù hợp cho bạn nhé.';

final RegExp _offTopic = RegExp(
  r'du lịch|du lich|đi chơi|phượt|khách sạn|khach san|homestay|resort|vé máy bay|ve may bay|'
  r'\btour\b|lịch trình|đà lạt|da lat|vũng tàu|nha trang|phú quốc|sa ?pa|hạ long|'
  r'thời tiết|thoi tiet|dự báo|bóng đá|bong da|tỷ số|world cup|chứng khoán|cổ phiếu|bitcoin|crypto|'
  r'tiền ảo|giá vàng|tỷ giá|chính trị|bầu cử|tổng thống|thủ đô|lịch sử|địa lý|'
  r'giải (bài|toán|phương trình)|bài tập|bai tap|phương trình|lập trình|lap trinh|viết code|python|javascript|'
  r'bài luận|viết văn|xem phim|bộ phim|bài hát|ca sĩ|chơi game|xổ số|tử vi|cung hoàng đạo|'
  r'người yêu|thất tình|tin tức|thời sự|thuê nhà|xin việc',
  caseSensitive: false,
);

final RegExp _shopWords = RegExp(
  r'uống|uong|đồ uống|nước (ép|ngọt|mát|uống)|\bly\b|món|menu|thực đơn|cà phê|ca phe|cafe|coffee|'
  r'trà|sữa|bánh|banh|ăn kèm|ăn vặt|topping|giá (bao|món|ly|nhiêu)|bao nhiêu tiền|quán|chi nhánh|'
  r'đơn hàng|đơn của|đặt (món|bàn|trước|ly|đơn)|voucher|ưu đãi|khuyến mãi|tích điểm|điểm thưởng|'
  r'thanh toán|nhân viên|wifi|mở cửa|gợi ý|goi y|ngọt|đắng|giải khát',
  caseSensitive: false,
);

/// True for travel, news, homework... questions that mention nothing the shop sells,
/// so "đi Đà Lạt nên uống gì" still goes to the AI for a drink suggestion.
bool isOffTopicQuestion(String question) =>
    _offTopic.hasMatch(question) && !_shopWords.hasMatch(question);

String _stripMarkdown(String text) => text
    .replaceAllMapped(RegExp(r'\*\*([^*]+)\*\*'), (m) => m[1]!)
    .replaceAllMapped(RegExp(r'__([^_]+)__'), (m) => m[1]!)
    .replaceAll('**', '')
    .replaceAll('__', '')
    .replaceAll('`', '')
    .replaceAllMapped(RegExp(r'^#+\s*', multiLine: true), (_) => '')
    .replaceAllMapped(RegExp(r'^[-*]\s+', multiLine: true), (_) => '')
    .trim();

/// Keep FE suggestions on this branch menu even if an older AI service drifts.
({String reply, List<AiSuggestion> suggestions}) groundAiReply({
  required String question,
  required String reply,
  required List<AiSuggestion> suggestions,
  required List<AiMenuItem> menu,
}) {
  final q = question.trim();
  final pregnancy = _localPregnancy(q, menu);
  if (pregnancy.isNotEmpty) {
    final okIds = pregnancy.map((s) => s.productId).toSet();
    final kept = suggestions
        .where(
          (s) =>
              okIds.contains(s.productId) ||
              (!_caffeineName.hasMatch(s.name) &&
                  (_caffeineFree.hasMatch(s.name) ||
                      _foodSide.hasMatch(s.name))),
        )
        .toList();
    final leaked = suggestions.any(
      (s) =>
          _caffeineName.hasMatch(s.name) &&
          !RegExp(r'hoa cúc|gừng', caseSensitive: false).hasMatch(s.name),
    );
    final finalList = kept.isNotEmpty ? kept.take(3).toList() : pregnancy;
    if (leaked ||
        _denial.hasMatch(reply) ||
        suggestions.isEmpty ||
        kept.length < suggestions.length) {
      final names = finalList
          .map((s) => '${s.name} (${formatVnd(s.price)})')
          .join(', ');
      return (
        reply:
            'Theo menu chi nhánh này, lựa chọn nhẹ / không caffeine phù hợp mẹ bầu: $names.',
        suggestions: finalList,
      );
    }
    return (reply: _stripMarkdown(reply), suggestions: finalList);
  }

  final sides = _localSides(q, menu);
  if (sides.isNotEmpty) {
    final sideIds = sides.map((s) => s.productId).toSet();
    final kept = suggestions
        .where(
          (s) => sideIds.contains(s.productId) || _foodSide.hasMatch(s.name),
        )
        .toList();
    final leakedDrink = suggestions.any(
      (s) => _drinkName.hasMatch(s.name) && !_foodSide.hasMatch(s.name),
    );
    final finalList = kept.isNotEmpty ? kept.take(3).toList() : sides;
    if (leakedDrink ||
        _denial.hasMatch(reply) ||
        suggestions.isEmpty ||
        kept.length < suggestions.length) {
      final names = finalList
          .map((s) => '${s.name} (${formatVnd(s.price)})')
          .join(', ');
      return (
        reply: 'Theo menu chi nhánh này, món ăn kèm đang có: $names.',
        suggestions: finalList,
      );
    }
    return (reply: _stripMarkdown(reply), suggestions: finalList);
  }

  final local = _localSoftCoffee(q, menu);
  if (local.isEmpty) {
    return (reply: _stripMarkdown(reply), suggestions: suggestions);
  }
  final softIds = local.map((s) => s.productId).toSet();
  final kept = suggestions.where((s) => softIds.contains(s.productId)).toList();
  final finalList = kept.isNotEmpty ? kept : local;
  if (_denial.hasMatch(reply) ||
      suggestions.isEmpty ||
      kept.length < (suggestions.length < 2 ? suggestions.length : 2)) {
    final names = finalList
        .map((s) => '${s.name} (${formatVnd(s.price)})')
        .join(', ');
    return (
      reply:
          'Theo menu chi nhánh này, những ly cà phê êm / ít đắng hơn là: $names.',
      suggestions: finalList,
    );
  }
  return (reply: _stripMarkdown(reply), suggestions: finalList);
}
