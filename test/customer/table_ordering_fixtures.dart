import 'dart:convert';

import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/services/customer/guest_live_channel.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'main_customer_fixtures.dart';

const tableToken = '9f2c4e7a1b3d5f60718293a4b5c6d7e8';
const otherTableToken = '0a1b2c3d4e5f60718293a4b5c6d7e8f9';
const sessionToken = 'session-token-secret-123';
const latteId = 'p0000000-0000-4000-8000-000000000001';
const teaId = 'p0000000-0000-4000-8000-000000000002';
const sizeLId = 'o0000000-0000-4000-8000-0000000000a1';

/// A stateful stand-in for the real Backend contract that the guest app talks to, as verified on the isolated PostgreSQL/Redis stack
/// (`docs/IMPLEMENTATION_LOG.md`, Gate E). It speaks the same JSON and error codes; it is a test double, never evidence about the real server.
class FakeTableBackend {
  FakeTableBackend() {
    client = MockClient(_handle);
  }

  late final MockClient client;
  final log = RequestLog();
  final sessionId = 's0000000-0000-4000-8000-000000000001';

  /// What `GET /qr/capabilities` answers; `null` = the endpoint does not exist (404).
  Map<String, dynamic>? capabilities = {
    'idempotentCheckout': true,
    'cartVersion': true,
    'orderByKey': true,
    'cartUpsert': true,
    'guestBillLater': true,
  };

  bool tableOrderingClosed = false;
  bool sessionOpen = true;

  /// True once the bill of the table is being collected: new rounds are refused.
  bool frozen = false;

  /// Make the next call to [path]-containing URL fail: a status with an error code, or a lost connection.
  final _failures = <String, _Failure>{};
  void failNext(String pathPart, {int? status, String? code}) =>
      _failures[pathPart] = _Failure(status: status, code: code);

  /// The next checkout is applied on the server but its answer is lost (timeout/lost connection).
  bool loseNextCheckoutAnswer = false;

  /// While set, `GET /orders/by-key/{key}` answers "still being processed".
  bool pendingLookup = false;

  final _cart = <String, _Line>{};
  final orders = <Map<String, dynamic>>[];
  final _byKey = <String, Map<String, dynamic>>{};
  var _orderSeq = 0;

  Map<String, String> headersOf(String pathPart) =>
      log.requests.lastWhere((r) => r.url.path.contains(pathPart)).headers;

  List<String> get paths => log.lines.toList();

  Iterable<http.Request> requestsTo(String pathPart, [String? method]) =>
      log.requests.where(
        (r) =>
            r.url.path.contains(pathPart) &&
            (method == null || r.method == method),
      );

  /// The cart lines the server holds, as (productId, quantity).
  Map<String, int> get cartQuantities => {
    for (final l in _cart.values) l.productId: l.quantity,
  };

  /// Another phone at the same table changes the shared cart.
  void otherPhoneSets(String productId, int quantity, {String note = ''}) {
    final line = _Line(productId, quantity, note, const []);
    _cart[line.id] = line;
  }

  /// The kitchen moves every order of the table to [status] (a Backend status name such as `Preparing`).
  void kitchenSets(String status) {
    for (final order in orders) {
      order['status'] = status;
    }
  }

  // ------------------------------------------------------------------------------------------------------------------

  Future<http.Response> _handle(http.Request request) async {
    log.requests.add(request);
    final path = request.url.path;
    final failure = _failures.keys
        .where((p) => path.contains(p))
        .map((p) => p)
        .firstOrNull;
    if (failure != null) {
      final f = _failures.remove(failure)!;
      if (f.status == null) throw http.ClientException('connection lost');
      return _error(f.status!, f.code ?? 'test.failure');
    }
    if (path == '/api/v1/identity/branches/active') {
      return jsonOk(branchesJson());
    }
    final menu = RegExp(
      r'^/api/v1/menu/public/branches/([^/]+)/menu$',
    ).firstMatch(path);
    if (menu != null) return jsonOk(menuJson(menu[1]!));
    final account = _account(request);
    if (account != null) return account;
    if (!path.startsWith('/api/v1/orders/qr')) {
      return jsonOk({'errorCode': 'test.unexpected_request'}, 418);
    }
    final route = path.substring('/api/v1/orders/qr'.length);
    if (route == '/capabilities' && request.method == 'GET') {
      final caps = capabilities;
      return caps == null ? _error(404, 'not_found') : jsonOk(caps);
    }
    if (route == '/scan' && request.method == 'POST') return _scan(request);
    if (request.headers[MainCustomerRepository.sessionHeader] != sessionToken) {
      return _error(401, 'qr.session_invalid');
    }
    if (route == '/cart' && request.method == 'GET') return jsonOk(_cartView());
    if (route == '/cart/items' && request.method == 'PUT') {
      return _upsert(request);
    }
    final lineMatch = RegExp(r'^/cart/items/([^/]+)$').firstMatch(route);
    if (lineMatch != null && request.method == 'PUT') {
      return _setQuantity(lineMatch[1]!, request);
    }
    if (route == '/checkout' && request.method == 'POST') {
      return _checkout(request);
    }
    final byKey = RegExp(r'^/orders/by-key/([^/]+)$').firstMatch(route);
    if (byKey != null && request.method == 'GET') {
      return _lookup(Uri.decodeComponent(byKey[1]!));
    }
    if (route == '/session/bill' && request.method == 'GET') {
      return jsonOk(_bill());
    }
    return _error(404, 'not_found');
  }

  // ---- Member accounts (R5): identity, customer service and "my orders" ----------------------------------------------------------

  /// Accounts the fake knows: login -> (password, role). Customers have no tenant until they choose a brand.
  final accounts = <String, ({String password, String role})>{
    'khach@aicos.test': (password: 'Matkhau-123', role: 'Customer'),
    'khach2@aicos.test': (password: 'Matkhau-456', role: 'Customer'),
    'nhanvien@aicos.test': (password: 'Nhanvien-123', role: 'Cashier'),
  };

  /// Sign-ups that wait for their emailed code (the code every one of them was mailed is [signUpCode]).
  final pendingSignUps = <String, ({String password, int tries})>{};
  static const signUpCode = '123456';
  final resetRequests = <String>[];
  final resetPasswords = <String>[];
  final _validAccess = <String, String>{}; // access token -> user id
  final _validRefresh = <String, String>{}; // refresh token -> user id
  var _tokenSeq = 0;
  String? chosenBrand;
  final loggedOut = <String>[];

  /// The customer service answers 503 (Identity still works): the app must show the member without tier and points.
  bool customerServiceDown = false;

  /// The refresh token is refused (401): the member's session is over.
  bool refreshRefused = false;
  var refreshCalls = 0;

  /// The Firebase ID token `POST /auth/phone` accepts (see [_account]).
  static const phoneToken = 'firebase-id-token-ok';

  /// The Google ID token `POST /auth/google` accepts; it belongs to the customer account khach@aicos.test.
  static const googleToken = 'google-id-token-ok';
  var profileReads = 0;
  final profileWrites = <Map<String, dynamic>>[];
  var tier = 'Silver';
  var points = 120;
  String fullName = 'Nguyễn Thu Hà';
  String? phone = '0901234567';
  String? birthday = '1998-04-14';
  final vouchers = <Map<String, dynamic>>[];

  /// The inbox of each member (rows as the Backend sends them), keyed by the member's login.
  final _inboxes = <String, List<Map<String, dynamic>>>{};
  List<Map<String, dynamic>> inboxOf(String login) =>
      _inboxes.putIfAbsent(login, () => []);
  var _noteSeq = 0;
  final noteReads = <String>[];
  var readAllCalls = 0;
  var inboxReads = 0;

  /// The Backend writes a notification for [login] (as it does a moment after an order of a member changes).
  void notifyMember(
    String login,
    String title,
    String body, {
    String orderCode = 'AIC-1001',
    bool read = false,
  }) {
    final n = ++_noteSeq;
    inboxOf(login).add({
      'id': 'n0000000-0000-4000-8000-${n.toString().padLeft(12, '0')}',
      'kind': 'Preparing',
      'title': title,
      'body': body,
      'orderId': 'f0000000-0000-4000-8000-00000000000$n',
      'orderCode': orderCode,
      'createdAtUtc': DateTime.now()
          .toUtc()
          .add(Duration(seconds: n))
          .toIso8601String(),
      'readAtUtc': read ? '2026-11-28T03:00:00Z' : null,
      'isRead': read,
    });
  }

  /// The whole table is paid (the Bill shows nothing left to pay).
  bool paidInFull = false;
  final myOrders = <Map<String, dynamic>>[];

  String _userId(String login) =>
      'u0000000-0000-4000-8000-${login.hashCode.abs().toRadixString(16).padLeft(12, '0')}';

  Map<String, dynamic> _authResponse(
    String login,
    String role, {
    bool brand = false,
  }) {
    final id = _userId(login);
    final access = 'acc-${++_tokenSeq}';
    final refresh = 'ref-${++_tokenSeq}';
    _validAccess[access] = id;
    _validRefresh[refresh] = id;
    return {
      'accessToken': access,
      'accessTokenExpiresAtUtc': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 15))
          .toIso8601String(),
      'refreshToken': refresh,
      'refreshTokenExpiresAtUtc': DateTime.now()
          .toUtc()
          .add(const Duration(days: 7))
          .toIso8601String(),
      'user': {
        'id': id,
        'fullName': fullName,
        'email': login,
        'username': null,
        'phone': phone,
        'role': role,
        'tenantId': brand ? 't0000000-0000-4000-8000-000000000001' : null,
        'status': 'Active',
      },
      'activeBrandCode': brand ? chosenBrand : null,
    };
  }

  String? _bearer(http.Request r) {
    final h = r.headers['Authorization'];
    return h != null && h.startsWith('Bearer ') ? h.substring(7) : null;
  }

  /// Makes every access token stop working (they expired); refresh tokens stay valid unless [refreshRefused].
  void expireAccessTokens() => _validAccess.clear();

  http.Response? _account(http.Request request) {
    final path = request.url.path;
    const auth = '/api/v1/identity/auth';
    Map<String, dynamic> body() => request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;
    if (path == '$auth/login' && request.method == 'POST') {
      final b = body();
      final login = (b['login'] as String? ?? '').trim().toLowerCase();
      final known = accounts[login];
      if (known == null || known.password != b['password']) {
        return _error(401, 'auth.invalid_credentials');
      }
      return jsonOk(_authResponse(login, known.role));
    }
    if (path == '$auth/register' && request.method == 'POST') {
      final b = body();
      final login = (b['email'] as String? ?? '').trim().toLowerCase();
      if (accounts.containsKey(login)) {
        return _error(409, 'user.duplicate_email');
      }
      pendingSignUps[login] = (
        password: b['password'] as String? ?? '',
        tries: 0,
      );
      return jsonOk({
        'email': login,
        'expiresInSeconds': 600,
        'resendAfterSeconds': 60,
      }, 202);
    }
    if (path == '$auth/forgot-password' && request.method == 'POST') {
      final login = (body()['email'] as String? ?? '').trim().toLowerCase();
      resetRequests.add(login);
      return jsonOk({'message': 'ok'}, 202);
    }
    if (path == '$auth/reset-password' && request.method == 'POST') {
      final b = body();
      if (b['code'] != signUpCode) {
        return _error(422, 'auth.reset_code_invalid');
      }
      resetPasswords.add(b['newPassword'] as String? ?? '');
      return http.Response('', 204);
    }
    if (path == '$auth/register/resend' && request.method == 'POST') {
      final login = (body()['email'] as String? ?? '').trim().toLowerCase();
      return jsonOk({
        'email': login,
        'expiresInSeconds': 600,
        'resendAfterSeconds': 60,
      }, 202);
    }
    if (path == '$auth/register/verify' && request.method == 'POST') {
      final b = body();
      final login = (b['email'] as String? ?? '').trim().toLowerCase();
      final pending = pendingSignUps[login];
      if (pending == null || pending.tries >= 5) {
        return _error(422, 'auth.verification_code_invalid');
      }
      if (b['code'] != signUpCode) {
        pendingSignUps[login] = (
          password: pending.password,
          tries: pending.tries + 1,
        );
        return _error(422, 'auth.verification_code_invalid');
      }
      pendingSignUps.remove(login);
      accounts[login] = (password: pending.password, role: 'Customer');
      return jsonOk(_authResponse(login, 'Customer'));
    }
    if (path == '$auth/phone' && request.method == 'POST') {
      // Firebase stand-in: only [phoneToken] proves a number; it belongs to the customer account khach@aicos.test.
      if (body()['idToken'] != phoneToken) {
        return _error(401, 'auth.phone_invalid_token');
      }
      return jsonOk(_authResponse('khach@aicos.test', 'Customer'));
    }
    if (path == '$auth/google' && request.method == 'POST') {
      if (body()['idToken'] != googleToken) {
        return _error(401, 'auth.google_invalid_token');
      }
      return jsonOk(_authResponse('khach@aicos.test', 'Customer'));
    }
    if (path == '$auth/select-brand' && request.method == 'POST') {
      final access = _bearer(request);
      final b = body();
      final userId = access == null ? null : _validAccess[access];
      if (userId == null || _validRefresh[b['refreshToken']] != userId) {
        return _error(401, 'auth.invalid_refresh_token');
      }
      chosenBrand = b['tenantCode'] as String?;
      final login = accounts.keys.firstWhere((k) => _userId(k) == userId);
      return jsonOk(_authResponse(login, accounts[login]!.role, brand: true));
    }
    if (path == '$auth/refresh' && request.method == 'POST') {
      refreshCalls++;
      final b = body();
      final userId = refreshRefused
          ? null
          : _validRefresh.remove(b['refreshToken']);
      if (userId == null) return _error(401, 'auth.invalid_refresh_token');
      final login = accounts.keys.firstWhere((k) => _userId(k) == userId);
      return jsonOk(_authResponse(login, accounts[login]!.role, brand: true));
    }
    if (path == '$auth/logout' && request.method == 'POST') {
      final token = body()['refreshToken'] as String?;
      if (token != null) {
        loggedOut.add(token);
        _validRefresh.remove(token);
      }
      return http.Response('', 204);
    }
    final isMemberRoute =
        path.startsWith('/api/v1/customers/me') ||
        path == '/api/v1/orders/mine';
    if (!isMemberRoute) return null;
    final access = _bearer(request);
    if (access == null || !_validAccess.containsKey(access)) {
      return _error(401, 'auth.unauthorized');
    }
    if (path == '/api/v1/orders/mine') return jsonOk(myOrders);
    if (customerServiceDown) return _error(503, 'service.unavailable');
    if (path == '/api/v1/customers/me' && request.method == 'GET') {
      profileReads++;
      return jsonOk(_profile());
    }
    if (path == '/api/v1/customers/me' && request.method == 'PUT') {
      final b = body();
      profileWrites.add(b);
      fullName = b['fullName'] as String;
      phone = b['phone'] as String?;
      birthday = b['birthday'] as String?;
      return jsonOk(_profile());
    }
    if (path.startsWith('/api/v1/customers/me/notifications')) {
      final login = accounts.keys.firstWhere(
        (k) => _userId(k) == _validAccess[access],
      );
      final rows = inboxOf(login);
      if (path == '/api/v1/customers/me/notifications' &&
          request.method == 'GET') {
        inboxReads++;
        final size =
            int.tryParse(request.url.queryParameters['pageSize'] ?? '') ?? 20;
        final sorted = [...rows]
          ..sort(
            (a, b) => (b['createdAtUtc'] as String).compareTo(
              a['createdAtUtc'] as String,
            ),
          );
        return jsonOk({
          'items': sorted.take(size).toList(),
          'page': 1,
          'pageSize': size,
          'totalCount': rows.length,
        });
      }
      if (path == '/api/v1/customers/me/notifications/read-all' &&
          request.method == 'POST') {
        readAllCalls++;
        for (final r in rows) {
          r['isRead'] = true;
          r['readAtUtc'] ??= '2026-11-28T04:00:00Z';
        }
        return jsonOk({'unread': 0});
      }
      final read = RegExp(
        r'^/api/v1/customers/me/notifications/([^/]+)/read$',
      ).firstMatch(path);
      if (read != null && request.method == 'POST') {
        final row = rows.where((r) => r['id'] == read[1]);
        if (row.isEmpty) return _error(404, 'not_found');
        noteReads.add(read[1]!);
        row.first['isRead'] = true;
        row.first['readAtUtc'] ??= '2026-11-28T04:00:00Z';
        return jsonOk(row.first);
      }
    }
    if (path == '/api/v1/customers/me/vouchers' && request.method == 'GET') {
      return jsonOk({
        'items': vouchers,
        'page': 1,
        'pageSize': 50,
        'totalCount': vouchers.length,
      });
    }
    return _error(404, 'not_found');
  }

  Map<String, dynamic> _profile() => {
    'id': 'c0000000-0000-4000-8000-000000000001',
    'userId': 'x',
    'fullName': fullName,
    'email': 'khach@aicos.test',
    'phone': phone,
    'birthday': birthday,
    'marketingOptIn': false,
    'pointsBalance': points,
    'lifetimePoints': points,
    'tier': tier,
    'createdAtUtc': '2026-11-01T00:00:00Z',
  };

  http.Response _error(int status, String code) => jsonOk({
    'title': 'x',
    'status': status,
    'errorCode': code,
    'detail': 'SECRET-SERVER-DETAIL stack trace',
  }, status);

  http.Response _scan(http.Request request) {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final token = body['qrToken'];
    if (token != tableToken && token != otherTableToken) {
      return _error(404, 'not_found');
    }
    if (tableOrderingClosed) return _error(422, 'qr.ordering_closed');
    return jsonOk({
      'sessionToken': sessionToken,
      'sessionId': sessionId,
      'tenantId': 't0000000-0000-4000-8000-000000000001',
      'branchId': branchQ3,
      'tableId': 'd0000000-0000-4000-8000-000000000001',
      'tableCode': 'A05',
      'areaName': 'Tầng trệt',
      'openedAtUtc': '2026-11-25T03:00:00Z',
    });
  }

  static const _menuIds = {'p1', 'p2', 'p3', 'p4', 'p5'};
  static bool _known(String id) =>
      id == latteId || id == teaId || _menuIds.contains(id);
  static String _nameOf(String id) => id == latteId
      ? 'Latte'
      : id == teaId
      ? 'Trà đào'
      : 'Món $id';

  Map<String, dynamic> _cartView() {
    final lines = _cart.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    final views = [
      for (final l in lines)
        {
          'lineId': l.id,
          'productId': l.productId,
          'productName': _nameOf(l.productId),
          'quantity': l.quantity,
          'note': l.note.isEmpty ? null : l.note,
          'unitPrice': l.unit,
          'totalPrice': l.unit * l.quantity,
          'options': [
            for (final o in l.optionIds)
              {
                'optionId': o,
                'groupName': 'Size',
                'name': 'Size L',
                'priceDelta': 6000,
              },
          ],
          'problem': null,
        },
    ];
    return {
      'sessionId': sessionId,
      'lines': views,
      'itemCount': lines.fold<int>(0, (n, l) => n + l.quantity),
      'total': lines.fold<int>(0, (n, l) => n + l.unit * l.quantity),
      'hasProblems': false,
      'version': _version(),
    };
  }

  String _version() {
    final lines = _cart.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    return 'v${lines.map((l) => '${l.id}:${l.quantity}').join('|').hashCode.toRadixString(16)}';
  }

  http.Response _upsert(http.Request request) {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final quantity = body['quantity'] as int;
    final productId = body['productId'] as String;
    if (quantity > 99) return _error(400, 'validation_failed');
    if (!_known(productId)) {
      return _error(422, 'qr.item_unavailable');
    }
    final line = _Line(
      productId,
      quantity,
      (body['note'] as String?) ?? '',
      List<String>.from((body['optionIds'] as List?) ?? const []),
    );
    if (quantity == 0) {
      _cart.remove(line.id);
    } else {
      _cart[line.id] = line;
    }
    return jsonOk(_cartView());
  }

  http.Response _setQuantity(String lineId, http.Request request) {
    final line = _cart[lineId];
    if (line == null) return _error(404, 'not_found');
    final quantity =
        (jsonDecode(request.body) as Map<String, dynamic>)['quantity'] as int;
    if (quantity <= 0) {
      _cart.remove(lineId);
    } else {
      _cart[lineId] = _Line(
        line.productId,
        quantity,
        line.note,
        line.optionIds,
      );
    }
    return jsonOk(_cartView());
  }

  http.Response _checkout(http.Request request) {
    final key = request.headers['Idempotency-Key'];
    final body = request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;
    if (key != null && _byKey.containsKey(key)) {
      return jsonOk(_byKey[key], 200);
    }
    if (!sessionOpen) return _error(409, 'qr.session_closed');
    if (frozen) return _error(409, 'billing.session_frozen');
    if (_cart.isEmpty) return _error(422, 'qr.cart_empty');
    final version = body['cartVersion'];
    if (version != null && version != _version()) {
      return _error(409, 'qr.cart_changed');
    }
    final lines = _cart.values.toList();
    _cart.clear();
    _orderSeq++;
    final order = {
      'id': 'f0000000-0000-4000-8000-00000000000$_orderSeq',
      'orderCode': 'AIC-${1000 + _orderSeq}',
      'status': 'Confirmed',
      'paymentStatus': 'Unpaid',
      'note': body['note'],
      'createdAtUtc': '2026-11-25T03:0$_orderSeq:00Z',
      'finalAmount': lines.fold<int>(0, (n, l) => n + l.unit * l.quantity),
      'items': [
        for (final l in lines)
          {
            'id': 'i${l.id}',
            'productId': l.productId,
            'productName': _nameOf(l.productId),
            'unitPrice': l.unit,
            'quantity': l.quantity,
            'totalPrice': l.unit * l.quantity,
            'note': l.note.isEmpty ? null : l.note,
            'options': [
              for (final o in l.optionIds)
                {
                  'optionId': o,
                  'groupName': 'Size',
                  'name': 'Size L',
                  'priceDelta': 6000,
                },
            ],
          },
      ],
    };
    orders.add(order);
    // An order sent with a valid member token belongs to the member and shows up in "my orders".
    final memberToken = _bearer(request);
    if (memberToken != null && _validAccess.containsKey(memberToken)) {
      myOrders.add({
        'id': order['id'],
        'orderCode': order['orderCode'],
        'branchId': branchQ3,
        'status': 'Pending',
        'finalAmount': order['finalAmount'],
        'itemCount': (order['items'] as List).length,
        'createdAtUtc': order['createdAtUtc'],
        'items': [
          for (final i in order['items'] as List)
            {
              'productName': (i as Map)['productName'],
              'quantity': i['quantity'],
            },
        ],
      });
    }
    if (key != null) _byKey[key] = order;
    if (loseNextCheckoutAnswer) {
      loseNextCheckoutAnswer = false;
      throw http.ClientException('answer lost');
    }
    return jsonOk(order, 201);
  }

  http.Response _lookup(String key) {
    if (pendingLookup) return _error(409, 'qr.operation_pending');
    final order = _byKey[key];
    return order == null
        ? _error(404, 'qr.operation_not_found')
        : jsonOk(order);
  }

  Map<String, dynamic> _bill() {
    final total = orders.fold<int>(0, (n, o) => n + (o['finalAmount'] as int));
    return {
      'sessionId': sessionId,
      'tableCode': 'A05',
      'status': sessionOpen ? 'Open' : 'Closed',
      'orders': [
        for (final o in orders)
          {
            'orderId': o['id'],
            'orderCode': o['orderCode'],
            'status': o['status'],
            'paymentStatus': o['paymentStatus'],
            'createdAtUtc': o['createdAtUtc'],
            'finalAmount': o['finalAmount'],
            'items': o['items'],
          },
      ],
      'total': total,
      'paid': paidInFull ? total : 0,
      'due': paidInFull ? 0 : total,
      'checkoutLocked': frozen,
    };
  }

  /// The live channels opened so far (newest last), so a test can play the server's hub.
  final channels = <FakeLiveChannel>[];

  /// A guest-side repository wired to this fake. The live channel is a fake one the test drives; [timing] shortens the waits.
  MainCustomerRepository repository({LiveTiming timing = const LiveTiming()}) =>
      MainCustomerRepository(
        MainBackendClient(
          baseUrl: Uri.parse('http://gateway.test'),
          client: client,
        ),
        tenantCode: 'aicos-cashier-local',
        liveChannel: (url, handlers) {
          final channel = FakeLiveChannel(url, handlers);
          channels.add(channel);
          return channel;
        },
        liveTiming: timing,
      );
}

/// Stands in for the SignalR hub: the test decides when it connects, what it says and when it drops.
class FakeLiveChannel implements GuestLiveChannel {
  FakeLiveChannel(this.url, this.handlers);
  final Uri url;
  final LiveHandlers handlers;

  /// Set before the channel is opened to make the connection fail.
  static bool failToConnect = false;
  var started = false, stopped = false;

  @override
  Future<void> start() async {
    if (failToConnect) throw StateError('hub unreachable');
    started = true;
    handlers.onConnection(true);
  }

  @override
  Future<void> stop() async => stopped = true;

  void orderChanged() => handlers.onOrder();
  void sessionClosed() => handlers.onSession();
  void drop() => handlers.onConnection(false);
  void back() => handlers.onConnection(true);
}

class _Failure {
  const _Failure({this.status, this.code});
  final int? status;
  final String? code;
}

class _Line {
  _Line(this.productId, this.quantity, this.note, this.optionIds);
  final String productId, note;
  final int quantity;
  final List<String> optionIds;

  int get unit =>
      (productId == latteId ? 35000 : 49000) + optionIds.length * 6000;

  /// Same product, note and options = same line, as on the server.
  String get id {
    final key = '$productId|$note|${([...optionIds]..sort()).join(',')}';
    final h = key.hashCode & 0xFFFFFFFFFFFF;
    return '00000000-0000-4000-8000-${h.toRadixString(16).padLeft(12, '0')}';
  }
}
