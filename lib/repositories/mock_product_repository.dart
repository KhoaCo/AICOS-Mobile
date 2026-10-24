import '../models/order_creation_models.dart';
import 'product_catalog_repository.dart';

class MockProductRepository implements ProductCatalogRepository {
  const MockProductRepository();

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

  List<Topping> get toppings => const [
    Topping(id: 'sen', name: 'Hạt sen ninh mềm', price: 10000),
    Topping(id: 'cunang', name: 'Thạch củ năng giòn', price: 8000),
    Topping(id: 'macchiato', name: 'Kem Cheese Macchiato', price: 12000),
    Topping(id: 'thachcf', name: 'Thạch cà phê phin', price: 8000),
    Topping(id: 'whip', name: 'Kem Whipping béo ngậy', price: 10000),
    Topping(id: 'caramel', name: 'Sốt Caramel thủ công', price: 6000),
    Topping(id: 'dao', name: 'Miếng đào ngâm giòn', price: 10000),
    Topping(id: 'tranchau', name: 'Trân châu trắng 3Q', price: 8000),
    Topping(id: 'matcha', name: 'Thạch Trà xanh Uji', price: 9000),
    Topping(id: 'aloe', name: 'Nha đam đường phèn', price: 8000),
    Topping(id: 'shot', name: 'Thêm 1 Shot Espresso', price: 12000),
  ];

  List<Product> get products => const [
    Product(
      id: 'p1',
      name: 'Phin Sữa Đá Đậm Vị',
      category: ProductCategory.coffee,
      price: 35000,
      description:
          'Hạt Robusta Buôn Ma Thuột phin chậm truyền thống, sữa đặc thơm ngậy',
      icon: '☕',
      available: true,
      sizes: [
        ProductSize(name: 'S', extraPrice: 0),
        ProductSize(name: 'M', extraPrice: 6000),
        ProductSize(name: 'L', extraPrice: 10000),
      ],
      allowedToppingIds: _allToppingIds,
      suggestedToppingIds: ['thachcf', 'whip', 'caramel', 'shot'],
    ),
    Product(
      id: 'p2',
      name: 'Bạc Xỉu Hạnh Nhân',
      category: ProductCategory.coffee,
      price: 45000,
      description:
          'Nhiều sữa ít cà phê, hòa quyện sốt hạnh nhân béo ngậy thơm nức',
      icon: '🥛',
      available: true,
      sizes: [
        ProductSize(name: 'S', extraPrice: 0),
        ProductSize(name: 'M', extraPrice: 6000),
        ProductSize(name: 'L', extraPrice: 10000),
      ],
      allowedToppingIds: _allToppingIds,
      suggestedToppingIds: ['thachcf', 'whip', 'caramel', 'shot'],
    ),
    Product(
      id: 'p3',
      name: 'Trà Sen Vàng Hạt Sen',
      category: ProductCategory.tea,
      price: 45000,
      description:
          'Trà Oolong thanh mát, hạt sen hầm mềm bùi, thạch củ năng giòn ngọt',
      icon: '🪷',
      available: true,
      sizes: [
        ProductSize(name: 'S', extraPrice: 0),
        ProductSize(name: 'M', extraPrice: 6000),
        ProductSize(name: 'L', extraPrice: 10000),
      ],
      allowedToppingIds: _allToppingIds,
      suggestedToppingIds: [
        'sen',
        'cunang',
        'macchiato',
        'dao',
        'tranchau',
        'aloe',
      ],
    ),
    Product(
      id: 'p4',
      name: 'Trà Đào Cam Sả Tươi',
      category: ProductCategory.tea,
      price: 49000,
      description:
          'Vị đào thơm lừng kết hợp cam vàng mọng nước và hương sả nồng ấm',
      icon: '🍑',
      available: true,
      sizes: [
        ProductSize(name: 'S', extraPrice: 0),
        ProductSize(name: 'M', extraPrice: 6000),
        ProductSize(name: 'L', extraPrice: 10000),
      ],
      allowedToppingIds: _allToppingIds,
      suggestedToppingIds: [
        'sen',
        'cunang',
        'macchiato',
        'dao',
        'tranchau',
        'aloe',
      ],
    ),
    Product(
      id: 'p5',
      name: 'Freeze Trà Xanh Macchiato',
      category: ProductCategory.freeze,
      price: 59000,
      description:
          'Matcha Uji Nhật Bản xay đá tuyết mịn màng, thạch trà xanh giòn dai',
      icon: '🍵',
      available: true,
      sizes: [
        ProductSize(name: 'M', extraPrice: 0),
        ProductSize(name: 'L', extraPrice: 8000),
      ],
      allowedToppingIds: _allToppingIds,
      suggestedToppingIds: [
        'macchiato',
        'thachcf',
        'whip',
        'caramel',
        'matcha',
      ],
      supportsIce: false,
    ),
    Product(
      id: 'p6',
      name: 'Caramel Phin Freeze',
      category: ProductCategory.freeze,
      price: 59000,
      description:
          'Cà phê phin đá xay cùng sốt caramel thủ công ngọt bùi quyến rũ',
      icon: '🍮',
      available: true,
      sizes: [
        ProductSize(name: 'M', extraPrice: 0),
        ProductSize(name: 'L', extraPrice: 8000),
      ],
      allowedToppingIds: _allToppingIds,
      suggestedToppingIds: [
        'macchiato',
        'thachcf',
        'whip',
        'caramel',
        'matcha',
      ],
      supportsIce: false,
    ),
    Product(
      id: 'p7',
      name: 'Nước Ép Dưa Hấu Bạc Hà',
      category: ProductCategory.juice,
      price: 45000,
      description: '100% dưa hấu tươi nguyên chất ép chậm thanh mát giải nhiệt',
      icon: '🍉',
      available: true,
      sizes: [
        ProductSize(name: 'M', extraPrice: 0),
        ProductSize(name: 'L', extraPrice: 6000),
      ],
      allowedToppingIds: _allToppingIds,
      suggestedToppingIds: ['aloe'],
    ),
    Product(
      id: 'p8',
      name: 'Croissant Bơ Tỏi Nướng',
      category: ProductCategory.other,
      price: 32000,
      description: 'Bánh sừng bò nóng giòn thơm bơ tỏi',
      icon: '🥐',
      available: false,
      sizes: [ProductSize(name: 'Phần', extraPrice: 0)],
      allowedToppingIds: [],
      supportsSugar: false,
      supportsIce: false,
    ),
  ];

  @override
  ProductCatalogData get initialData =>
      ProductCatalogData(products: products, toppings: toppings);

  @override
  Future<ProductCatalogData> load() async => initialData;
}
