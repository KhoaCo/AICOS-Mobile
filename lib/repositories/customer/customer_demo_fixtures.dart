import '../../models/customer/customer_models.dart';
import '../../models/customer/indoor_map_models.dart';
import '../../models/order_creation_models.dart';
import '../mock_product_repository.dart';
import '../product_catalog_repository.dart';

/// Labelled Demo data for the Guest/Customer flows. None of it comes from, or is sent to, a Backend.
abstract final class CustomerDemoFixtures {
  static const branches = [
    CustomerBranch(
      id: 'q3',
      name: 'Hồ Con Rùa (Q.3)',
      address: '1 Công trường Quốc Tế, Phường Võ Thị Sáu, Quận 3',
      hours: '07:00 – 22:30 hằng ngày',
      phone: '1900 8888',
    ),
    CustomerBranch(
      id: 'q1',
      name: 'Nguyễn Huệ (Q.1)',
      address: '36 Nguyễn Huệ, Phường Bến Nghé, Quận 1',
      hours: '07:30 – 23:00 hằng ngày',
      phone: '1900 8888',
    ),
    CustomerBranch(
      id: 'pn',
      name: 'Phan Xích Long (Phú Nhuận)',
      address: '120 Phan Xích Long, Phường 2, Quận Phú Nhuận',
      hours: '07:00 – 22:00 hằng ngày',
      phone: '1900 8888',
    ),
  ];

  static const banners = [
    PromoBanner(
      id: 'b1',
      title: 'Phin Sữa Đá Đậm Vị',
      subtitle: 'Robusta Buôn Ma Thuột pha phin chậm, vị đậm đà đúng gu.',
      icon: '☕',
      productId: 'p1',
    ),
    PromoBanner(
      id: 'b2',
      title: 'Trà trái cây mùa hè',
      subtitle: 'Trà Đào Cam Sả và Trà Vải Hoa Hồng thanh mát.',
      icon: '🍑',
      productId: 'p4',
    ),
    PromoBanner(
      id: 'b3',
      title: 'Freeze mát lạnh',
      subtitle: 'Đá xay mịn, thạch giòn – gọi tại bàn bằng QR.',
      icon: '🍵',
      productId: 'p5',
    ),
  ];

  static const featuredProductIds = ['p1', 'p4', 'p5', 'p9', 'p13'];

  static const customer = CustomerIdentity(
    id: 'cus-demo-0001',
    displayName: 'Nguyễn Minh Anh',
    email: 'khach.demo@aicos.vn',
    phone: '0900 000 111',
    tier: 'Thành viên Bạc',
    points: 1280,
  );
  static const customerPassword = 'Demo@123';

  static final vouchers = [
    CustomerVoucher(
      id: 'v-birthday',
      title: 'Quà sinh nhật (Demo)',
      description: 'Một món nước bất kỳ trong tháng sinh nhật.',
      code: 'BDAY-DEMO',
      expiresAt: DateTime(2026, 12, 31),
      birthday: true,
    ),
    CustomerVoucher(
      id: 'v-weekday',
      title: 'Ưu đãi ngày thường (Demo)',
      description: 'Áp dụng cho đơn uống tại quán từ thứ Hai đến thứ Năm.',
      code: 'WEEKDAY-DEMO',
      expiresAt: DateTime(2026, 12, 15),
    ),
    CustomerVoucher(
      id: 'v-member',
      title: 'Điểm thành viên (Demo)',
      description: 'Đổi 500 điểm lấy một phần bánh nhỏ.',
      code: 'POINT-DEMO',
      expiresAt: DateTime(2027, 1, 31),
    ),
  ];

  static final pastOrders = [
    CustomerPastOrder(
      code: 'LS-0912',
      branchName: 'Hồ Con Rùa (Q.3)',
      date: DateTime(2026, 11, 20, 9, 12),
      total: 94000,
      summary: 'Phin Sữa Đá Đậm Vị, Trà Đào Cam Sả Tươi',
    ),
    CustomerPastOrder(
      code: 'LS-0877',
      branchName: 'Nguyễn Huệ (Q.1)',
      date: DateTime(2026, 11, 14, 15, 40),
      total: 118000,
      summary: 'Freeze Trà Xanh Macchiato x2',
    ),
    CustomerPastOrder(
      code: 'LS-0801',
      branchName: 'Hồ Con Rùa (Q.3)',
      date: DateTime(2026, 11, 2, 19, 5),
      total: 77000,
      summary: 'Bạc Xỉu Hạnh Nhân, Croissant Bơ Tỏi Nướng',
    ),
  ];

  /// Demo suggestions are a fixed list derived from [pastOrders]; this is not an AI recommendation.
  static const suggestionProductIds = ['p1', 'p5', 'p4'];

  static List<CustomerNotification> publicNotifications(DateTime now) => [
    CustomerNotification(
      id: 'promo-welcome',
      kind: CustomerNotificationKind.promo,
      title: 'Chào mừng đến AICOS Coffee',
      message: 'Quét QR tại bàn để gọi món ngay trên điện thoại.',
      createdAt: now.subtract(const Duration(days: 1)),
    ),
    CustomerNotification(
      id: 'promo-seasonal',
      kind: CustomerNotificationKind.promo,
      title: 'Thực đơn mùa mới (Demo)',
      message: 'Trà Vải Hoa Hồng và Cà Phê Muối đã có mặt tại mọi chi nhánh.',
      createdAt: now.subtract(const Duration(hours: 6)),
    ),
  ];

  static CustomerNotification personalNotification(DateTime now) =>
      CustomerNotification(
        id: 'promo-birthday-${customer.id}',
        kind: CustomerNotificationKind.promo,
        title: 'Quà sinh nhật dành cho bạn (Demo)',
        message: 'Mở Ưu đãi trong tab Cá nhân để xem mã quà sinh nhật.',
        createdAt: now.subtract(const Duration(hours: 2)),
        customerId: customer.id,
      );

  // ---- QR fixtures ----------------------------------------------------------------------------------------------

  static const qrFixtures = [
    QrFixture(
      code: 'AICOS-DEMO-Q3-T05',
      label: 'Bàn T05 · Hồ Con Rùa · Tầng 1',
      hint: 'Hợp lệ',
    ),
    QrFixture(
      code: 'AICOS-DEMO-Q3-T14',
      label: 'Bàn T14 · Hồ Con Rùa · Tầng 2',
      hint: 'Hợp lệ, khác tầng',
    ),
    QrFixture(
      code: 'AICOS-DEMO-Q1-A03',
      label: 'Bàn A03 · Nguyễn Huệ · Tầng trệt',
      hint: 'Hợp lệ, chi nhánh khác',
    ),
    QrFixture(
      code: 'AICOS-DEMO-PN-B09',
      label: 'Bàn B09 · Phan Xích Long · Tầng 1',
      hint: 'Hợp lệ, chưa có vị trí trên bản đồ',
    ),
    QrFixture(
      code: 'AICOS-DEMO-EXPIRED',
      label: 'QR đã hết hạn',
      hint: 'Lỗi: hết hạn',
    ),
    QrFixture(
      code: 'AICOS-DEMO-CLOSED',
      label: 'Bàn đã đóng phiên',
      hint: 'Lỗi: phiên đã đóng',
    ),
    QrFixture(
      code: 'AICOS-DEMO-LOCKED',
      label: 'Bàn đang khóa thanh toán',
      hint: 'Lỗi: khóa checkout',
    ),
    QrFixture(
      code: 'HTTP://KHONG-PHAI-AICOS',
      label: 'Mã không phải của AICOS',
      hint: 'Lỗi: sai định dạng',
    ),
  ];

  static TableSession? sessionFor(String code) => switch (code) {
    'AICOS-DEMO-Q3-T05' => const TableSession(
      id: '5f3c9a10-7b21-4c0e-9a55-000000000005',
      branchId: 'q3',
      tableCode: 'T05',
      floorId: 'f1',
      floorLabel: 'Tầng 1',
      zoneLabel: 'Khu cửa sổ',
    ),
    'AICOS-DEMO-Q3-T14' => const TableSession(
      id: '5f3c9a10-7b21-4c0e-9a55-000000000014',
      branchId: 'q3',
      tableCode: 'T14',
      floorId: 'f2',
      floorLabel: 'Tầng 2',
      zoneLabel: 'Khu ban công',
    ),
    'AICOS-DEMO-Q1-A03' => const TableSession(
      id: '5f3c9a10-7b21-4c0e-9a55-0000000000a3',
      branchId: 'q1',
      tableCode: 'A03',
      floorId: 'f1',
      floorLabel: 'Tầng trệt',
      zoneLabel: 'Khu sân vườn',
    ),
    'AICOS-DEMO-PN-B09' => const TableSession(
      id: '5f3c9a10-7b21-4c0e-9a55-0000000000b9',
      branchId: 'pn',
      tableCode: 'B09',
      floorId: 'f1',
      floorLabel: 'Tầng 1',
      zoneLabel: 'Khu trong nhà',
    ),
    'AICOS-DEMO-CLOSED' => const TableSession(
      id: '5f3c9a10-7b21-4c0e-9a55-0000000000c1',
      branchId: 'q3',
      tableCode: 'T09',
      floorId: 'f1',
      floorLabel: 'Tầng 1',
      zoneLabel: 'Khu trong nhà',
      status: TableSessionStatus.closed,
    ),
    'AICOS-DEMO-LOCKED' => const TableSession(
      id: '5f3c9a10-7b21-4c0e-9a55-0000000000d1',
      branchId: 'q3',
      tableCode: 'T10',
      floorId: 'f1',
      floorLabel: 'Tầng 1',
      zoneLabel: 'Khu trong nhà',
      checkoutLocked: true,
    ),
    _ => null,
  };

  // ---- Menu ---------------------------------------------------------------------------------------------------

  static const _allToppingIds = [
    'sen',
    'cunang',
    'macchiato',
    'thachcf',
    'whip',
    'caramel',
    'dao',
    'tranchau',
    'matcha',
    'aloe',
    'shot',
  ];

  static const _drinkSizes = [
    ProductSize(name: 'S', extraPrice: 0),
    ProductSize(name: 'M', extraPrice: 6000),
    ProductSize(name: 'L', extraPrice: 10000),
  ];

  static ProductCatalogData catalog() {
    const base = MockProductRepository();
    return ProductCatalogData(
      toppings: base.toppings,
      products: [
        ...base.products,
        const Product(
          id: 'p9',
          name: 'Cà Phê Muối Kem Béo Đặc Biệt Phiên Bản Giới Hạn Mùa Thu Đông',
          category: ProductCategory.coffee,
          price: 52000,
          description:
              'Cà phê phin phủ kem muối béo mịn, vị mặn ngọt cân bằng, uống nóng hoặc lạnh',
          icon: '🧂',
          available: true,
          sizes: _drinkSizes,
          allowedToppingIds: _allToppingIds,
          suggestedToppingIds: ['thachcf', 'whip', 'shot'],
        ),
        const Product(
          id: 'p10',
          name: 'Trà Vải Hoa Hồng',
          category: ProductCategory.tea,
          price: 49000,
          description: 'Trà hoa hồng thơm nhẹ cùng vải thiều ngâm mọng nước',
          icon: '🌹',
          available: true,
          sizes: _drinkSizes,
          allowedToppingIds: _allToppingIds,
          suggestedToppingIds: ['tranchau', 'aloe', 'dao'],
        ),
        const Product(
          id: 'p11',
          name: 'Sinh Tố Bơ Sáp',
          category: ProductCategory.juice,
          price: 55000,
          description:
              'Bơ sáp Đắk Lắk xay mịn cùng sữa tươi, béo ngậy tự nhiên',
          icon: '🥑',
          available: true,
          sizes: [
            ProductSize(name: 'M', extraPrice: 0),
            ProductSize(name: 'L', extraPrice: 8000),
          ],
          allowedToppingIds: ['whip', 'caramel'],
          suggestedToppingIds: ['whip'],
          supportsIce: false,
        ),
        const Product(
          id: 'p12',
          name: 'Bánh Tiramisu',
          category: ProductCategory.other,
          price: 45000,
          description: 'Bánh tiramisu cacao phủ bột cà phê, dùng kèm nước',
          icon: '🍰',
          available: true,
          sizes: [ProductSize(name: 'Phần', extraPrice: 0)],
          allowedToppingIds: [],
          supportsSugar: false,
          supportsIce: false,
        ),
        const Product(
          id: 'p13',
          name: 'Cacao Đá Xay Oreo',
          category: ProductCategory.freeze,
          price: 62000,
          description: 'Cacao đá xay cùng bánh Oreo nghiền và kem whipping',
          icon: '🍫',
          available: true,
          sizes: [
            ProductSize(name: 'M', extraPrice: 0),
            ProductSize(name: 'L', extraPrice: 8000),
          ],
          allowedToppingIds: _allToppingIds,
          suggestedToppingIds: ['whip', 'caramel'],
          supportsIce: false,
        ),
      ],
    );
  }

  // ---- Indoor maps --------------------------------------------------------------------------------------------

  static IndoorLayout? layoutFor(String branchId) => switch (branchId) {
    'q3' => _layoutQ3,
    'q1' => _layoutQ1,
    'pn' => _layoutPn,
    _ => null,
  };

  static const _layoutQ3 = IndoorLayout(
    branchId: 'q3',
    version: 3,
    floors: [
      MapFloor(
        id: 'f1',
        label: 'Tầng 1',
        aspectRatio: 1.35,
        facilities: [
          MapFacility(type: FacilityType.entrance, x: .42, y: .86, w: .16),
          MapFacility(type: FacilityType.cashier, x: .05, y: .72, w: .16),
          MapFacility(type: FacilityType.bar, x: .05, y: .08, w: .24, h: .16),
          MapFacility(type: FacilityType.wc, x: .82, y: .08, w: .13),
          MapFacility(type: FacilityType.stairs, x: .84, y: .44, w: .12),
          MapFacility(
            type: FacilityType.aircon,
            x: .34,
            y: .06,
            w: .42,
            h: .66,
            note: 'Khu trong nhà có máy lạnh',
          ),
        ],
        plants: [MapPoint(.30, .82), MapPoint(.78, .74), MapPoint(.91, .30)],
        tables: [
          MapTable('T01', .40, .20),
          MapTable('T02', .58, .20, occupied: true),
          MapTable('T03', .40, .40),
          MapTable('T04', .58, .40, occupied: true),
          MapTable('T05', .40, .60),
          MapTable('T06', .58, .60),
          MapTable('T09', .14, .38, occupied: true),
          MapTable('T10', .14, .58),
        ],
      ),
      MapFloor(
        id: 'f2',
        label: 'Tầng 2',
        aspectRatio: 1.35,
        facilities: [
          MapFacility(type: FacilityType.stairs, x: .05, y: .42, w: .12),
          MapFacility(type: FacilityType.wc, x: .82, y: .08, w: .13),
          MapFacility(
            type: FacilityType.balcony,
            x: .22,
            y: .74,
            w: .56,
            h: .14,
            note: 'Ban công nhìn ra công viên',
          ),
          MapFacility(
            type: FacilityType.aircon,
            x: .24,
            y: .08,
            w: .52,
            h: .60,
            note: 'Khu trong nhà có máy lạnh',
          ),
        ],
        plants: [MapPoint(.12, .88), MapPoint(.90, .70)],
        tables: [
          MapTable('T11', .34, .20),
          MapTable('T12', .54, .20, occupied: true),
          MapTable('T13', .34, .40),
          MapTable('T14', .54, .40),
          MapTable('T15', .30, .60, occupied: true),
          MapTable('T16', .62, .60),
        ],
      ),
      MapFloor(
        id: 'f3',
        label: 'Tầng 3',
        aspectRatio: 1.35,
        facilities: [
          MapFacility(type: FacilityType.stairs, x: .05, y: .42, w: .12),
          MapFacility(type: FacilityType.wc, x: .82, y: .08, w: .13),
          MapFacility(
            type: FacilityType.outdoor,
            x: .22,
            y: .08,
            w: .56,
            h: .70,
            note: 'Sân thượng ngoài trời',
          ),
        ],
        plants: [MapPoint(.12, .84), MapPoint(.90, .70)],
        tables: [
          MapTable('T21', .36, .22),
          MapTable('T22', .60, .22, occupied: true),
          MapTable('T23', .36, .50),
          MapTable('T24', .60, .50),
        ],
      ),
    ],
  );

  static const _layoutQ1 = IndoorLayout(
    branchId: 'q1',
    version: 1,
    floors: [
      MapFloor(
        id: 'f1',
        label: 'Tầng trệt',
        aspectRatio: 1.5,
        facilities: [
          MapFacility(type: FacilityType.entrance, x: .42, y: .86, w: .16),
          MapFacility(type: FacilityType.cashier, x: .06, y: .70, w: .16),
          MapFacility(type: FacilityType.bar, x: .06, y: .10, w: .24, h: .16),
          MapFacility(type: FacilityType.wc, x: .82, y: .10, w: .12),
          MapFacility(
            type: FacilityType.outdoor,
            x: .34,
            y: .46,
            w: .6,
            h: .34,
            note: 'Sân vườn ngoài trời',
          ),
        ],
        plants: [MapPoint(.14, .40), MapPoint(.30, .86)],
        tables: [
          MapTable('A01', .40, .14),
          MapTable('A02', .60, .14, occupied: true),
          MapTable('A03', .46, .60),
          MapTable('A04', .68, .60, occupied: true),
          MapTable('A05', .84, .62),
        ],
      ),
    ],
  );

  static const _layoutPn = IndoorLayout(
    branchId: 'pn',
    version: 2,
    floors: [
      MapFloor(
        id: 'f1',
        label: 'Tầng 1',
        aspectRatio: 1.3,
        facilities: [
          MapFacility(type: FacilityType.entrance, x: .42, y: .86, w: .16),
          MapFacility(type: FacilityType.cashier, x: .06, y: .72, w: .16),
          MapFacility(type: FacilityType.bar, x: .06, y: .08, w: .24, h: .16),
          MapFacility(type: FacilityType.wc, x: .82, y: .08, w: .13),
          MapFacility(type: FacilityType.stairs, x: .84, y: .46, w: .12),
        ],
        plants: [MapPoint(.12, .36), MapPoint(.90, .80)],
        tables: [
          MapTable('B01', .40, .16),
          MapTable('B02', .60, .16, occupied: true),
          MapTable('B03', .40, .38),
          MapTable('B04', .60, .38),
          MapTable('B05', .40, .60, occupied: true),
          MapTable('B06', .60, .60),
        ],
      ),
      MapFloor(
        id: 'f2',
        label: 'Sân thượng',
        aspectRatio: 1.3,
        facilities: [
          MapFacility(type: FacilityType.stairs, x: .05, y: .44, w: .12),
          MapFacility(
            type: FacilityType.outdoor,
            x: .22,
            y: .08,
            w: .72,
            h: .72,
            note: 'Sân thượng ngoài trời',
          ),
        ],
        plants: [MapPoint(.30, .84), MapPoint(.88, .76)],
        tables: [
          MapTable('S01', .34, .22),
          MapTable('S02', .62, .22),
          MapTable('S03', .34, .52),
          MapTable('S04', .62, .52),
        ],
      ),
    ],
  );
}

class QrFixture {
  const QrFixture({
    required this.code,
    required this.label,
    required this.hint,
  });
  final String code, label, hint;
}
