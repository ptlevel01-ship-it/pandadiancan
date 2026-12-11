import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'address_location_picker_stub.dart'
    if (dart.library.html) 'address_location_picker_web.dart';
import 'l10n.dart';
import 'source_video_stub.dart' if (dart.library.html) 'source_video_web.dart';
import 'web_history_stub.dart'
    if (dart.library.html) 'web_history_web.dart'
    as web_history;

String? _initialWebSourceRoute;

void main() {
  _initialWebSourceRoute = Uri.base.queryParameters['route'];
  runApp(const YunbeiApp());
}

const customerWebUrl = String.fromEnvironment('CUSTOMER_WEB_URL');

const _loginRequiredSourceRoutes = {
  'addressManagement',
  'addressForm',
  'profile',
  'memberCode',
  'equityCards',
  'equityCardHistory',
  'equityCardDetail',
  'equityCardOrderDetail',
  'collectPoints',
  'points',
  'pointsMallCheckout',
  'pointsMallOrders',
  'pointsMallOrderDetail',
  'personalPayment',
  'pointsOrders',
  'queueDetail',
  'reservationDetail',
  'couponSelect',
  'inStoreCheckout',
  'recharge',
  'balance',
};

class YunbeiApp extends StatefulWidget {
  const YunbeiApp({super.key});
  @override
  State<YunbeiApp> createState() => _YunbeiAppState();
}

class _YunbeiAppState extends State<YunbeiApp> {
  final language = LanguageController();
  late final CustomerAppState app = CustomerAppState(ApiClient());
  final navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    web_history.setRouteHandler((route) {
      final context = navigatorKey.currentContext;
      if (context == null || !context.mounted) return;
      _openLayoutLink(context, route, app.isLoggedIn);
    });
    language.load();
    app.load();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: language,
    builder: (context, _) => AppScope(
      language: language,
      app: app,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        title: '云贝餐饮',
        theme: ThemeData(
          useMaterial3: true,
          fontFamilyFallback: const [
            'Noto Sans SC',
            'Microsoft YaHei',
            'sans-serif',
          ],
          scaffoldBackgroundColor: const Color(0xfff7f7f7),
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff007a53)),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: Color(0xff222222),
            elevation: 0,
            centerTitle: true,
          ),
        ),
        navigatorObservers: [web_history.observer],
        builder: (context, child) => Stack(
          fit: StackFit.expand,
          children: [
            if (child != null) child,
            Positioned(
              right: 12,
              bottom: 112,
              child: SafeArea(
                child: _LanguageSettingsButton(
                  language: language,
                  onPressed: () => navigatorKey.currentState?.push(
                    MaterialPageRoute(builder: (_) => const LanguagePage()),
                  ),
                ),
              ),
            ),
          ],
        ),
        home: (kIsWeb && (_initialWebSourceRoute?.isNotEmpty ?? false))
            ? WebRouteEntryPage(sourceRoute: _initialWebSourceRoute!)
            : (Uri.base.queryParameters['couponGiftId']?.isNotEmpty ?? false)
            ? CouponGiftReceivePage(
                id: Uri.base.queryParameters['couponGiftId']!,
              )
            : Uri.base.queryParameters['scan'] == 'order'
            ? const ScanOrderPage()
            : (Uri.base.queryParameters['partyAid']?.isNotEmpty ?? false)
            ? InvitationPage(partyAid: Uri.base.queryParameters['partyAid'])
            : const RootPage(),
      ),
    ),
  );

  @override
  void dispose() {
    language.dispose();
    app.dispose();
    super.dispose();
  }
}

class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.language,
    required this.app,
    required super.child,
  });
  final LanguageController language;
  final CustomerAppState app;
  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;
  @override
  bool updateShouldNotify(AppScope oldWidget) => true;
}

Widget _sourceTabBar(
  BuildContext context, {
  int? rootTab,
  String? currentRoute,
}) {
  final app = AppScope.of(context).app;
  final language = AppScope.of(context).language;
  final defaultRoutes = const [
    'pages/index/index',
    'pages/index/goods',
    'pages/index/order-index',
    'pages/index/my-index',
  ];
  final fallbackIcons = const ['home', 'index', 'order', 'my'];
  final fallbackLabels = const ['home', 'order', 'orders', 'mine'];
  dynamic rawNav = app.layout['nav'];
  if (rawNav is String) {
    try {
      rawNav = jsonDecode(rawNav);
    } catch (_) {
      rawNav = null;
    }
  }
  final nav = rawNav is Map ? Map<String, dynamic>.from(rawNav) : {};
  dynamic rawItems = nav['list'];
  if (rawItems is String) {
    try {
      rawItems = jsonDecode(rawItems);
    } catch (_) {
      rawItems = null;
    }
  }
  final configuredItems = rawItems is List ? rawItems : <dynamic>[];
  final configured = configuredItems.isNotEmpty;
  final items = configured
      ? configuredItems
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
      : [
          for (var index = 0; index < defaultRoutes.length; index++)
            <String, dynamic>{
              'url': defaultRoutes[index],
              'title': language.text(fallbackLabels[index]),
              '_asset': fallbackIcons[index],
            },
        ];
  final targetRoute =
      currentRoute ??
      (rootTab != null && rootTab >= 0 && rootTab < defaultRoutes.length
          ? defaultRoutes[rootTab]
          : null);
  String routePath(String value) {
    final path = Uri.tryParse(value)?.path ?? value.split('?').first;
    return path.replaceFirst(RegExp(r'^/+'), '');
  }

  final selectedIndex = targetRoute == null
      ? -1
      : items.indexWhere(
          (item) => routePath('${item['url'] ?? ''}') == routePath(targetRoute),
        );
  if (selectedIndex < 0) return const SizedBox.shrink();

  final background = _parseColor('${nav['bg'] ?? ''}') ?? Colors.white;
  final activeColor =
      _parseColor('${nav['checkColor'] ?? ''}') ?? const Color(0xff333333);
  final inactiveColor =
      _parseColor('${nav['unCheckColor'] ?? ''}') ?? const Color(0xff888888);
  final borderColor =
      _parseColor('${nav['colorLine'] ?? ''}') ?? const Color(0x1a000000);
  final floating = '${nav['pType'] ?? ''}' == '2';
  final raised = '${nav['type'] ?? ''}' == '2';
  final raiseIndex = int.tryParse('${nav['sv'] ?? '2'}') ?? 2;
  String itemTitle(Map<String, dynamic> item) {
    final route = routePath('${item['url'] ?? ''}');
    final index = defaultRoutes.indexOf(route);
    if (index < 0) return '${item['title'] ?? ''}';
    const aliases = [
      ['首页', 'Home', 'Beranda'],
      ['点单', 'Menu'],
      ['订单', 'Orders', 'Pesanan'],
      ['我的', 'My Account', 'Akun Saya'],
    ];
    return aliases[index].contains('${item['title'] ?? ''}')
        ? language.text(fallbackLabels[index])
        : '${item['title'] ?? ''}';
  }

  Widget itemIcon(Map<String, dynamic> item, bool selected, int index) {
    final source = '${selected ? item['iconSelect'] ?? '' : item['icon'] ?? ''}'
        .trim();
    final fallback = '${item['_asset'] ?? fallbackIcons[index % 4]}';
    if (source.isEmpty) {
      return Image.asset(
        'assets/tabbar/$fallback${selected ? '_selected' : ''}.png',
        width: 25,
        height: 25,
        fit: BoxFit.contain,
      );
    }
    if (source.startsWith('assets/')) {
      return Image.asset(source, width: 25, height: 25, fit: BoxFit.contain);
    }
    final parsed = Uri.tryParse(source);
    final imageUrl = parsed?.hasAuthority == true
        ? source
        : Uri.tryParse(app.api.baseUrl)?.resolve(source).toString() ?? source;
    return Image.network(
      imageUrl,
      width: 25,
      height: 25,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Image.asset(
        'assets/tabbar/$fallback${selected ? '_selected' : ''}.png',
        width: 25,
        height: 25,
        fit: BoxFit.contain,
      ),
    );
  }

  return SafeArea(
    top: false,
    child: Container(
      height: 58,
      margin: floating
          ? const EdgeInsets.fromLTRB(12, 0, 12, 8)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: background,
        border: floating ? null : Border(top: BorderSide(color: borderColor)),
        borderRadius: floating ? BorderRadius.circular(30) : null,
        boxShadow: floating
            ? const [BoxShadow(color: Color(0x40000000), blurRadius: 10)]
            : null,
      ),
      child: Row(
        children: [
          for (var index = 0; index < items.length; index++)
            Expanded(
              child: InkWell(
                onTap: () {
                  final url = '${items[index]['url'] ?? ''}';
                  final key = _layoutRouteKey(url);
                  final tab = switch (key) {
                    'rootHome' => 0,
                    'menu' => 1,
                    'orders' || 'rootOrders' => 2,
                    'rootMine' => 3,
                    _ => null,
                  };
                  if (tab != null) {
                    app.changeTab(tab);
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  } else {
                    _openLayoutLink(context, url, app.isLoggedIn);
                  }
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    itemIcon(items[index], index == selectedIndex, index),
                    if (!(raised && index == raiseIndex)) ...[
                      const SizedBox(height: 4),
                      Text(
                        itemTitle(items[index]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: index == selectedIndex
                              ? activeColor
                              : inactiveColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class WebRouteEntryPage extends StatefulWidget {
  const WebRouteEntryPage({super.key, required this.sourceRoute});
  final String sourceRoute;

  @override
  State<WebRouteEntryPage> createState() => _WebRouteEntryPageState();
}

class _WebRouteEntryPageState extends State<WebRouteEntryPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final route = widget.sourceRoute;
      final key = _layoutRouteKey(route);
      if (key.isEmpty) return;
      if (key == 'orders') {
        Navigator.push(
          context,
          MaterialPageRoute(
            settings: RouteSettings(name: route),
            builder: (_) => const OrdersPage(),
          ),
        );
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final app = AppScope.of(context).app;
      final loggedIn =
          app.isLoggedIn || (prefs.getString('token')?.isNotEmpty ?? false);
      final requiresLogin = _loginRequiredSourceRoutes.contains(key);
      if (key.startsWith('root')) {
        _openLayoutLink(context, route, loggedIn);
        return;
      }
      if (!loggedIn && requiresLogin) {
        await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
        if (!mounted || !AppScope.of(context).app.isLoggedIn) return;
      }
      _openLayoutLink(context, route, true);
    });
  }

  @override
  Widget build(BuildContext context) => const RootPage();
}

class CustomerAppState extends ChangeNotifier {
  CustomerAppState(this.api);
  final ApiClient api;
  bool loading = false;
  bool homeSplashClosed = false;
  String? error;
  int tab = 0;
  int orderMode = 2;
  String storeId = '';
  bool isInStoreMode = false;
  String inStoreDiningType = '4';
  String inStoreTableId = '0';
  String cityId = '';
  String cityName = '';
  String diningType = '0';
  String pendingPartnerId = '';
  String pendingPartyAid = '';
  Map<String, dynamic> store = {};
  Map<String, dynamic> user = {};
  Map<String, dynamic> config = {};
  Map<String, dynamic> layout = {};
  Map<String, dynamic> userLayout = {};
  List<dynamic> categories = [];
  List<dynamic> cartGoods = [];
  List<dynamic> orders = [];
  Map<String, int> cart = {};
  String? categoryId;
  int cartCount = 0;
  double cartTotal = 0;
  List<dynamic> checkedOutItems = [];
  Map<String, dynamic> checkout = {};

  Future<void> load() async {
    pendingPartnerId = Uri.base.queryParameters['partnerId'] ?? '';
    pendingPartyAid = Uri.base.queryParameters['partyAid'] ?? '';
    final prefs = await SharedPreferences.getInstance();
    storeId = prefs.getString('shopId') ?? prefs.getString('storeId') ?? '';
    cityId = prefs.getString('customerCityId') ?? '';
    cityName = prefs.getString('customerCityName') ?? '';
    final userJson = prefs.getString('customerUser');
    if (userJson != null && userJson.isNotEmpty) {
      try {
        user = Map<String, dynamic>.from(jsonDecode(userJson) as Map);
      } catch (_) {}
    }
    await loadStorefront();
    if (isLoggedIn) {
      try {
        await refreshCustomerProfile();
      } catch (_) {}
    }
  }

  bool get isLoggedIn => user.isNotEmpty;

  Future<void> reconnectWithApiSettings({
    required String baseUrl,
    required String tenantId,
  }) async {
    api.baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('apiBaseUrl', baseUrl);
    await prefs.setString('uniacid', tenantId);
    error = null;
    await loadStorefront();
    if (isLoggedIn) {
      try {
        await refreshCustomerProfile();
      } catch (_) {}
    }
  }

  Future<void> sendLoginCode(String mobile) => api.sendLoginCode(mobile);

  Future<void> loginWithMobile(String mobile, String code) async {
    final result = await api.mobileLogin(
      mobile,
      code,
      partnerId: pendingPartnerId,
      partyAid: pendingPartyAid,
    );
    final info = result['userInfo'];
    final prefs = await SharedPreferences.getInstance();
    final token = result['token']?.toString() ?? '';
    if (token.isEmpty || info is! Map) {
      throw StateError('Invalid login response');
    }
    user = Map<String, dynamic>.from(info);
    await prefs.setString('token', token);
    await prefs.setString('userId', '${user['id'] ?? ''}');
    await prefs.setString('customerUser', jsonEncode(user));
    pendingPartnerId = '';
    pendingPartyAid = '';
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await api.post('logout');
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('userId');
    await prefs.remove('customerUser');
    user = {};
    notifyListeners();
  }

  Future<void> loadStorefront() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      if (storeId.isEmpty) {
        final res = await api.get('store/default');
        storeId = res['value']?.toString() ?? res['id']?.toString() ?? '';
      }
      if (storeId.isEmpty) throw Exception('storeId not available');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('shopId', storeId);
      try {
        await loadStore();
      } catch (_) {
        final res = await api.get('store/default');
        storeId = res['value']?.toString() ?? res['id']?.toString() ?? '';
        if (storeId.isEmpty) rethrow;
        await prefs.setString('shopId', storeId);
        await loadStore();
      }
      await Future.wait([loadCategories(), loadCart(), loadLayout()]);
      try {
        config = await api.post(
          'configFormMap',
          jsonBody: true,
          data: {
            'idents': [
              'storeBasicSetting',
              'inStoreOrderConfig',
              'orderSetting',
              'basicSetting',
              'storageVal',
              'integralSetting',
              'birthdayGift',
              'distributor',
              'singInSetting',
            ],
          },
        );
      } catch (_) {}
    } catch (e) {
      error = e.toString();
      store = {};
      layout = {};
      categories = [];
      categoryId = '';
      cart.clear();
      cartGoods.clear();
      cartCount = 0;
      cartTotal = 0;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> loadStore() async {
    final data = await api.get('store/$storeId');
    store = data;
  }

  Future<void> selectStore(Map<String, dynamic> selected) async {
    final selectedId = '${selected['id'] ?? ''}';
    if (selectedId.isEmpty || selectedId == storeId) return;
    loading = true;
    notifyListeners();
    try {
      storeId = selectedId;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('shopId', storeId);
      cart.clear();
      cartGoods.clear();
      cartCount = 0;
      cartTotal = 0;
      await Future.wait([
        loadStore(),
        loadCategories(),
        loadCart(),
        loadLayout(),
      ]);
      categoryId = categories.isEmpty ? null : '${categories.first['id']}';
      error = null;
    } catch (e) {
      error = e.toString();
      rethrow;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> loadLayout() async {
    try {
      final data = await api.get('drag', query: {'page': 'index', 'id': '1'});
      final value = data['value'] is Map ? data['value'] : data;
      final fullLayout = value is Map
          ? Map<String, dynamic>.from(value)
          : <String, dynamic>{};
      final rawIndex = fullLayout['index'];
      final index = rawIndex is String ? jsonDecode(rawIndex) : rawIndex;
      layout = {
        for (final entry in fullLayout.entries)
          if (entry.key != 'index' && entry.key != 'user')
            entry.key: entry.value,
        if (index is Map) ...Map<String, dynamic>.from(index),
      };
      final user = fullLayout['user'];
      final parsedUser = user is String ? jsonDecode(user) : user;
      userLayout = parsedUser is Map
          ? Map<String, dynamic>.from(parsedUser)
          : {};
      if (userLayout['list'] is String) {
        userLayout['list'] = jsonDecode(userLayout['list'] as String);
      }
    } catch (_) {}
    try {
      final ads = await api.get('ad', query: {'location': 1});
      layout['indexAd'] = ads['window'] is List ? ads['window'] : <dynamic>[];
    } catch (_) {
      layout['indexAd'] = <dynamic>[];
    }
    try {
      final ads = await api.get('ad', query: {'location': 3});
      userLayout['userAd'] = ads['window'] is List
          ? ads['window']
          : <dynamic>[];
    } catch (_) {
      userLayout['userAd'] = <dynamic>[];
    }
    // These are part of the original customer home page lifecycle.
    // Keep the server payloads intact so home overlays can render the same
    // campaigns configured by the restaurant manager.
    final homeData = await Future.wait<Map<String, dynamic>>([
      api.get('giftBig').catchError((_) => <String, dynamic>{}),
      api
          .get('windowCoupon', query: {'pos': 1})
          .catchError((_) => <String, dynamic>{}),
      api
          .get('inStore/order/startOrder')
          .catchError((_) => <String, dynamic>{}),
    ]);
    layout['homeGiftBig'] = homeData[0];
    layout['homeWindowCoupon'] = homeData[1];
    layout['startOrder'] = homeData[2];
  }

  Future<void> loadCategories() async {
    final data = await api.get(
      isInStoreMode ? 'inStore/goods' : 'goods',
      query: {
        'storeId': storeId,
        'diningType': isInStoreMode ? inStoreDiningType : diningType,
      },
    );
    categories = data['list'] is List
        ? data['list']
        : (data['value'] is List ? data['value'] : []);
    if (categories.isEmpty) {
      await loadCategoryList();
    }
    categoryId ??= categories.isEmpty
        ? null
        : categories.first['id']?.toString();
  }

  Future<void> loadCategoryList() async {
    final data = await api.get(
      isInStoreMode ? 'inStore/goods/category' : 'goods/category',
      query: {
        'storeId': storeId,
        'diningType': isInStoreMode ? inStoreDiningType : diningType,
      },
    );
    final raw = data['list'] is List ? data['list'] : data['value'];
    if (raw is! List) return;
    final loaded = [];
    for (final category in raw) {
      final id = category['id']?.toString() ?? '';
      final goods = await api.get(
        isInStoreMode ? 'inStore/goods' : 'goods',
        query: {
          'storeId': storeId,
          'diningType': isInStoreMode ? inStoreDiningType : diningType,
          'categoryId': id,
        },
      );
      loaded.add({
        ...Map<String, dynamic>.from(category),
        'goodsList': goods['list'] ?? goods['value'] ?? [],
      });
    }
    categories = loaded;
  }

  Future<void> loadCart() async {
    try {
      final data = await api.get(
        isInStoreMode ? 'inStore/cart' : 'cart',
        query: {
          'storeId': storeId,
          'diningType': isInStoreMode ? inStoreDiningType : diningType,
          if (isInStoreMode) 'tableId': inStoreTableId,
        },
      );
      final cartData = data['cart'] is Map
          ? Map<String, dynamic>.from(data['cart'])
          : data;
      cartGoods = List<dynamic>.from(cartData['goodsList'] ?? []);
      cartCount =
          int.tryParse('${data['count'] ?? cartData['goodsCount'] ?? 0}') ?? 0;
      cartTotal =
          double.tryParse(
            '${data['money'] ?? cartData['money'] ?? cartData['totalMoney'] ?? 0}',
          ) ??
          0;
      cart = {
        for (final item in cartGoods)
          '${item['spuId'] ?? item['goodsId'] ?? item['id']}':
              int.tryParse('${item['num'] ?? 0}') ?? 0,
      };
    } catch (_) {}
    notifyListeners();
  }

  Future<void> refreshCheckout(
    int diningMode, {
    String notes = '',
    String mobile = '',
    String addressId = '',
    String serverTime = '',
    String couponId = '',
  }) async {
    try {
      final data = await api.post(
        'cart/checkout',
        data: {
          'diningType': diningMode == 2
              ? 0
              : (int.tryParse(
                      '${store['storeSetting']?['defaultType'] ?? 1}',
                    ) ??
                    1),
          'storeId': storeId,
          'notes': notes,
          'serverTime': serverTime,
          'mobile': mobile,
          'addressId': addressId,
          'couponId': couponId,
          'tradeinGoodsId': '',
        },
      );
      checkout = data;
      checkedOutItems = List<dynamic>.from(data['goodsList'] ?? []);
      cartTotal = double.tryParse('${data['money'] ?? cartTotal}') ?? cartTotal;
    } catch (_) {
      checkedOutItems = cartGoods;
    }
    notifyListeners();
  }

  Future<void> enterInStoreMode({
    required String storeId,
    required String tableId,
    required String diningType,
  }) async {
    if (storeId.isEmpty) throw StateError('Missing store id');
    isInStoreMode = true;
    this.storeId = storeId;
    inStoreTableId = tableId.isEmpty ? '0' : tableId;
    inStoreDiningType = diningType.isEmpty ? '4' : diningType;
    loading = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('shopId', this.storeId);
      await loadStore();
      if (inStoreTableId != '0') {
        final table = await api.get('inStore/table/$inStoreTableId');
        final tableData = table['table'] is Map
            ? Map<String, dynamic>.from(table['table'])
            : table;
        if (tableData['storeId'] != null) {
          this.storeId = '${tableData['storeId']}';
          await prefs.setString('shopId', this.storeId);
          await loadStore();
        }
        if (tableData['diningType'] != null) {
          inStoreDiningType = '${tableData['diningType']}';
        }
      }
      categoryId = null;
      await Future.wait([loadCategories(), loadCart()]);
      error = null;
    } catch (e) {
      error = e.toString();
      rethrow;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> leaveInStoreMode() async {
    isInStoreMode = false;
    inStoreTableId = '0';
    final setting = store['storeSetting'];
    final steps = setting is Map ? setting['takeAppointTimeStep'] : null;
    diningType = orderMode == 2
        ? (steps is List && steps.length == 2 ? '1' : '2')
        : '0';
    categoryId = null;
    notifyListeners();
    try {
      await Future.wait([loadCategories(), loadCart()]);
    } catch (_) {}
  }

  Future<void> refreshInStoreCheckout({
    String notes = '',
    String mobile = '',
    String couponId = '',
  }) async {
    final data = await api.post(
      'inStore/cart/checkout',
      data: {
        'tableId': inStoreTableId,
        'diningType': inStoreDiningType,
        'storeId': storeId,
        'notes': notes,
        'mobile': mobile,
        'couponId': couponId,
        'tradeinGoodsId': '',
      },
    );
    checkout = data;
    checkedOutItems = List<dynamic>.from(data['goodsList'] ?? []);
    cartTotal = double.tryParse('${data['money'] ?? cartTotal}') ?? cartTotal;
    notifyListeners();
  }

  Future<Map<String, dynamic>> productDetail(String id) => api.get(
    isInStoreMode ? 'inStore/goods/$id' : 'goods/$id',
    query: {
      'storeId': storeId,
      'diningType': isInStoreMode ? inStoreDiningType : diningType,
    },
  );

  Future<List<dynamic>> deliveryAddresses() async {
    final data = await api.get(
      'cart/address',
      query: {'storeId': storeId, 'diningType': orderMode == 2 ? 30 : 10},
    );
    final value = data['list'] ?? data['value'] ?? data['addressList'];
    return value is List ? value : <dynamic>[];
  }

  Future<List<dynamic>> addressBook() async {
    final data = await api.get('address', query: {'page': 1, 'size': 100});
    final value = data['data'] ?? data['list'] ?? data['value'];
    if (value is List) return value;
    if (value is Map && value['data'] is List) return value['data'] as List;
    return <dynamic>[];
  }

  Future<void> saveAddress(Map<String, dynamic> values) async {
    final id = values['id']?.toString() ?? '';
    if (id.isEmpty) {
      await api.post('address', data: values);
    } else {
      await api.put('address/$id', data: values);
    }
  }

  Future<void> deleteAddress(String id) => api.delete('address/$id');

  Future<void> add(Map<String, dynamic> product, {int quantity = 1}) async {
    final id = product['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final setMealData = product['setMealData'] is Map
        ? Map<String, dynamic>.from(product['setMealData'])
        : <String, dynamic>{};
    final specEnabled =
        product['specSwitch'] == 1 || product['specSwitch'] == true;
    final attrEnabled =
        product['attrSwitch'] == 1 || product['attrSwitch'] == true;
    final materialEnabled =
        product['materialSwitch'] == 1 || product['materialSwitch'] == true;
    if (specEnabled && product['specInfo'] is! Map) {
      throw StateError('Choose product specifications first');
    }
    if (materialEnabled) {
      final groups = product['materialData'] is List
          ? product['materialData'] as List
          : <dynamic>[];
      final chosen = product['material'] is List
          ? product['material'] as List
          : <dynamic>[];
      for (final group in groups) {
        if ((group['required'] == 1 || group['required'] == true) &&
            !chosen.any(
              (item) => '${item['category']?['id']}' == '${group['id']}',
            )) {
          throw StateError('${group['name']} is required');
        }
      }
    }
    cart[id] = (cart[id] ?? 0) + quantity;
    try {
      await api.post(
        isInStoreMode ? 'inStore/cart' : 'cart',
        jsonBody: true,
        data: {
          'storeId': storeId,
          'diningType': isInStoreMode ? inStoreDiningType : diningType,
          if (isInStoreMode) 'tableId': inStoreTableId,
          'spuId': id,
          'specMd5': specEnabled
              ? (product['specInfo']?['specMd5'] ?? '')
              : (product['specMd5'] ?? product['singleSpec']?['specMd5'] ?? ''),
          'attrData': specEnabled || attrEnabled || materialEnabled
              ? {
                  'spec': product['ggdata'] ?? '',
                  'attr': product['attribute'] ?? '',
                  'matal': product['jldata'] ?? '',
                  'material': product['material'] ?? <dynamic>[],
                }
              : <String, dynamic>{},
          if (setMealData.isNotEmpty) 'setMealData': setMealData,
          'num': quantity,
        },
      );
      await loadCart();
    } catch (error) {
      cartCount += quantity;
      cartTotal +=
          (double.tryParse('${product['price'] ?? product['mixPrice'] ?? 0}') ??
              0) *
          quantity;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> changeTab(int index) async {
    tab = index;
    notifyListeners();
    if (index == 2 && isLoggedIn) await loadOrders();
  }

  Future<void> setOrderMode(int value) async {
    isInStoreMode = false;
    orderMode = value;
    final setting = store['storeSetting'];
    final steps = setting is Map ? setting['takeAppointTimeStep'] : null;
    diningType = value == 2
        ? (steps is List && steps.length == 2 ? '1' : '2')
        : '0';
    categoryId = null;
    await Future.wait([loadCategories(), loadCart()]);
  }

  Future<void> updateCartItem(Map<String, dynamic> item, int delta) async {
    final product = item['goods'] is Map
        ? Map<String, dynamic>.from(item['goods'])
        : item;
    final spuId = item['spuId'] ?? product['id'] ?? item['id'];
    final rawAttr = item['attrData'];
    await api.post(
      isInStoreMode ? 'inStore/cart' : 'cart',
      jsonBody: true,
      data: {
        'storeId': storeId,
        'diningType': isInStoreMode ? inStoreDiningType : diningType,
        if (isInStoreMode) 'tableId': inStoreTableId,
        'spuId': spuId,
        'specMd5': item['specMd5'] ?? '',
        'attrData': rawAttr is Map ? rawAttr : <String, dynamic>{},
        'num': delta,
      },
    );
    await loadCart();
  }

  Future<void> clearCart() async {
    await api.delete(
      isInStoreMode ? 'inStore/cart/clear' : 'cart/clear',
      data: {
        'storeId': storeId,
        if (isInStoreMode) ...{
          'tableId': inStoreTableId,
          'diningType': inStoreDiningType,
        },
      },
    );
    await loadCart();
  }

  void selectCategory(String id) {
    categoryId = id;
    notifyListeners();
  }

  Future<void> loadOrders([String state = 'inStore']) async {
    try {
      final d = await api.get(
        'order',
        query: {'page': 1, 'size': 10, 'state': state},
      );
      orders = List<dynamic>.from(d['list'] ?? d['value'] ?? []);
    } catch (_) {
      orders = [];
    }
    notifyListeners();
  }

  Future<Map<String, dynamic>> orderDetail(String id) async {
    final data = await api.get('order/$id', query: {'orderId': id});
    return data['subOrder'] is Map
        ? Map<String, dynamic>.from(data['subOrder'])
        : data;
  }

  Future<void> cancelOrder(String id) async {
    await api.post('order/close/$id');
    await loadOrders();
  }

  Future<void> requestOrderRefund(
    String id,
    String storeId,
    String reason,
  ) async {
    await api.post(
      'order/refundApply/$id',
      data: {'refundCause': reason, 'storeId': storeId},
    );
    await loadOrders();
  }

  Future<void> confirmOrderReceipt(String id) async {
    await api.post('order/complete/$id');
    await loadOrders();
  }

  Future<void> cancelInStoreOrder(String id) async {
    await api.post('inStore/order/close/$id');
  }

  Future<void> completeInStoreOrder(String orderSn) async {
    await api.post('inStore/order/complete/$orderSn');
  }

  Future<String> callInStoreWaiter(String tableId) async {
    final result = await api.get('inStore/table/callWaiter/$tableId');
    return '${result['msg'] ?? result['value'] ?? ''}';
  }

  Future<Map<String, dynamic>> customerProfile() => api.get('profix');

  Future<Map<String, dynamic>> refreshCustomerProfile() async {
    final fresh = await customerProfile();
    user = {...user, ...fresh};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('customerUser', jsonEncode(user));
    notifyListeners();
    return fresh;
  }

  Future<Map<String, dynamic>> currentCollectActivity() async {
    final response = await api.get('drag', query: {'page': 'index', 'id': '1'});
    final payload = response['value'] is Map
        ? Map<String, dynamic>.from(response['value'])
        : response;
    final raw = payload['orderCollect'];
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  Future<String> uploadCustomerAvatar(String encoded) async {
    final result = await api.post(
      'file/uploadBase64',
      data: {'ext': 'jpeg', 'file': encoded},
    );
    return result['value']?.toString() ?? '';
  }

  Future<void> updateCustomerProfile(Map<String, Object?> data) async {
    await api.post('profix/edit', data: data);
    final fresh = await customerProfile();
    user = {...user, ...fresh};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('customerUser', jsonEncode(user));
    notifyListeners();
  }

  Future<Map<String, dynamic>> pagedData(
    String path, {
    Map<String, Object?> query = const {},
    Map<String, String> headers = const {},
  }) =>
      api.get(path, query: {'page': 1, 'size': 30, ...query}, headers: headers);

  Future<Map<String, dynamic>> claimCoupon(String couponId) =>
      api.post('coupon', data: {'couponId': couponId});

  Future<String> couponQrCode(String couponId) async {
    final result = await api.get('coupon/qrcode/$couponId');
    final value = result['value'] ?? result['url'] ?? result['code'] ?? '';
    if (value is Map) {
      return '${value['url'] ?? value['src'] ?? value['code'] ?? ''}';
    }
    return '$value';
  }

  Future<Map<String, dynamic>> wordCouponInfo() => api.get('wordCoupon');

  Future<Map<String, dynamic>> redeemWordCoupon(String id, String word) =>
      api.post('wordCoupon', data: {'id': id, 'word': word});

  Future<Map<String, dynamic>> couponActivityDetail(String id) =>
      api.get('couponActivity/$id');

  Future<Map<String, dynamic>> couponPackDetail(String id) =>
      api.get('couponPack/$id', query: {'storeId': storeId});

  Future<String> claimCouponActivity(String id) async {
    final response = await api.post('couponActivity', data: {'couponId': id});
    return response['value']?.toString() ?? '';
  }

  Future<Map<String, dynamic>> fetchPartnerAccount() => api.get('partner');

  Future<Map<String, dynamic>> redeemCouponCode(String code) =>
      api.post('exchangeCode/coupon', data: {'sn': code});

  Future<Map<String, dynamic>> couponGiftRecords(String state) =>
      api.get('couponRegift', query: {'page': 1, 'size': 30, 'state': state});

  Future<void> cancelCouponGift(String id) async {
    await api.delete('couponRegift/$id');
  }

  Future<String> createCouponGift(String couponId) async {
    final result = await api.post('couponRegift', data: {'id': couponId});
    return result['value']?.toString() ?? '';
  }

  Future<Map<String, dynamic>> couponGiftDetail(String id) =>
      api.get('couponRegift/$id');

  Future<Map<String, dynamic>> reservationDetail(String orderSn) =>
      api.get('tableReserveOrder/$orderSn');

  Future<Map<String, dynamic>> invitationActivity() =>
      api.get('oldWithNew/partyA');

  Future<Map<String, dynamic>> invitedMember(String partyAid) =>
      api.get('oldWithNew/partyB', query: {'partyAid': partyAid});

  Future<Map<String, dynamic>> joinInvitation(String partyAid) =>
      api.post('oldWithNew/partyB', data: {'partyAid': partyAid});

  Future<Map<String, dynamic>> invitationRecords(
    String id, {
    required bool owner,
  }) => api.get('oldWithNew/${owner ? 'recordA' : 'recordB'}/$id');

  Future<Map<String, dynamic>> partnerAccount() => api.get('partner');

  Future<Map<String, dynamic>> applyForPartner(Map<String, Object?> profile) =>
      api.post('partner', data: {'profix': profile}, jsonBody: true);

  Future<Map<String, dynamic>> partnerOrders({String state = ''}) =>
      api.get('partner/order', query: {'page': 1, 'size': 30, 'state': state});

  Future<Map<String, dynamic>> partnerDownline({int level = 1}) => api.get(
    'partner/downline',
    query: {'page': 1, 'size': 30, 'level': level},
  );

  Future<Map<String, dynamic>> withdrawalRecords({String state = ''}) =>
      api.get('withdrawal', query: {'page': 1, 'size': 30, 'state': state});

  Future<Map<String, dynamic>> drinkOrder(String id) =>
      api.get('drinks/order/$id');

  Future<Map<String, dynamic>> drinkLogs(String orderId) => api.get(
    'drinks/log',
    query: {'page': 1, 'size': 30, 'drinksOrderId': orderId},
  );

  Future<Map<String, dynamic>> submitWithdrawal({
    required double amount,
    required Map<String, Object?> withdrawalConfig,
  }) => api.post(
    'withdrawal',
    data: {'withdrawalMoney': amount, 'withdrawalConfig': withdrawalConfig},
    jsonBody: true,
  );

  Future<void> receiveCouponGift(String id) async {
    await api.post('couponRegift/receive/$id');
  }

  Future<Map<String, dynamic>> signInInfo(int year, int month) =>
      api.get('signIn', query: {'year': year, 'month': month});

  Future<Map<String, dynamic>> signIn() => api.post('signIn');

  Future<Map<String, dynamic>> equityCards() => api.get('equityCard');

  Future<Map<String, dynamic>> myEquityCards({String state = ''}) => api.get(
    'equityCardOrder/myCard',
    query: {'page': 1, 'size': 30, 'state': state},
  );

  Future<Map<String, dynamic>> equityCardHistory() =>
      api.get('equityCardOrder', query: {'page': 1, 'size': 30});

  Future<Map<String, dynamic>> equityCardOrder(String id) =>
      api.get('equityCardOrder/$id');

  Future<Map<String, dynamic>> equityCard(String id) =>
      api.get('equityCard/$id');

  Future<Map<String, dynamic>> queueTables({String? storeId}) => api.get(
    'queuingUp/table',
    query: storeId == null ? const {} : {'storeId': storeId},
    headers: storeId == null ? const {} : {'storeId': storeId},
  );

  Future<Map<String, dynamic>> createQueue(
    Map<String, Object?> data, {
    String? storeId,
  }) => api.post(
    'queuingUp',
    data: data,
    headers: storeId == null ? const {} : {'storeId': storeId},
  );

  Future<void> cancelQueue(String id) async {
    await api.delete('queuingUp/$id');
  }

  Future<Map<String, dynamic>> queueDetail(String id) =>
      api.get('queuingUp/$id');
}

class RootPage extends StatelessWidget {
  const RootPage({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context).app;
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) => Scaffold(
        body: SafeArea(
          child: IndexedStack(
            index: app.tab,
            children: const [HomePage(), MenuPage(), OrdersPage(), MinePage()],
          ),
        ),
        bottomNavigationBar: _sourceTabBar(context, rootTab: app.tab),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context).app, l = AppScope.of(context).language;
    final pageSetting = app.layout['pageSetting'] is Map
        ? Map<String, dynamic>.from(app.layout['pageSetting'])
        : <String, dynamic>{};
    final rawPageStyles = pageSetting['styles'];
    final pageStyles = rawPageStyles is String
        ? (jsonDecode(rawPageStyles) as Map).cast<String, dynamic>()
        : rawPageStyles is Map
        ? Map<String, dynamic>.from(rawPageStyles)
        : <String, dynamic>{};
    final showNav = '${pageStyles['navOpen'] ?? ''}' == '1';
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) => Scaffold(
        backgroundColor:
            _parseColor(pageStyles['colorIcon']?.toString()) ??
            Theme.of(context).scaffoldBackgroundColor,
        body: Stack(
          children: [
            CustomScrollView(
              slivers: [
                if (showNav)
                  SliverAppBar(
                    pinned: true,
                    backgroundColor: _parseColor(
                      pageStyles['navColorBg']?.toString(),
                    ),
                    foregroundColor: _parseColor(
                      pageStyles['colorWord']?.toString(),
                    ),
                    title: Text(pageStyles['navTitle']?.toString() ?? ''),
                  ),
                if (app.layout['list'] is List)
                  ..._layoutBlocks(context, app.layout['list'] as List),
                if (app.layout['list'] is! List ||
                    (app.layout['list'] as List).isEmpty)
                  SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            app.error == null
                                ? l.text('noMore')
                                : l.text('serviceUnavailable'),
                            textAlign: TextAlign.center,
                          ),
                          if (app.error != null) ...[
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ApiSettingsPage(),
                                ),
                              ),
                              icon: const Icon(Icons.settings_ethernet),
                              label: Text(l.text('apiSettings')),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            _HomeAdOverlay(
              ads: app.layout['indexAd'] is List
                  ? app.layout['indexAd'] as List
                  : const [],
              gift: app.layout['homeGiftBig'],
              windowCoupon: app.layout['homeWindowCoupon'],
              birthday: app.user['birthdayPack'],
            ),
            _ResumeTableOrder(app: app),
            _HomeSplashOverlay(splash: app.layout['firing'], app: app),
          ],
        ),
      ),
    );
  }

  List<Widget> _layoutBlocks(BuildContext context, List blocks) {
    final app = AppScope.of(context).app;
    final result = <Widget>[];
    for (final rawBlock in blocks) {
      if (rawBlock is! Map ||
          !('${rawBlock['hide']}' == '1' || rawBlock['hide'] == true)) {
        continue;
      }
      final block = Map<String, dynamic>.from(rawBlock);
      final name = '${block['name'] ?? ''}';
      final rawStyles = block['styles'];
      final decoded = rawStyles is String ? jsonDecode(rawStyles) : rawStyles;
      final styles = decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : <String, dynamic>{};

      if (name == 'product') {
        final all = app.categories.expand((category) {
          final goods = category is Map && category['goodsList'] is List
              ? category['goodsList'] as List
              : <dynamic>[];
          return goods.whereType<Map>().map(Map<String, dynamic>.from);
        }).toList();
        final selected = styles['productName'] is List
            ? (styles['productName'] as List)
                  .map(
                    (item) => item is Map && item['name'] is Map
                        ? '${item['name']['id'] ?? ''}'
                        : item is Map
                        ? '${item['id'] ?? ''}'
                        : '',
                  )
                  .where((id) => id.isNotEmpty)
                  .toSet()
            : <String>{};
        final products =
            (selected.isEmpty
                    ? all
                    : all
                          .where((item) => selected.contains('${item['id']}'))
                          .toList())
                .take(int.tryParse('${styles['productNum'] ?? 8}') ?? 8)
                .toList();
        final title = '${styles['titWord'] ?? styles['title'] ?? ''}';
        if (title.isNotEmpty) {
          result.add(
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }
        result.add(
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final product = products[index];
              return _ProductCard(
                product: product,
                count: app.cart['${product['id']}'] ?? 0,
                onAdd: () => _openProductOptions(context, product),
                onOpen: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProductDetailPage(product: product),
                  ),
                ),
              );
            }, childCount: products.length),
          ),
        );
        continue;
      }
      if (name == 'storeInfo') {
        final store = app.store;
        result.add(
          SliverToBoxAdapter(
            child: Card(
              margin: EdgeInsets.fromLTRB(
                double.tryParse('${styles['marginLR'] ?? 12}') ?? 12,
                double.tryParse('${styles['marginTop'] ?? 8}') ?? 8,
                double.tryParse('${styles['marginLR'] ?? 12}') ?? 12,
                double.tryParse('${styles['marginBottom'] ?? 8}') ?? 8,
              ),
              child: ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: Text('${store['name'] ?? ''}'),
                subtitle: Text('${store['address'] ?? ''}'),
                trailing: store['storeMobile']?.toString().isNotEmpty == true
                    ? IconButton(
                        onPressed: () =>
                            openExternalUrl('tel:${store['storeMobile']}'),
                        icon: const Icon(Icons.call_outlined),
                      )
                    : null,
              ),
            ),
          ),
        );
        continue;
      }
      if (name == 'shop') {
        final title =
            '${styles['titWord'] ?? styles['title'] ?? app.store['name'] ?? ''}';
        result.add(
          SliverToBoxAdapter(
            child: ListTile(
              leading: const Icon(Icons.storefront_outlined),
              title: Text(title),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => app.changeTab(1),
            ),
          ),
        );
        continue;
      }
      if (name == 'onOrder') {
        final buttons = styles['btnList'] is List
            ? styles['btnList'] as List
            : <dynamic>[];
        result.add(
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                double.tryParse('${styles['marginLR'] ?? 12}') ?? 12,
                double.tryParse('${styles['marginTop'] ?? 8}') ?? 8,
                double.tryParse('${styles['marginLR'] ?? 12}') ?? 12,
                double.tryParse('${styles['marginBottom'] ?? 8}') ?? 8,
              ),
              child: Card(
                child: Row(
                  children: [
                    for (final item in buttons.whereType<Map>())
                      Expanded(
                        child: InkWell(
                          onTap: () => _openLayoutLink(
                            context,
                            _configuredLayoutUrl(item['url']),
                            app.isLoggedIn,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                if ('${item['img'] ?? ''}'.isNotEmpty)
                                  _networkImage(
                                    '${item['img']}',
                                    width: 44,
                                    height: 44,
                                  ),
                                Text('${item['text'] ?? ''}'),
                                if ('${item['desc'] ?? ''}'.isNotEmpty)
                                  Text(
                                    '${item['desc']}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.black54,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        continue;
      }
      if (name == 'orderState') {
        result.add(
          SliverToBoxAdapter(child: _homeOrderStatus(context, styles)),
        );
        continue;
      }
      result.add(SliverToBoxAdapter(child: _userLayoutModule(context, block)));
    }
    return result;
  }

  Widget _homeOrderStatus(BuildContext context, Map<String, dynamic> styles) {
    final app = AppScope.of(context).app;
    final l = AppScope.of(context).language;
    if (!app.isLoggedIn) return const SizedBox.shrink();
    return FutureBuilder<Map<String, dynamic>>(
      future: app.api.get(
        'order',
        query: {'page': 1, 'size': 10, 'state': 'inStore'},
      ),
      builder: (context, snapshot) {
        final rows = snapshot.data == null
            ? <dynamic>[]
            : _pageList(snapshot.data!);
        return Card(
          margin: EdgeInsets.fromLTRB(
            double.tryParse('${styles['marginLR'] ?? 12}') ?? 12,
            double.tryParse('${styles['marginTop'] ?? 8}') ?? 8,
            double.tryParse('${styles['marginLR'] ?? 12}') ?? 12,
            double.tryParse('${styles['marginBottom'] ?? 8}') ?? 8,
          ),
          child: Column(
            children: [
              ListTile(
                title: Text(styles['word']?.toString() ?? l.text('orders')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => app.changeTab(2),
              ),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(l.text('noMore')),
                )
              else
                for (final raw in rows.take(3))
                  if (raw is Map)
                    ListTile(
                      title: Text('${raw['pickNo'] ?? raw['orderSn'] ?? ''}'),
                      subtitle: Text('${raw['stateFormat'] ?? ''}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => app.changeTab(2),
                    ),
            ],
          ),
        );
      },
    );
  }
}

class _HomeAdOverlay extends StatefulWidget {
  const _HomeAdOverlay({
    required this.ads,
    required this.gift,
    required this.windowCoupon,
    required this.birthday,
  });
  final List ads;
  final dynamic gift;
  final dynamic windowCoupon;
  final dynamic birthday;

  @override
  State<_HomeAdOverlay> createState() => _HomeAdOverlayState();
}

class _HomeAdOverlayState extends State<_HomeAdOverlay> {
  bool opened = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showIfAvailable());
  }

  @override
  void didUpdateWidget(covariant _HomeAdOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_hasHomeContent(oldWidget) && _hasHomeContent(widget)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showIfAvailable());
    }
  }

  bool _hasHomeContent(_HomeAdOverlay widget) =>
      widget.ads.isNotEmpty ||
      _homeCampaign(widget.gift) != null ||
      _homeCampaign(widget.windowCoupon) != null ||
      _homeBirthday(widget.birthday) != null;

  Future<void> _showIfAvailable() async {
    if (!mounted || opened || !_hasHomeContent(widget)) return;
    opened = true;
    if (widget.ads.isNotEmpty) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => _HomeAdDialog(ads: widget.ads),
      );
    }
    if (!mounted) return;
    final campaigns = [
      (data: _homeCampaign(widget.gift), isGift: true, isBirthday: false),
      (
        data: _homeCampaign(widget.windowCoupon),
        isGift: false,
        isBirthday: false,
      ),
      (data: _homeBirthday(widget.birthday), isGift: false, isBirthday: true),
    ];
    for (final campaign in campaigns) {
      final data = campaign.data;
      if (data == null || !mounted) continue;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _HomeCampaignDialog(
          campaign: data,
          isGift: campaign.isGift,
          isBirthday: campaign.isBirthday,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

Map<String, dynamic>? _homeCampaign(dynamic value) {
  if (value is! Map) return null;
  final raw = value['value'] is Map ? value['value'] : value;
  if (raw is! Map || raw.isEmpty || raw['id'] == null) return null;
  return Map<String, dynamic>.from(raw);
}

Map<String, dynamic>? _homeBirthday(dynamic value) {
  final raw = value is String ? _decodeJsonOrValue(value) : value;
  if (raw is! Map || raw.isEmpty) return null;
  return Map<String, dynamic>.from(raw);
}

class _HomeCampaignDialog extends StatefulWidget {
  const _HomeCampaignDialog({
    required this.campaign,
    required this.isGift,
    this.isBirthday = false,
  });
  final Map<String, dynamic> campaign;
  final bool isGift;
  final bool isBirthday;

  @override
  State<_HomeCampaignDialog> createState() => _HomeCampaignDialogState();
}

class _HomeCampaignDialogState extends State<_HomeCampaignDialog> {
  bool claiming = false;

  Future<void> _claim(CustomerAppState app, LanguageController l) async {
    if (widget.isBirthday) {
      Navigator.pop(context);
      return;
    }
    if (widget.isGift) {
      Navigator.pop(context);
      if (!app.isLoggedIn && context.mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
      }
      return;
    }
    if ('${widget.campaign['receiveType'] ?? 1}' != '2') {
      Navigator.pop(context);
      return;
    }
    setState(() => claiming = true);
    try {
      await app.api.post('windowCoupon', data: {'id': widget.campaign['id']});
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('campaignClaimed'))));
    } catch (error) {
      if (!mounted) return;
      setState(() => claiming = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final screen = MediaQuery.sizeOf(context);
    final rawCoupons = widget.isBirthday
        ? widget.campaign['couponGive']
        : widget.campaign['couponList'];
    final couponList = rawCoupons is List ? rawCoupons : const <dynamic>[];
    final image =
        '${widget.campaign['image'] ?? widget.campaign['images'] ?? widget.campaign['bgImg'] ?? ''}';
    final title = widget.isBirthday
        ? '${widget.campaign['title'] ?? l.text('birthday')}'
        : widget.isGift
        ? l.text('newCustomerGift')
        : '${widget.campaign['name'] ?? l.text('campaignCoupon')}';
    final button = widget.isGift
        ? l.text('loginAndClaim')
        : widget.isBirthday
        ? l.text('receivedSuccessfully')
        : '${widget.campaign['receiveType'] ?? 1}' == '2'
        ? l.text('claimNow')
        : l.text('receivedSuccessfully');
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 380,
          maxHeight: screen.height * .82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (image.isNotEmpty)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4),
                ),
                child: _networkImage(
                  image,
                  width: double.infinity,
                  height: 155,
                  fit: BoxFit.cover,
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (widget.campaign['desc']?.toString().isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  '${widget.campaign['desc']}',
                  textAlign: TextAlign.center,
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(16),
                children: [
                  if (!widget.isBirthday ||
                      '${widget.campaign['couponSwitch']}' == '1')
                    for (final raw in couponList.whereType<Map>())
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.local_offer_outlined),
                          title: Text(
                            '${raw['name'] ?? l.text('campaignCoupon')}',
                          ),
                          subtitle: Text(_homeCouponDescription(raw, l)),
                          trailing: raw['num'] == null
                              ? null
                              : Text('×${raw['num']}'),
                        ),
                      ),
                  if ((!widget.isBirthday ||
                          '${widget.campaign['balanceSwitch']}' == '1') &&
                      (double.tryParse('${widget.campaign['balance'] ?? 0}') ??
                              0) >
                          0)
                    ListTile(
                      leading: const Icon(
                        Icons.account_balance_wallet_outlined,
                      ),
                      title: Text(
                        '${widget.campaign['balance']} ${l.text('giftBalance')}',
                      ),
                    ),
                  if ((!widget.isBirthday ||
                          '${widget.campaign['integralSwitch']}' == '1') &&
                      (int.tryParse('${widget.campaign['integral'] ?? 0}') ??
                              0) >
                          0)
                    ListTile(
                      leading: const Icon(Icons.stars_outlined),
                      title: Text(
                        '${widget.campaign['integral']} ${l.text('points')}',
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: claiming ? null : () => _claim(app, l),
                  child: Text(claiming ? l.text('loading') : button),
                ),
              ),
            ),
            IconButton(
              tooltip: l.text('close'),
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.cancel_outlined),
            ),
          ],
        ),
      ),
    );
  }
}

String _homeCouponDescription(Map coupon, LanguageController l) {
  final rule = coupon['rule'] is Map ? coupon['rule'] as Map : const {};
  final type = '${coupon['type'] ?? ''}';
  if (type == '1') {
    return '${l.text('couponValue')} ¥${rule['money'] ?? 0}';
  }
  if (type == '2') {
    return '${rule['discount'] ?? ''}${l.text('discountUnit')}';
  }
  if (type == '4' && '${rule['disContent']}' == '1') {
    return l.text('freeDelivery');
  }
  if (rule['money'] != null) {
    return '${l.text('couponValue')} ¥${rule['money']}';
  }
  return l.text('campaignCoupon');
}

class _HomeSplashOverlay extends StatefulWidget {
  const _HomeSplashOverlay({required this.splash, required this.app});
  final dynamic splash;
  final CustomerAppState app;

  @override
  State<_HomeSplashOverlay> createState() => _HomeSplashOverlayState();
}

class _HomeSplashOverlayState extends State<_HomeSplashOverlay> {
  Timer? timer;
  int seconds = 0;
  bool visible = false;

  Map<String, dynamic> get data {
    final raw = widget.splash is String
        ? _decodeJsonOrValue(widget.splash as String)
        : widget.splash;
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void didUpdateWidget(covariant _HomeSplashOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.splash != widget.splash && !visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _start() async {
    if (!mounted || visible || widget.app.homeSplashClosed) return;
    final config = data;
    if ('${config['state'] ?? 0}' != '1') return;
    final numType = '${config['numType'] ?? 1}';
    if (numType != '1' && numType != '2') return;
    if (numType == '2') {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('isNumType') == true) return;
      await prefs.setBool('isNumType', true);
    }
    if (!mounted) return;
    setState(() {
      visible = true;
      seconds = int.tryParse('${config['autoCloseTime'] ?? 5}') ?? 5;
      if (seconds < 1) seconds = 5;
    });
    timer = Timer.periodic(const Duration(seconds: 1), (value) {
      if (!mounted) return value.cancel();
      if (seconds <= 1) {
        _close();
      } else {
        setState(() => seconds--);
      }
    });
  }

  void _close() {
    timer?.cancel();
    widget.app.homeSplashClosed = true;
    if (mounted) setState(() => visible = false);
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    final config = data;
    final video = '${config['openType'] ?? 1}' == '2';
    final l = AppScope.of(context).language;
    return Positioned.fill(
      child: Material(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (video)
              sourceVideo(
                url: '${config['videoUrl'] ?? ''}',
                poster: '${config['url'] ?? ''}',
                height: MediaQuery.sizeOf(context).height,
                autoplay: true,
                loop: false,
                controls: false,
              )
            else
              _networkImage(
                '${config['url'] ?? ''}',
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.cover,
              ),
            Positioned(
              right: 20,
              bottom: 40,
              child: TextButton(
                onPressed: _close,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.black38,
                  minimumSize: const Size(72, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text(l.text('skipSplash', args: {'seconds': seconds})),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

dynamic _decodeJsonOrValue(String source) {
  try {
    return jsonDecode(source);
  } catch (_) {
    return source;
  }
}

/// Matches the source app's floating "return to table" entry for an active
/// dine-in order. The entry only restores the table's ordering context; it
/// never starts checkout or payment.
class _ResumeTableOrder extends StatelessWidget {
  const _ResumeTableOrder({required this.app});
  final CustomerAppState app;

  @override
  Widget build(BuildContext context) {
    final raw = app.layout['startOrder'];
    final order = raw is Map && raw['value'] is Map
        ? Map<String, dynamic>.from(raw['value'] as Map)
        : raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final tableId = '${order['tableId'] ?? ''}';
    final storeId = '${order['storeId'] ?? ''}';
    if (tableId.isEmpty || storeId.isEmpty) return const SizedBox.shrink();
    final l = AppScope.of(context).language;
    return Positioned(
      right: 0,
      top: 190,
      child: Material(
        color: Colors.white,
        elevation: 3,
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(24)),
        child: InkWell(
          borderRadius: const BorderRadius.horizontal(
            left: Radius.circular(24),
          ),
          onTap: () async {
            try {
              await app.enterInStoreMode(
                storeId: storeId,
                tableId: tableId,
                diningType: '${order['diningType'] ?? '4'}',
              );
              await app.changeTab(1);
            } catch (error) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(error.toString())));
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Text(l.text('resumeTable')),
          ),
        ),
      ),
    );
  }
}

class _HomeAdDialog extends StatefulWidget {
  const _HomeAdDialog({required this.ads});
  final List ads;

  @override
  State<_HomeAdDialog> createState() => _HomeAdDialogState();
}

class _HomeAdDialogState extends State<_HomeAdDialog> {
  int page = 0;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context).app;
    final l = AppScope.of(context).language;
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(
              width: screen.width * .7,
              height: (screen.height * .44).clamp(220, 380),
              child: PageView.builder(
                itemCount: widget.ads.length,
                onPageChanged: (value) => setState(() => page = value),
                itemBuilder: (context, index) {
                  final raw = widget.ads[index];
                  final item = raw is Map
                      ? Map<String, dynamic>.from(raw)
                      : <String, dynamic>{};
                  final target = _configuredLayoutUrl(
                    item['url'] ?? item['link'],
                  );
                  return InkWell(
                    onTap: target.isEmpty
                        ? null
                        : () =>
                              _openLayoutLink(context, target, app.isLoggedIn),
                    child: _networkImage(
                      '${item['img'] ?? item['image'] ?? ''}',
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  );
                },
              ),
            ),
          ),
          if (widget.ads.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.ads.length; i++)
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i == page ? Colors.white : Colors.white54,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          IconButton(
            tooltip: l.text('close'),
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.cancel_outlined, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class MenuPage extends StatelessWidget {
  const MenuPage({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context).app;
    final l = AppScope.of(context).language;
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        final setting = app.store['storeSetting'] is Map
            ? Map<String, dynamic>.from(app.store['storeSetting'])
            : <String, dynamic>{};
        final pickup =
            setting['pickupSwitch'] == 1 || setting['pickupSwitch'] == true;
        final delivery =
            setting['takeoutSwitch'] == 1 || setting['takeoutSwitch'] == true;
        final rawGoodStyle = app.layout['goodStyle'];
        final goodStyle = rawGoodStyle is Map
            ? Map<String, dynamic>.from(rawGoodStyle)
            : rawGoodStyle is String && _decodeJsonOrValue(rawGoodStyle) is Map
            ? Map<String, dynamic>.from(_decodeJsonOrValue(rawGoodStyle) as Map)
            : <String, dynamic>{};
        final selfStyle = (int.tryParse('${goodStyle['selfStyle'] ?? 1}') ?? 1)
            .clamp(1, 4);
        final category = app.categories.isEmpty
            ? null
            : app.categories.cast<dynamic>().firstWhere(
                (c) => '${c['id']}' == app.categoryId,
                orElse: () => app.categories.first,
              );
        final products = category == null || category['goodsList'] is! List
            ? <dynamic>[]
            : category['goodsList'] as List;
        return Column(
          children: [
            _StoreHeader(
              store: app.store,
              onSelect: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StoreSelectPage()),
              ),
              onSearch: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductSearchPage(inStore: app.isInStoreMode),
                ),
              ),
            ),
            if (!app.isInStoreMode)
              Container(
                width: double.infinity,
                color: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Wrap(
                  spacing: 8,
                  children: [
                    if (pickup)
                      ChoiceChip(
                        label: Text(l.text('pickup')),
                        selected: app.orderMode == 2,
                        onSelected: (_) => app.setOrderMode(2),
                      ),
                    if (delivery)
                      ChoiceChip(
                        label: Text(l.text('delivery')),
                        selected: app.orderMode == 1,
                        onSelected: (_) => app.setOrderMode(1),
                      ),
                  ],
                ),
              ),
            if (app.store['notice'] != null &&
                '${app.store['notice']}'.isNotEmpty)
              ListTile(
                dense: true,
                leading: const Icon(Icons.campaign_outlined),
                title: Text(
                  '${app.store['notice']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                tileColor: Colors.white,
              ),
            if (app.store['fullSub'] is Map)
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.local_offer_outlined,
                  color: Color(0xffd88718),
                ),
                title: Text(
                  '${l.text('fullReduction')} · ${l.text('activityRules')}',
                ),
                trailing: const Icon(Icons.chevron_right),
                tileColor: Colors.white,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const StoreActivityPage(type: 1),
                  ),
                ),
              ),
            if (app.store['newSub'] is Map)
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.card_giftcard_outlined,
                  color: Color(0xffd88718),
                ),
                title: Text(
                  '${l.text('newCustomerReduction')} · ${l.text('activityRules')}',
                ),
                trailing: const Icon(Icons.chevron_right),
                tileColor: Colors.white,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const StoreActivityPage(type: 2),
                  ),
                ),
              ),
            Expanded(
              child: app.categories.isEmpty
                  ? Center(
                      child: Text(
                        app.error == null
                            ? l.text('noProducts')
                            : l.text('serviceUnavailable'),
                      ),
                    )
                  : selfStyle == 4
                  ? Column(
                      children: [
                        SizedBox(
                          height: 76,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            children: app.categories.map((raw) {
                              final c = Map<String, dynamic>.from(raw);
                              final id = '${c['id']}';
                              final selected = app.categoryId == id;
                              return InkWell(
                                onTap: () => app.selectCategory(id),
                                child: Container(
                                  width: 92,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    border: Border(
                                      bottom: BorderSide(
                                        color: selected
                                            ? Theme.of(
                                                context,
                                              ).colorScheme.primary
                                            : Colors.transparent,
                                        width: 3,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if ('${c['logo'] ?? ''}'.isNotEmpty)
                                        _networkImage(
                                          '${c['logo']}',
                                          width: 28,
                                          height: 28,
                                          fit: BoxFit.contain,
                                        ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${c['name'] ?? ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: selected
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        Expanded(
                          child: _MenuProductsList(
                            category: category,
                            products: products,
                            app: app,
                            style: selfStyle,
                            grid: true,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        SizedBox(
                          width: 100,
                          child: ListView(
                            children: app.categories.map((c) {
                              final id = '${c['id']}';
                              final selected = app.categoryId == id;
                              return InkWell(
                                onTap: () => app.selectCategory(id),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 18,
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? Colors.white
                                        : const Color(0xfff3f3f3),
                                    border: selected
                                        ? Border(
                                            left: BorderSide(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                              width: 3,
                                            ),
                                          )
                                        : null,
                                  ),
                                  child: Text(
                                    c['name']?.toString() ?? '',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        Expanded(
                          child: _MenuProductsList(
                            category: category,
                            products: products,
                            app: app,
                            style: selfStyle,
                          ),
                        ),
                      ],
                    ),
            ),
            _CartBar(count: app.cartCount, total: app.cartTotal),
          ],
        );
      },
    );
  }
}

class _MenuProductsList extends StatelessWidget {
  const _MenuProductsList({
    required this.category,
    required this.products,
    required this.app,
    required this.style,
    this.grid = false,
  });

  final dynamic category;
  final List<dynamic> products;
  final CustomerAppState app;
  final int style;
  final bool grid;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        if (category != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              category['name']?.toString() ?? '',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        if (grid)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: products.map((product) {
                final item = Map<String, dynamic>.from(product);
                return SizedBox(
                  width: (constraints.maxWidth - 24) / 2,
                  child: _buildProductCard(context, item),
                );
              }).toList(),
            ),
          )
        else
          ...products.map((product) {
            final item = Map<String, dynamic>.from(product);
            return _buildProductCard(context, item);
          }),
      ],
    ),
  );

  Widget _buildProductCard(BuildContext context, Map<String, dynamic> item) =>
      _ProductCard(
        product: item,
        count: app.cart['${item['id']}'] ?? 0,
        style: style,
        onAdd: () => _openProductOptions(context, item),
        onOpen: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProductDetailPage(product: item)),
        ),
      );
}

class ProductSearchPage extends StatefulWidget {
  const ProductSearchPage({super.key, this.inStore = false});
  final bool inStore;
  @override
  State<ProductSearchPage> createState() => _ProductSearchPageState();
}

class _ProductSearchPageState extends State<ProductSearchPage> {
  final input = TextEditingController();
  bool searched = false;
  bool loading = false;
  bool loadingMore = false;
  bool hasMore = false;
  int page = 1;
  List<String> history = [];
  List<dynamic> products = [];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted)
        setState(() => history = prefs.getStringList('searchHistory') ?? []);
    });
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _runSearch({bool more = false}) async {
    final keyword = input.text.trim();
    if (keyword.isEmpty) return;
    if (more) {
      if (loadingMore || !hasMore) return;
      setState(() => loadingMore = true);
    } else {
      setState(() {
        searched = true;
        loading = true;
        products = [];
        page = 1;
        hasMore = true;
      });
    }
    try {
      final app = AppScope.of(context).app;
      final path = widget.inStore
          ? 'inStore/goods/search/${app.storeId}'
          : 'goods/search/${app.storeId}';
      final response = await app.api.get(
        path,
        query: {
          'page': page,
          'size': 10,
          'keyword': keyword,
          if (!widget.inStore) 'diningType': app.diningType,
        },
      );
      final next = _pageList(response);
      products = [...products, ...next];
      hasMore = next.length >= 10;
      page++;
      final prefs = await SharedPreferences.getInstance();
      history = [
        keyword,
        ...history.where((entry) => entry != keyword),
      ].take(12).toList();
      await prefs.setStringList('searchHistory', history);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      if (!more) products = [];
    }
    if (mounted)
      setState(() {
        loading = false;
        loadingMore = false;
      });
  }

  Future<void> _clearHistory() async {
    final l = AppScope.of(context).language;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l.text('clearSearchHistory')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.text('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.text('confirm')),
          ),
        ],
      ),
    );
    if (yes == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('searchHistory');
      if (mounted) setState(() => history = []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('search'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: l.text('search'),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          input.clear();
                          setState(() {
                            searched = false;
                            products = [];
                          });
                        },
                      ),
                      filled: true,
                      fillColor: const Color(0xfff3f4f5),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onSubmitted: (_) => _runSearch(),
                  ),
                ),
                TextButton(
                  onPressed: _runSearch,
                  child: Text(l.text('confirm')),
                ),
              ],
            ),
          ),
          if (!searched) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l.text('searchHistory'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    onPressed: _clearHistory,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in history)
                      ActionChip(
                        label: Text(item),
                        onPressed: () {
                          input.text = item;
                          _runSearch();
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : !searched
                ? const SizedBox.shrink()
                : products.isEmpty
                ? Center(child: Text(l.text('noProducts')))
                : NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification.metrics.extentAfter < 240)
                        _runSearch(more: true);
                      return false;
                    },
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: products.length + (loadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= products.length)
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        final product = Map<String, dynamic>.from(
                          products[index],
                        );
                        return _ProductCard(
                          product: product,
                          count: app.cart['${product['id']}'] ?? 0,
                          onAdd: () => _openProductOptions(context, product),
                          onOpen: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ProductDetailPage(product: product),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class StoreActivityPage extends StatelessWidget {
  const StoreActivityPage({super.key, this.type = 1});
  final int type;
  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final store = AppScope.of(context).app.store;
    final activity = type == 1 ? store['fullSub'] : store['newSub'];
    if (activity is! Map) return const Scaffold(body: SizedBox.shrink());
    final data = Map<String, dynamic>.from(activity);
    final scenario = data['scenario'] is List
        ? data['scenario'] as List
        : <dynamic>[];
    final threshold = data['threshold'] is List
        ? data['threshold'] as List
        : <dynamic>[];
    final goodsType = '${data['goodsType'] ?? 1}';
    String applicable() => goodsType == '1'
        ? l.text('allProducts')
        : goodsType == '2'
        ? l.text('specifiedProducts')
        : l.text('excludedProducts');
    final rows = <(String, String)>[
      (
        l.text('activityType'),
        type == 2
            ? l.text('newCustomerReduction')
            : '${data['type']}' == '1'
            ? l.text('fullReduction')
            : l.text('fullDiscount'),
      ),
      (
        l.text('activityPeriod'),
        '${data['startTime'] ?? ''} ~ ${data['endTime'] ?? ''}',
      ),
      (
        l.text('usageScenario'),
        [
          if (scenario.any((v) => '$v' == '1')) l.text('takeaway'),
          if (scenario.any((v) => '$v' == '2')) l.text('pickup'),
        ].join('、'),
      ),
      if (type == 1)
        (
          l.text('activityThreshold'),
          [
            if (threshold.any((v) => '$v' == '1')) l.text('addonPriceIncluded'),
            if (threshold.any((v) => '$v' == '2'))
              l.text('packagingFeeIncluded'),
            if (threshold.any((v) => '$v' == '3'))
              l.text('deliveryFeeIncluded'),
          ].join('、'),
        ),
      (l.text('applicableProducts'), applicable()),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.text('activityRules'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l.text('activityRules'),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 116,
                    child: Text(
                      row.$1,
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ),
                  Expanded(child: Text(row.$2)),
                ],
              ),
            ),
          const SizedBox(height: 18),
          Text(
            l.text('applicableProducts'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(applicable(), style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }
}

class EligibleGoodsPage extends StatelessWidget {
  const EligibleGoodsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('viewDetails'))),
      body: Container(
        color: Colors.white,
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.text('applicableProducts'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Container(
              width: 140,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33222222),
                    blurRadius: 10,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 140,
                    height: 100,
                    decoration: const BoxDecoration(
                      color: Color(0xfff2f2f2),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      l.text('testPackage'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StoreSelectPage extends StatefulWidget {
  const StoreSelectPage({super.key});
  @override
  State<StoreSelectPage> createState() => _StoreSelectPageState();
}

class _StoreSelectPageState extends State<StoreSelectPage> {
  final search = TextEditingController();
  bool loading = true;
  bool loadingMore = false;
  int tab = 0;
  int page = 1;
  bool hasMore = true;
  List<dynamic> stores = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (loadingMore || !hasMore) return;
      setState(() => loadingMore = true);
    } else {
      setState(() {
        loading = true;
        page = 1;
        hasMore = true;
        stores = [];
      });
    }
    try {
      final app = AppScope.of(context).app;
      final data = await app.api.get(
        'store',
        query: {
          'page': page,
          'size': 10,
          if (tab == 1) 'collect': 1,
          if (tab == 0 && AppScope.of(context).app.cityId.isNotEmpty)
            'cityId': AppScope.of(context).app.cityId,
          if (search.text.trim().isNotEmpty) 'keyword': search.text.trim(),
        },
      );
      final next = _pageList(data);
      stores = [...stores, ...next];
      hasMore = next.length >= 10;
      page++;
    } catch (_) {
      if (!more) stores = [];
    }
    if (mounted)
      setState(() {
        loading = false;
        loadingMore = false;
      });
  }

  Future<void> _select(Map<String, dynamic> store) async {
    final l = AppScope.of(context).language;
    if ('${store['realtimeState'] ?? ''}' == '3') {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(
            '${store['name'] ?? ''} · ${l.text('storeStatusClosed')}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.text('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.text('confirm')),
            ),
          ],
        ),
      );
      if (accepted != true) return;
    }
    try {
      await AppScope.of(context).app.selectStore(store);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final currentId = AppScope.of(context).app.storeId;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('selectStore'))),
      body: Column(
        children: [
          if (tab == 0)
            ListTile(
              leading: const Icon(Icons.location_on_outlined),
              title: Text(
                AppScope.of(context).app.cityName.isEmpty
                    ? l.text('chooseCity')
                    : AppScope.of(context).app.cityName,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final changed = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const CitySelectPage()),
                );
                if (changed == true) _load();
              },
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: TextField(
              controller: search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l.text('storeSearchHint'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    search.clear();
                    _load();
                  },
                ),
                filled: true,
                fillColor: const Color(0xfff3f4f5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (_) => _load(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                for (var i = 0; i < 2; i++)
                  Expanded(
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Center(
                          child: Text(
                            l.text(i == 0 ? 'storeTabAll' : 'storeTabSaved'),
                          ),
                        ),
                      ),
                      selected: tab == i,
                      onSelected: (_) {
                        setState(() => tab = i);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : stores.isEmpty
                ? Center(child: Text(l.text('noMore')))
                : NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification.metrics.extentAfter < 240)
                        _load(more: true);
                      return false;
                    },
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: stores.length + (loadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= stores.length)
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        final store = Map<String, dynamic>.from(stores[index]);
                        final status = '${store['realtimeState'] ?? ''}';
                        final setting = store['storeSetting'] is Map
                            ? Map<String, dynamic>.from(store['storeSetting'])
                            : <String, dynamic>{};
                        final labels = store['label'] is List
                            ? store['label'] as List
                            : <dynamic>[];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          color: Colors.white,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _select(store),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${store['name'] ?? ''}',
                                                style: const TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            if ('${store['id']}' == currentId)
                                              const Icon(
                                                Icons.check_circle,
                                                color: Color(0xff16845b),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            if ('${setting['takeoutSwitch'] ?? 0}' ==
                                                '1')
                                              _storeTag(l.text('takeaway')),
                                            if ('${setting['pickupSwitch'] ?? 0}' ==
                                                '1')
                                              _storeTag(l.text('pickup')),
                                            for (final label in labels)
                                              if (label is Map &&
                                                  '${label['name'] ?? ''}'
                                                      .isNotEmpty)
                                                _storeTag('${label['name']}'),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          '${store['address'] ?? ''}',
                                          style: const TextStyle(
                                            color: Colors.black54,
                                          ),
                                        ),
                                        if ('${store['mobile'] ?? ''}'
                                            .isNotEmpty)
                                          Text(
                                            '${store['mobile']}',
                                            style: const TextStyle(
                                              color: Colors.black54,
                                            ),
                                          ),
                                        const SizedBox(height: 8),
                                        Text(
                                          status == '1'
                                              ? l.text('storeStatusOpen')
                                              : status == '2'
                                              ? l.text('storeStatusBusy')
                                              : l.text('storeStatusClosed'),
                                          style: TextStyle(
                                            color: status == '3'
                                                ? Colors.grey
                                                : const Color(0xff16845b),
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        l.text('viewMore'),
                                        style: const TextStyle(
                                          color: Color(0xff16845b),
                                        ),
                                      ),
                                      if ('${store['distance'] ?? ''}'
                                          .isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 8,
                                          ),
                                          child: Text(
                                            '${store['distance']}',
                                            style: const TextStyle(
                                              color: Colors.black45,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

Widget _storeTag(String label) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(
    color: const Color(0xffeaf3e8),
    borderRadius: BorderRadius.circular(5),
  ),
  child: Text(
    label,
    style: const TextStyle(color: Color(0xff5aa540), fontSize: 11),
  ),
);

class CitySelectPage extends StatefulWidget {
  const CitySelectPage({super.key});
  @override
  State<CitySelectPage> createState() => _CitySelectPageState();
}

class _CitySelectPageState extends State<CitySelectPage> {
  final search = TextEditingController();
  bool loading = true;
  Map<String, List<dynamic>> cities = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await AppScope.of(context).app.api.get('region');
      final raw = data['value'] ?? data['data'] ?? data['list'] ?? data;
      final grouped = <String, List<dynamic>>{};
      if (raw is Map) {
        for (final entry in raw.entries) {
          final values = entry.value is List
              ? entry.value as List
              : entry.value is Map && entry.value['list'] is List
              ? entry.value['list'] as List
              : <dynamic>[];
          if (values.isNotEmpty) grouped['${entry.key}'] = values;
        }
      } else if (raw is List) {
        for (final value in raw) {
          if (value is! Map) continue;
          final item = Map<String, dynamic>.from(value);
          final first =
              '${item['initial'] ?? item['letter'] ?? item['py'] ?? '#'}'
                  .toUpperCase();
          grouped
              .putIfAbsent(first.isEmpty ? '#' : first[0], () => [])
              .add(item);
        }
      }
      cities = grouped;
    } catch (_) {
      cities = {};
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _choose(Map<String, dynamic> city) async {
    final app = AppScope.of(context).app;
    final name = '${city['name'] ?? city['label'] ?? ''}';
    final id = '${city['value'] ?? city['code'] ?? city['id'] ?? ''}';
    if (name.isEmpty || id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    app.cityName = name;
    app.cityId = id;
    await prefs.setString('customerCityName', name);
    await prefs.setString('customerCityId', id);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final current = AppScope.of(context).app.cityName;
    final query = search.text.trim().toLowerCase();
    final entries = cities.entries
        .map(
          (entry) => MapEntry(
            entry.key,
            entry.value.where((value) {
              final city = value is Map
                  ? Map<String, dynamic>.from(value)
                  : <String, dynamic>{};
              return query.isEmpty ||
                  '${city['name'] ?? city['label'] ?? ''}'
                      .toLowerCase()
                      .contains(query);
            }).toList(),
          ),
        )
        .where((entry) => entry.value.isNotEmpty)
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(l.text('chooseCity'))),
      body: Column(
        children: [
          ListTile(
            title: Text(l.text('currentCity')),
            subtitle: Text(current.isEmpty ? l.text('chooseCity') : current),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: search,
              decoration: InputDecoration(
                hintText: l.text('storeSearchHint'),
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    children: [
                      for (final entry in entries) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                          child: Text(
                            entry.key,
                            style: const TextStyle(
                              color: Colors.black54,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        for (final value in entry.value)
                          if (value is Map)
                            ListTile(
                              title: Text(
                                '${value['name'] ?? value['label'] ?? ''}',
                              ),
                              onTap: () =>
                                  _choose(Map<String, dynamic>.from(value)),
                            ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _StoreHeader extends StatelessWidget {
  const _StoreHeader({
    required this.store,
    required this.onSelect,
    required this.onSearch,
  });
  final Map<String, dynamic> store;
  final VoidCallback onSelect;
  final VoidCallback onSearch;
  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const Icon(Icons.location_on_outlined, color: Color(0xff007a53)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  store['name']?.toString() ?? l.text('selectStore'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  store['address']?.toString() ??
                      store['addressDetail']?.toString() ??
                      '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onSelect, child: Text(l.text('change'))),
          IconButton(onPressed: onSearch, icon: const Icon(Icons.search)),
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.count,
    required this.onAdd,
    required this.onOpen,
    this.style = 1,
  });
  final Map<String, dynamic> product;
  final int count;
  final VoidCallback onAdd;
  final VoidCallback onOpen;
  final int style;

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final price = product['price'] ?? product['mixPrice'] ?? 0;
    final image = product['logo']?.toString() ?? '';
    final desc = product['desc']?.toString() ?? '';
    final inventory = int.tryParse('${product['goodsInventory'] ?? 0}') ?? 0;
    final labels = product['label'] is List
        ? product['label'] as List
        : <dynamic>[];
    final discounts = product['discounts'] is List
        ? product['discounts'] as List
        : <dynamic>[];
    final verticalPhoto = style == 2 || style == 4;
    final mark = product['mark'] is Map
        ? Map<String, dynamic>.from(product['mark'])
        : <String, dynamic>{};
    final photoHeight = style == 4 ? 130.0 : 150.0;
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(style == 1 ? 8 : 10),
      child: SizedBox(
        width: verticalPhoto ? double.infinity : (style == 3 ? 76 : 90),
        height: verticalPhoto ? photoHeight : (style == 3 ? 90 : 90),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _networkImage(
              image,
              width: double.infinity,
              height: double.infinity,
              fit: style == 3 ? BoxFit.contain : BoxFit.cover,
            ),
            if (mark['name'] != null && '${mark['name']}'.isNotEmpty)
              Align(
                alignment: Alignment.topCenter,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  color:
                      _parseColor(mark['bgColor']?.toString()) ??
                      const Color(0x99b0b0b0),
                  child: Text(
                    '${mark['name']}',
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
            if (inventory <= 0)
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: double.infinity,
                  color: Colors.black54,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    l.text('soldOut'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          product['name']?.toString() ?? '',
          maxLines: style == 1 ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        if (labels.isNotEmpty)
          Wrap(
            spacing: 5,
            runSpacing: 2,
            children: labels
                .map<Widget>(
                  (v) => Chip(
                    label: Text(v['name']?.toString() ?? ''),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                )
                .toList(),
          ),
        if ((int.tryParse('${product['min'] ?? 0}') ?? 0) > 1)
          _GoodTag(
            text: l.text('minPurchase', args: {'count': product['min'] ?? 0}),
          ),
        if (product['orderlimitSwitch'] == 1 && product['orderlimit'] != null)
          _GoodTag(
            text: l.text('orderLimit', args: {'count': product['orderlimit']}),
          ),
        if (product['userlimitSwitch'] == 1 && product['userlimit'] != null)
          _GoodTag(
            text: l.text('userLimit', args: {'count': product['userlimit']}),
          ),
        if (product['daylimitSwitch'] == 1 && product['daylimit'] != null)
          _GoodTag(
            text: l.text('dailyLimit', args: {'count': product['daylimit']}),
          ),
        if (product['discountMinPrice'] != null)
          Text(
            '${l.text('memberPrice')} ¥${product['discountMinPrice']}',
            style: const TextStyle(color: Color(0xffad7f28), fontSize: 12),
          ),
        if (discounts.isNotEmpty)
          Wrap(
            spacing: 4,
            children: discounts
                .map<Widget>(
                  (v) => _GoodTag(text: v['discountLabel']?.toString() ?? ''),
                )
                .toList(),
          ),
        if (desc.isNotEmpty)
          Text(
            desc,
            maxLines: style == 4 ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                '${inventory <= 0 ? l.text('soldOut') : '¥$price'}${product['isSpec'] == 1 ? ' ${l.text('specStart')}' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xffe54d42),
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (count > 0) Text('$count '),
            IconButton(
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
              onPressed: inventory <= 0 ? null : onAdd,
              icon: const Icon(Icons.add_circle, color: Color(0xff007a53)),
            ),
          ],
        ),
        if (product['sales'] != null || product['unit'] is Map)
          Text(
            [
              if (product['sales'] != null)
                '${l.text('salesPrefix')}:${product['sales']}',
              if (product['unit'] is Map)
                '${l.text('unitPrefix')}:${product['unit']['name']}',
            ].join('  '),
            style: const TextStyle(fontSize: 10, color: Colors.black45),
          ),
      ],
    );
    return InkWell(
      onTap: onOpen,
      child: Container(
        color: Colors.white,
        padding: EdgeInsets.all(verticalPhoto ? 8 : 12),
        margin: EdgeInsets.only(bottom: style == 4 ? 0 : 1),
        child: verticalPhoto
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [photo, const SizedBox(height: 8), details],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  photo,
                  const SizedBox(width: 12),
                  Expanded(child: details),
                ],
              ),
      ),
    );
  }
}

class _GoodTag extends StatelessWidget {
  const _GoodTag({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(right: 5, bottom: 3),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      border: Border.all(color: const Color(0xff007a53)),
      borderRadius: BorderRadius.circular(3),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 10, color: Color(0xff007a53)),
    ),
  );
}

Future<void> _showCart(BuildContext context) async {
  final app = AppScope.of(context).app;
  final language = AppScope.of(context).language;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => AnimatedBuilder(
      animation: app,
      builder: (context, _) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .65,
          child: Column(
            children: [
              ListTile(
                title: Text(language.text('cart')),
                trailing: TextButton.icon(
                  onPressed: app.cartGoods.isEmpty
                      ? null
                      : () async {
                          final clear = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              content: Text(language.text('clearCartConfirm')),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, false),
                                  child: Text(language.text('cancel')),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, true),
                                  child: Text(language.text('clear')),
                                ),
                              ],
                            ),
                          );
                          if (clear != true) return;
                          try {
                            await app.clearCart();
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(language.text('networkError')),
                                ),
                              );
                            }
                          }
                        },
                  icon: const Icon(Icons.delete_outline),
                  label: Text(language.text('clear')),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: app.cartGoods.isEmpty
                    ? Center(child: Text(language.text('emptyCart')))
                    : ListView.builder(
                        itemCount: app.cartGoods.length,
                        itemBuilder: (context, index) {
                          final item = Map<String, dynamic>.from(
                            app.cartGoods[index],
                          );
                          final good = item['goods'] is Map
                              ? Map<String, dynamic>.from(item['goods'])
                              : item;
                          final attrs = item['attrData'] is Map
                              ? Map<String, dynamic>.from(item['attrData'])
                              : <String, dynamic>{};
                          final tags =
                              [attrs['spec'], attrs['attr'], attrs['matal']]
                                  .where(
                                    (value) =>
                                        value != null && '$value'.isNotEmpty,
                                  )
                                  .map((value) => '[$value]')
                                  .join(' ');
                          return ListTile(
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: _networkImage(
                                good['logo']?.toString() ?? '',
                                width: 52,
                                height: 52,
                              ),
                            ),
                            title: Text(good['name']?.toString() ?? ''),
                            subtitle: Text(
                              '$tags\n¥${item['money'] ?? item['price'] ?? ''}',
                            ),
                            isThreeLine: tags.isNotEmpty,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: () async {
                                    try {
                                      await app.updateCartItem(item, -1);
                                    } catch (_) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              language.text('networkError'),
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                Text('${item['num'] ?? 0}'),
                                IconButton(
                                  onPressed: () async {
                                    try {
                                      await app.updateCartItem(item, 1);
                                    } catch (_) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              language.text('networkError'),
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '¥${app.cartTotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    FilledButton(
                      onPressed: app.cartCount == 0
                          ? null
                          : () {
                              Navigator.pop(sheetContext);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => app.isInStoreMode
                                      ? const InStoreCheckoutPage()
                                      : const CheckoutPage(),
                                ),
                              );
                            },
                      child: Text(language.text('checkout')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CartBar extends StatelessWidget {
  const _CartBar({required this.count, required this.total});
  final int count;
  final double total;
  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    return Material(
      elevation: 12,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Row(
          children: [
            GestureDetector(
              onTap: count == 0 ? null : () => _showCart(context),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(
                    Icons.shopping_cart,
                    size: 32,
                    color: Color(0xff007a53),
                  ),
                  if (count > 0)
                    Positioned(
                      right: -8,
                      top: -8,
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: Colors.red,
                        child: Text(
                          '$count',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                '¥${total.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            FilledButton(
              onPressed: count == 0
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => app.isLoggedIn
                            ? (app.isInStoreMode
                                  ? const InStoreCheckoutPage()
                                  : const CheckoutPage())
                            : const LoginPage(),
                      ),
                    ),
              child: Text(l.text('checkout')),
            ),
          ],
        ),
      ),
    );
  }
}

class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({super.key, required this.product});
  final Map<String, dynamic> product;

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  late Map<String, dynamic> product = Map<String, dynamic>.from(widget.product);
  int imageIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetail());
  }

  Future<void> _loadDetail() async {
    try {
      final detail = await AppScope.of(
        context,
      ).app.productDetail('${widget.product['id']}');
      if (!mounted || detail.isEmpty) return;
      setState(() => product = detail);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final price = product['mixPrice'] ?? product['price'] ?? 0;
    final images = product['images'] is List
        ? (product['images'] as List)
              .map((item) => item.toString())
              .where((item) => item.isNotEmpty)
              .toList()
        : <String>[];
    final gallery = images.isEmpty
        ? <String>['${product['logo'] ?? ''}']
        : images;
    final labels = product['label'] is List
        ? product['label'] as List
        : <dynamic>[];
    final discounts = product['discounts'] is List
        ? product['discounts'] as List
        : <dynamic>[];
    final orderSetting = app.config['orderSetting'] is Map
        ? Map<String, dynamic>.from(app.config['orderSetting'])
        : <String, dynamic>{};
    final inventory = '${product['specSwitch']}' == '1'
        ? (product['mixInventory'] ??
              product['singleSpec']?['surplusInventory'])
        : (product['singleSpec']?['surplusInventory'] ??
              product['goodsInventory']);
    return Scaffold(
      appBar: AppBar(title: Text(product['name']?.toString() ?? '')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                SizedBox(
                  height: 300,
                  child: Stack(
                    children: [
                      PageView.builder(
                        itemCount: gallery.length,
                        onPageChanged: (value) =>
                            setState(() => imageIndex = value),
                        itemBuilder: (_, index) => _networkImage(
                          gallery[index],
                          width: double.infinity,
                          height: 300,
                          fit: BoxFit.cover,
                        ),
                      ),
                      if (gallery.length > 1)
                        Positioned(
                          right: 14,
                          bottom: 12,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              child: Text(
                                '${imageIndex + 1}/${gallery.length}',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  width: double.infinity,
                  color: Colors.white,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product['name']?.toString() ?? '',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (orderSetting['inventoryShow'] == 1 ||
                          orderSetting['inventoryShow'] == true)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${l.text('inventory')}: ${inventory ?? '--'}',
                          ),
                        ),
                      if (labels.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: labels
                                .map<Widget>(
                                  (item) => Chip(
                                    label: Text('${item['name'] ?? ''}'),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      if (product['discountMinPrice'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${l.text('memberPrice')} ¥${product['discountMinPrice']}${product['specSwitch'] == 1 || product['attrSwitch'] == 1 || product['materialSwitch'] == 1 ? ' ${l.text('specStart')}' : ''}',
                            style: const TextStyle(color: Color(0xffad7f28)),
                          ),
                        ),
                      if (discounts.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Wrap(
                            spacing: 6,
                            children: discounts
                                .map<Widget>(
                                  (item) => _GoodTag(
                                    text: '${item['discountLabel'] ?? ''}',
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        '¥$price${product['specSwitch'] == 1 ? ' ${l.text('specStart')}' : ''}',
                        style: const TextStyle(
                          fontSize: 24,
                          color: Color(0xffd94841),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (product['desc']?.toString().isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(product['desc'].toString()),
                        ),
                    ],
                  ),
                ),
                if (product['content'] != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Container(
                      width: double.infinity,
                      color: Colors.white,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.text('productDescription'),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          _RichHtmlContent(content: product['content']),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => _openProductOptions(context, product),
                  child: Text(l.text('addToCart')),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class InStoreOrderPage extends StatefulWidget {
  const InStoreOrderPage({
    super.key,
    required this.storeId,
    required this.tableId,
    required this.diningType,
  });
  final String storeId;
  final String tableId;
  final String diningType;

  @override
  State<InStoreOrderPage> createState() => _InStoreOrderPageState();
}

class _InStoreOrderPageState extends State<InStoreOrderPage> {
  bool starting = true;
  String? error;
  CustomerAppState? _app;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _app = AppScope.of(context).app;
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await AppScope.of(context).app.enterInStoreMode(
        storeId: widget.storeId,
        tableId: widget.tableId,
        diningType: widget.diningType,
      );
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => starting = false);
  }

  @override
  void dispose() {
    if (_app?.isInStoreMode == true) {
      _app!.leaveInStoreMode();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppScope.of(context).app.store['name']?.toString() ?? l.text('order'),
        ),
      ),
      body: starting
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(error!, textAlign: TextAlign.center),
              ),
            )
          : const MenuPage(),
    );
  }
}

class ScanOrderPage extends StatefulWidget {
  const ScanOrderPage({super.key});

  @override
  State<ScanOrderPage> createState() => _ScanOrderPageState();
}

class _ScanOrderPageState extends State<ScanOrderPage> {
  final manualCode = TextEditingController();
  late final MobileScannerController scanner;
  bool handling = false;
  String? error;

  @override
  void dispose() {
    scanner.dispose();
    manualCode.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    scanner = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: const [BarcodeFormat.qrCode],
    );
  }

  Future<void> _handleCode(String raw) async {
    if (handling) return;
    setState(() {
      handling = true;
      error = null;
    });
    final input = raw.trim();
    String decoded;
    try {
      decoded = Uri.decodeComponent(input);
    } on FormatException {
      decoded = input;
    }
    final uri = Uri.tryParse(decoded);
    final segments = uri?.pathSegments ?? const <String>[];
    final sIndex = segments.indexOf('s');
    final mode = sIndex >= 0 && sIndex + 1 < segments.length
        ? segments[sIndex + 1]
        : '';
    final query = <String, String>{...?uri?.queryParameters};
    if (query.isEmpty && decoded.contains('?')) {
      try {
        query.addAll(
          Uri.splitQueryString(decoded.substring(decoded.indexOf('?') + 1)),
        );
      } catch (_) {}
    }
    final nestedRaw = query['q'];
    if (nestedRaw?.isNotEmpty == true) {
      String nested;
      try {
        nested = Uri.decodeComponent(nestedRaw!);
      } on FormatException {
        nested = nestedRaw!;
      }
      final nestedUri = Uri.tryParse(nested);
      final nestedParameters = <String, String>{...?nestedUri?.queryParameters};
      if (nestedParameters.isEmpty && nested.contains('=')) {
        final queryStart = nested.indexOf('?');
        final rawQuery = queryStart >= 0
            ? nested.substring(queryStart + 1)
            : nested;
        try {
          nestedParameters.addAll(Uri.splitQueryString(rawQuery));
        } catch (_) {}
      }
      for (final key in const [
        'storeId',
        'shopId',
        'tableId',
        'scene',
        'diningType',
      ]) {
        final value = nestedParameters[key];
        if (value?.isNotEmpty == true) query.putIfAbsent(key, () => value!);
      }
    }
    final storeId =
        query['storeId'] ??
        query['shopId'] ??
        (mode == 'personPay' && sIndex + 2 < segments.length
            ? segments[sIndex + 2]
            : '');
    final tableId =
        query['tableId'] ??
        query['scene'] ??
        (mode == 'table' && sIndex + 2 < segments.length
            ? segments[sIndex + 2]
            : '');
    final isTableOrder =
        mode == 'table' ||
        mode == 'fastfood' ||
        mode == 'fastOrder' ||
        tableId.isNotEmpty;
    final app = AppScope.of(context).app;

    if (mode == 'personPay' || mode == 'cashier') {
      if (!mounted) return;
      setState(() {
        error = AppScope.of(context).language.text('paymentUnavailable');
        handling = false;
      });
      return;
    }
    if (isTableOrder) {
      final targetStore = storeId.isNotEmpty ? storeId : app.storeId;
      if (targetStore.isEmpty) return _invalidCode();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          settings: RouteSettings(
            name: _webSourceUrl(
              'inStoreMenu',
              storeId: targetStore,
              tableId: tableId,
              diningType: query['diningType'] ?? '4',
            ),
          ),
          builder: (_) => InStoreOrderPage(
            storeId: targetStore,
            tableId: tableId,
            diningType: query['diningType'] ?? '4',
          ),
        ),
      );
      return;
    }
    if (mode == 'storeGoods' || mode == 'goods' || storeId.isNotEmpty) {
      final targetStore = storeId.isNotEmpty ? storeId : app.storeId;
      if (targetStore.isEmpty) return _invalidCode();
      try {
        if (targetStore != app.storeId) {
          await app.selectStore({'id': targetStore});
        }
        if (!mounted) return;
        Navigator.popUntil(context, (route) => route.isFirst);
        await app.changeTab(1);
      } catch (_) {
        if (mounted)
          setState(() {
            error = AppScope.of(context).language.text('serviceUnavailable');
            handling = false;
          });
      }
      return;
    }
    _invalidCode();
  }

  void _invalidCode() {
    if (!mounted) return;
    setState(() {
      error = AppScope.of(context).language.text('invalidScanCode');
      handling = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('scanOrderTitle'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.text('scanOrderHint'), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          SizedBox(
            height: 320,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: scanner,
                    onDetect: (capture) {
                      final value = capture.barcodes.isEmpty
                          ? null
                          : capture.barcodes.first.rawValue;
                      if (value != null && value.isNotEmpty) {
                        manualCode.text = value;
                        _handleCode(value);
                      }
                    },
                  ),
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: 228,
                        height: 228,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white, width: 3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ),
                  if (handling)
                    const ColoredBox(
                      color: Color(0x66000000),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: manualCode,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: l.text('scanCodeField'),
              hintText: l.text('scanCodePlaceholder'),
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: handling || manualCode.text.trim().isEmpty
                ? null
                : () => _handleCode(manualCode.text),
            child: Text(l.text('openScannedOrder')),
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error!, style: const TextStyle(color: Colors.deepOrange)),
          ],
        ],
      ),
    );
  }
}

class InStoreCheckoutPage extends StatefulWidget {
  const InStoreCheckoutPage({super.key});
  @override
  State<InStoreCheckoutPage> createState() => _InStoreCheckoutPageState();
}

class _InStoreCheckoutPageState extends State<InStoreCheckoutPage> {
  final notes = TextEditingController();
  final mobile = TextEditingController();
  bool loading = true;
  bool submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    notes.dispose();
    mobile.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = AppScope.of(context).app;
    mobile.text = app.user['mobile']?.toString() ?? '';
    try {
      await app.refreshInStoreCheckout(notes: notes.text, mobile: mobile.text);
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _submitOrder() async {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    if (submitting) return;
    setState(() => submitting = true);
    try {
      await app.refreshInStoreCheckout(notes: notes.text, mobile: mobile.text);
      if (!mounted) return;
      if ('${app.checkout['payType'] ?? ''}' != '2') {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('paymentUnavailable'))));
        return;
      }
      final result = await app.api.post(
        'inStore/order',
        data: {
          'storeId': app.storeId,
          'tableId': app.inStoreTableId,
          'diningType': app.inStoreDiningType,
        },
      );
      final orderId = '${result['prentOrderSn'] ?? result['orderSn'] ?? ''}'
          .trim();
      if (orderId.isEmpty) throw StateError(l.text('networkError'));
      await app.loadCart();
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(
            name: _webSourceUrl('inStoreOrderDetail', id: orderId),
          ),
          builder: (_) =>
              OrderDetailPage(order: {'id': orderId}, sourceInStore: true),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('networkError'))));
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final goods = app.checkedOutItems.isNotEmpty
        ? app.checkedOutItems
        : app.cartGoods;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('confirmOrder'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.storefront),
                    title: Text(app.store['name']?.toString() ?? ''),
                    subtitle: Text(
                      '${l.text('tableNumber')} ${app.inStoreTableId == '0' ? '' : app.inStoreTableId}',
                    ),
                  ),
                ),
                Card(
                  child: Column(
                    children: [
                      for (final raw in goods)
                        if (raw is Map)
                          ListTile(
                            title: Text(
                              '${(raw['goods'] is Map ? raw['goods']['name'] : raw['name']) ?? ''}',
                            ),
                            subtitle: Text(
                              '${raw['num'] ?? 1} × ¥${raw['price'] ?? raw['money'] ?? 0}',
                            ),
                            trailing: Text('¥${raw['money'] ?? ''}'),
                          ),
                      const Divider(height: 1),
                      ListTile(
                        title: Text(l.text('total')),
                        trailing: Text(
                          '¥${app.checkout['money'] ?? app.cartTotal}',
                        ),
                      ),
                    ],
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        TextField(
                          controller: mobile,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: l.text('contact'),
                          ),
                        ),
                        TextField(
                          controller: notes,
                          maxLength: 100,
                          decoration: InputDecoration(
                            labelText: l.text('orderRemark'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed:
                !loading &&
                    !submitting &&
                    '${app.checkout['payType'] ?? ''}' == '2'
                ? _submitOrder
                : null,
            child: Text(
              '${app.checkout['payType'] ?? ''}' == '2'
                  ? submitting
                        ? l.text('loading')
                        : l.text('orderNow')
                  : l.text('paymentUnavailable'),
            ),
          ),
        ),
      ),
    );
  }
}

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  int dining = 1;
  final noteController = TextEditingController();
  final phoneController = TextEditingController();
  final addressController = TextEditingController();
  final timeController = TextEditingController();
  String selectedAddressId = '';
  String selectedCouponId = '';
  bool submitting = false;

  @override
  void dispose() {
    noteController.dispose();
    phoneController.dispose();
    addressController.dispose();
    timeController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshCheckout());
  }

  Future<void> _refreshCheckout() => AppScope.of(context).app.refreshCheckout(
    dining,
    notes: noteController.text,
    mobile: phoneController.text,
    addressId: selectedAddressId,
    serverTime: timeController.text,
    couponId: selectedCouponId,
  );

  Future<void> _chooseCoupon() async {
    final raw = AppScope.of(context).app.checkout['couponList'];
    final usable = raw is Map && raw['true'] is List
        ? List<dynamic>.from(raw['true'] as List)
        : raw is List
        ? List<dynamic>.from(raw)
        : <dynamic>[];
    if (usable.isEmpty) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutCouponSelectPage(
          initialCouponId: selectedCouponId,
          onSelectionChanged: (couponId) {
            if (!mounted) return;
            setState(() => selectedCouponId = couponId);
            _refreshCheckout();
          },
        ),
      ),
    );
  }

  Future<void> _chooseAddress() async {
    final app = AppScope.of(context).app;
    final language = AppScope.of(context).language;
    try {
      await _refreshCheckout();
      final addresses = await app.deliveryAddresses();
      if (!mounted) return;
      final selected = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              AddressBookPage(selectionMode: true, initialAddresses: addresses),
        ),
      );
      if (selected == null || !mounted) return;
      setState(() {
        selectedAddressId = '${selected['id'] ?? ''}';
        addressController.text =
            '${selected['address'] ?? ''} ${selected['description'] ?? ''}'
                .trim();
        phoneController.text = '${selected['mobile'] ?? phoneController.text}';
      });
      await _refreshCheckout();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(language.text('networkError'))));
      }
    }
  }

  Future<void> _editOrderNote(String placeholder) async {
    final note = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        settings: RouteSettings(
          name: _webSourceUrl(
            'orderNote',
            initialNote: noteController.text,
            notePlaceholder: placeholder,
          ),
        ),
        builder: (_) => OrderNotePage(
          initialNote: noteController.text,
          placeholder: placeholder,
        ),
      ),
    );
    if (note == null || !mounted) return;
    setState(() => noteController.text = note);
    await _refreshCheckout();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final setting = app.store['storeSetting'] is Map
        ? Map<String, dynamic>.from(app.store['storeSetting'])
        : <String, dynamic>{};
    final pickupEnabled =
        setting['pickupSwitch'] == 1 || setting['pickupSwitch'] == true;
    final takeoutEnabled =
        setting['takeoutSwitch'] == 1 || setting['takeoutSwitch'] == true;
    final inStoreScene = '${app.checkout['scene'] ?? ''}' == '3';
    final notesConfig = inStoreScene
        ? (app.config['inStoreOrderConfig'] is Map
              ? Map<String, dynamic>.from(app.config['inStoreOrderConfig'])
              : app.store['inStoreOrderConfig'] is Map
              ? Map<String, dynamic>.from(app.store['inStoreOrderConfig'])
              : <String, dynamic>{})
        : (app.config['orderSetting'] is Map
              ? Map<String, dynamic>.from(app.config['orderSetting'])
              : <String, dynamic>{});
    final notesEnabled =
        notesConfig['onOrderRemarks'] == 1 ||
        notesConfig['onOrderRemarks'] == true;
    final notesPrompt = '${notesConfig['takeOutDefaultPrompt'] ?? ''}'.trim();
    return Scaffold(
      appBar: AppBar(title: Text(l.text('confirmOrder'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                for (final mode in [
                  if (pickupEnabled) (1, l.text('pickup')),
                  if (takeoutEnabled) (2, l.text('delivery')),
                ])
                  RadioListTile<int>(
                    value: mode.$1,
                    groupValue: dining,
                    title: Text(mode.$2),
                    onChanged: (v) {
                      setState(() => dining = v ?? 0);
                      _refreshCheckout();
                    },
                  ),
              ],
            ),
          ),
          if (dining == 2) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.text('deliveryMode'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() => timeController.text = '');
                    _refreshCheckout();
                  },
                  child: Text(l.text('deliveryNow')),
                ),
                TextButton(
                  onPressed: () async {
                    final value = await showDatePicker(
                      context: context,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 30)),
                      initialDate: DateTime.now(),
                    );
                    if (value != null) {
                      timeController.text = value.toIso8601String().substring(
                        0,
                        10,
                      );
                      _refreshCheckout();
                    }
                  },
                  child: Text(l.text('scheduleDelivery')),
                ),
              ],
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(
                  addressController.text.isEmpty
                      ? l.text('selectAddress')
                      : addressController.text,
                ),
                subtitle: selectedAddressId.isEmpty
                    ? null
                    : Text(phoneController.text),
                trailing: const Icon(Icons.chevron_right),
                onTap: _chooseAddress,
              ),
            ),
          ] else ...[
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              onChanged: (_) => _refreshCheckout(),
              decoration: InputDecoration(labelText: l.text('contact')),
            ),
            Row(
              children: [
                Expanded(child: Text(l.text('startTime'))),
                TextButton(
                  onPressed: () async {
                    final value = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.now(),
                    );
                    if (value != null)
                      timeController.text = value.format(context);
                    if (value != null) _refreshCheckout();
                  },
                  child: Text(
                    timeController.text.isEmpty
                        ? l.text('arrivalSoon')
                        : timeController.text,
                  ),
                ),
              ],
            ),
          ],
          if (dining == 1 && pickupEnabled && takeoutEnabled) const Divider(),
          Card(
            child: Column(
              children:
                  (app.checkedOutItems.isEmpty
                          ? app.cartGoods
                          : app.checkedOutItems)
                      .map<Widget>(
                        (p) => ListTile(
                          title: Text(p['name']?.toString() ?? ''),
                          subtitle: Text('×${p['num'] ?? 1}'),
                          trailing: Text('¥${p['money'] ?? p['price'] ?? ''}'),
                        ),
                      )
                      .toList(),
            ),
          ),
          if ('${app.checkout['scene'] ?? ''}' != '3')
            Card(
              child: ListTile(
                leading: const Icon(Icons.local_offer_outlined),
                title: Text(l.text('availableCoupons')),
                subtitle: Text(
                  selectedCouponId.isNotEmpty &&
                          app.checkout['discounts'] is Map &&
                          app.checkout['discounts']['coupon'] is Map
                      ? '-¥${app.checkout['discounts']['coupon']['money'] ?? 0}'
                      : (int.tryParse('${app.checkout['couponCount'] ?? 0}') ??
                                0) >
                            0
                      ? l.text(
                          'availableCount',
                          args: {
                            'count': app.checkout['couponCount'] as Object,
                          },
                        )
                      : l.text('noneAvailable'),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap:
                    (int.tryParse('${app.checkout['couponCount'] ?? 0}') ?? 0) >
                        0
                    ? _chooseCoupon
                    : null,
              ),
            ),
          if (notesEnabled)
            Card(
              child: ListTile(
                title: Text(l.text('remark')),
                subtitle: Text(
                  noteController.text.isEmpty
                      ? (notesPrompt.isEmpty
                            ? l.text('orderNotePlaceholder')
                            : notesPrompt)
                      : noteController.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _editOrderNote(notesPrompt),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            '${l.text('total')}: ¥${app.cartTotal.toStringAsFixed(2)}',
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: null,
            child: Text(l.text('paymentUnavailable')),
          ),
        ),
      ),
    );
  }
}

class OrderNotePage extends StatefulWidget {
  const OrderNotePage({super.key, this.initialNote = '', this.placeholder});
  final String initialNote;
  final String? placeholder;

  @override
  State<OrderNotePage> createState() => _OrderNotePageState();
}

class _OrderNotePageState extends State<OrderNotePage> {
  late final TextEditingController controller = TextEditingController(
    text: widget.initialNote,
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final hint = widget.placeholder?.trim();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(l.text('orderRemark'))),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  maxLength: 50,
                  minLines: 4,
                  maxLines: 5,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: hint?.isNotEmpty == true
                        ? hint
                        : l.text('orderNotePlaceholder'),
                    counterText: '',
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${controller.text.length}/50 ${l.text('characters')}',
                    style: const TextStyle(
                      color: Color(0xff999999),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () =>
                      Navigator.pop(context, controller.text.trim()),
                  child: Text(l.text('submit')),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CheckoutCouponSelectPage extends StatefulWidget {
  const CheckoutCouponSelectPage({
    super.key,
    this.initialCouponId = '',
    this.onSelectionChanged,
  });

  final String initialCouponId;
  final ValueChanged<String>? onSelectionChanged;

  @override
  State<CheckoutCouponSelectPage> createState() =>
      _CheckoutCouponSelectPageState();
}

class _CheckoutCouponSelectPageState extends State<CheckoutCouponSelectPage> {
  late String selectedId = widget.initialCouponId;

  Widget _couponCard(dynamic raw, {required bool usable}) {
    final item = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final coupon = item['coupon'] is Map
        ? Map<String, dynamic>.from(item['coupon'])
        : item;
    final rule = coupon['rule'] is Map
        ? Map<String, dynamic>.from(coupon['rule'])
        : <String, dynamic>{};
    final language = AppScope.of(context).language;
    final type = '${coupon['type'] ?? ''}';
    final offer = switch (type) {
      '1' => '¥${rule['money'] ?? 0}',
      '2' => '${rule['discount'] ?? ''}${language.text('discountUnit')}',
      '3' => language.text('exchangeCoupon'),
      '4' =>
        '${rule['disContent']}' == '1'
            ? language.text('freeDelivery')
            : '${language.text('minus')} ¥${rule['money'] ?? 0}',
      '5' => '${language.text('fixed')} ¥${rule['money'] ?? 0}',
      _ => '',
    };
    final id = '${item['id'] ?? ''}';
    final checked = id.isNotEmpty && selectedId == id;
    final start =
        '${item['startTime'] ?? coupon['timeArr']?['startTime'] ?? ''}';
    final end = '${item['endTime'] ?? coupon['timeArr']?['endTime'] ?? ''}';
    final enabled = usable && coupon['isUse'] != 1;
    return Opacity(
      opacity: usable ? 1 : .55,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xffeeeeee)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: enabled
              ? () {
                  final nextId = checked ? '' : id;
                  setState(() => selectedId = nextId);
                  widget.onSelectionChanged?.call(nextId);
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                SizedBox(
                  width: 104,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        offer,
                        style: const TextStyle(
                          color: Color(0xffd84a43),
                          fontSize: 23,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${coupon['startSwitch']}' == '1'
                            ? '${language.text('minimumSpend')} ¥${coupon['startMoney'] ?? 0}'
                            : language.text('noThreshold'),
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${coupon['name'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (start.isNotEmpty || end.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${start.length > 10 ? start.substring(0, 10) : start} ~ ${end.length > 10 ? end.substring(0, 10) : end}',
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (usable)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(
                      checked
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: checked
                          ? Theme.of(context).colorScheme.primary
                          : Colors.black26,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final language = AppScope.of(context).language;
    final raw = AppScope.of(context).app.checkout['couponList'];
    final available = raw is Map && raw['true'] is List
        ? List<dynamic>.from(raw['true'] as List)
        : raw is List
        ? List<dynamic>.from(raw)
        : <dynamic>[];
    final unavailable = raw is Map && raw['false'] is List
        ? List<dynamic>.from(raw['false'] as List)
        : <dynamic>[];
    return Scaffold(
      appBar: AppBar(title: Text(language.text('couponListTitle'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final item in available) _couponCard(item, usable: true),
          if (unavailable.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 12),
              child: Text(
                language.text('unusableCoupons'),
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final item in unavailable) _couponCard(item, usable: false),
          ],
        ],
      ),
    );
  }
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  int filter = 0;
  // Keep the four tabs and backend state values used by source order-index.vue.
  final filters = ['inStore', 'storedValue', 'persionPay', 'couponPack'];
  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language, app = AppScope.of(context).app;
    final labels = [
      l.text('storeOrders'),
      l.text('storedValueOrders'),
      l.text('paymentOrders'),
      l.text('packageOrders'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.text('orders'))),
      body: !app.isLoggedIn
          ? Center(
              child: FilledButton(
                onPressed: () async {
                  final loggedIn = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginPage()),
                  );
                  if (loggedIn == true) await app.loadOrders(filters[filter]);
                },
                child: Text(l.text('loginToViewAccount')),
              ),
            )
          : Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: labels
                        .asMap()
                        .entries
                        .map(
                          (e) => ChoiceChip(
                            label: Text(e.value),
                            selected: filter == e.key,
                            onSelected: (_) {
                              setState(() => filter = e.key);
                              app.loadOrders(filters[e.key]);
                            },
                          ),
                        )
                        .toList(),
                  ),
                ),
                Expanded(
                  child: app.orders.isEmpty
                      ? Center(child: Text(l.text('noOrders')))
                      : ListView(
                          children: app.orders.map<Widget>((raw) {
                            final order = raw is Map
                                ? Map<String, dynamic>.from(raw)
                                : <String, dynamic>{};
                            final subOrder = order['subOrder'] is Map
                                ? Map<String, dynamic>.from(order['subOrder'])
                                : order;
                            return Card(
                              child: ListTile(
                                title: Text(
                                  subOrder['store']?['name']?.toString() ?? '',
                                ),
                                subtitle: Text(
                                  subOrder['orderSn']?.toString() ?? '',
                                ),
                                trailing: Text(
                                  subOrder['stateFormat']?.toString() ?? '',
                                ),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        OrderDetailPage(order: subOrder),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),
              ],
            ),
    );
  }
}

class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({
    super.key,
    required this.order,
    this.sourceInStore = false,
  });
  final Map<String, dynamic> order;
  final bool sourceInStore;

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  late Map<String, dynamic> order = widget.order;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final id = '${widget.order['id'] ?? widget.order['orderSn']}';
      final result = widget.sourceInStore
          ? await AppScope.of(context).app.api.get('inStore/order/$id')
          : await AppScope.of(context).app.orderDetail(id);
      if (mounted) setState(() => order = result);
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final products = order['goodsList'] is List
        ? order['goodsList'] as List
        : (order['goods'] is List ? order['goods'] as List : <dynamic>[]);
    final state = int.tryParse('${order['state'] ?? 0}') ?? 0;
    final scene = int.tryParse('${order['scene'] ?? 0}') ?? 0;
    final diningType = int.tryParse('${order['diningType'] ?? 0}') ?? 0;
    final isInStore = diningType == 4 || diningType == 5 || diningType == 6;
    final orderId = '${order['id'] ?? widget.order['id'] ?? ''}';
    final orderSn = '${order['orderSn'] ?? ''}';
    final orderSetting = app.config['orderSetting'] is Map
        ? Map<String, dynamic>.from(app.config['orderSetting'])
        : <String, dynamic>{};
    final canRefund =
        orderSetting['onUserAllowRefunds'] == 1 &&
        ((scene == 1 && state > 1 && state <= 5) ||
            (scene == 2 && state > 1 && state <= 4));
    final canConfirmReceipt =
        (scene == 1 && state == 5) || (scene == 2 && state == 4);
    final canCancelInStore = isInStore && state == 2;
    final canCompleteInStore =
        (diningType == 5 || diningType == 6) && state == 4;
    final canAddFood =
        isInStore &&
        (order['addFood'] == true ||
            order['addFood'] == 1 ||
            '${order['addFood']}' == '1');
    final canOrderAgain =
        !isInStore && (scene == 1 || scene == 2) && state == 4;
    final inStoreSetting =
        order['store'] is Map && order['store']['inStoreSetting'] is Map
        ? Map<String, dynamic>.from(order['store']['inStoreSetting'])
        : <String, dynamic>{};
    final inStoreOrderSetting = inStoreSetting['order'] is Map
        ? Map<String, dynamic>.from(inStoreSetting['order'])
        : <String, dynamic>{};
    final canCallWaiter =
        diningType == 4 &&
        (inStoreOrderSetting['attendant'] == 1 ||
            inStoreOrderSetting['attendant'] == true ||
            '${inStoreOrderSetting['attendant']}' == '1');
    return Scaffold(
      appBar: AppBar(title: Text(l.text('orderDetail'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: ListTile(
                    title: Text(order['stateFormat']?.toString() ?? ''),
                    subtitle: Text(
                      '${l.text('orderNumber')}: ${order['orderSn'] ?? ''}',
                    ),
                  ),
                ),
                if (order['store'] is Map)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.storefront),
                      title: Text(order['store']['name']?.toString() ?? ''),
                      subtitle: Text(
                        order['store']['storeMobile']?.toString() ?? '',
                      ),
                    ),
                  ),
                Card(
                  child: Column(
                    children: products.map<Widget>((raw) {
                      final item = Map<String, dynamic>.from(raw);
                      final good = item['goods'] is Map
                          ? Map<String, dynamic>.from(item['goods'])
                          : item;
                      final attr = item['attrData'] is Map
                          ? Map<String, dynamic>.from(item['attrData'])
                          : <String, dynamic>{};
                      final selection =
                          [attr['spec'], attr['attr'], attr['matal']]
                              .where(
                                (value) => value != null && '$value'.isNotEmpty,
                              )
                              .join(' · ');
                      return ListTile(
                        title: Text(good['name']?.toString() ?? ''),
                        subtitle: selection.isEmpty ? null : Text(selection),
                        trailing: Text(
                          '×${item['num'] ?? 1}   ¥${item['money'] ?? item['price'] ?? ''}',
                        ),
                      );
                    }).toList(),
                  ),
                ),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(l.text('orderTime')),
                        trailing: Text(
                          order['createTime']?.toString() ??
                              order['createdAt']?.toString() ??
                              '',
                        ),
                      ),
                      ListTile(
                        title: Text(l.text('total')),
                        trailing: Text(
                          '¥${order['money'] ?? order['payMoney'] ?? ''}',
                        ),
                      ),
                      if (order['notes'] != null)
                        ListTile(
                          title: Text(l.text('orderRemark')),
                          subtitle: Text('${order['notes']}'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar:
          !loading &&
              (state == 1 ||
                  canRefund ||
                  canConfirmReceipt ||
                  canCancelInStore ||
                  canCompleteInStore ||
                  canOrderAgain ||
                  canCallWaiter ||
                  canAddFood)
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (state == 1 && !isInStore)
                      OutlinedButton(
                        onPressed: () async {
                          final yes = await showDialog<bool>(
                            context: context,
                            builder: (dialog) => AlertDialog(
                              content: Text(l.text('cancelConfirm')),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialog, false),
                                  child: Text(l.text('cancel')),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(dialog, true),
                                  child: Text(l.text('confirm')),
                                ),
                              ],
                            ),
                          );
                          if (yes != true) return;
                          try {
                            await app.cancelOrder(orderId);
                            if (mounted) await _load();
                          } catch (_) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l.text('networkError'))),
                              );
                            }
                          }
                        },
                        child: Text(l.text('cancelOrder')),
                      ),
                    if (canRefund)
                      OutlinedButton(
                        onPressed: () => _requestRefund(context, order),
                        child: Text(l.text('requestRefund')),
                      ),
                    if (canConfirmReceipt)
                      FilledButton(
                        onPressed: () async {
                          final yes = await showDialog<bool>(
                            context: context,
                            builder: (dialog) => AlertDialog(
                              content: Text(l.text('receiptConfirm')),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialog, false),
                                  child: Text(l.text('cancel')),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(dialog, true),
                                  child: Text(l.text('confirm')),
                                ),
                              ],
                            ),
                          );
                          if (yes != true) return;
                          try {
                            await app.confirmOrderReceipt(orderId);
                            if (mounted) await _load();
                          } catch (_) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l.text('networkError'))),
                              );
                            }
                          }
                        },
                        child: Text(l.text('confirmReceipt')),
                      ),
                    if (canCancelInStore)
                      OutlinedButton(
                        onPressed: () => _runInStoreAction(
                          context,
                          confirmText: l.text('cancelConfirm'),
                          action: () => app.cancelInStoreOrder(orderId),
                        ),
                        child: Text(l.text('cancelOrder')),
                      ),
                    if (canCompleteInStore)
                      FilledButton(
                        onPressed: () => _runInStoreAction(
                          context,
                          confirmText: l.text('finishOrder'),
                          action: () => app.completeInStoreOrder(orderSn),
                        ),
                        child: Text(l.text('finishOrder')),
                      ),
                    if (canAddFood)
                      OutlinedButton.icon(
                        onPressed: () => _continueAddingFood(context),
                        icon: const Icon(Icons.add_shopping_cart),
                        label: Text(l.text('continueAdding')),
                      ),
                    if (canOrderAgain)
                      OutlinedButton(
                        onPressed: () => _orderAgain(context, app),
                        child: Text(l.text('orderAgain')),
                      ),
                    if (canCallWaiter)
                      OutlinedButton.icon(
                        onPressed: () => _callWaiter(context, app, order, l),
                        icon: const Icon(Icons.notifications_active_outlined),
                        label: Text(l.text('callWaiter')),
                      ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Future<void> _requestRefund(
    BuildContext context,
    Map<String, dynamic> order,
  ) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => RefundPage(order: order)),
    );
    if (result != true) return;
    try {
      if (mounted) await _load();
    } catch (_) {
      // The detail page reload reports API errors on the next refresh.
    }
  }

  Future<void> _runInStoreAction(
    BuildContext context, {
    required String confirmText,
    required Future<void> Function() action,
  }) async {
    final l = AppScope.of(context).language;
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        content: Text(confirmText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l.text('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l.text('confirm')),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await action();
      if (mounted) await _load();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _callWaiter(
    BuildContext context,
    CustomerAppState app,
    Map<String, dynamic> order,
    LanguageController language,
  ) async {
    final table = order['table'] is Map
        ? Map<String, dynamic>.from(order['table'])
        : <String, dynamic>{};
    final tableId = '${table['id'] ?? ''}';
    if (tableId.isEmpty) return;
    try {
      final message = await app.callInStoreWaiter(tableId);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              message.isEmpty ? language.text('callWaiter') : message,
            ),
          ),
        );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _orderAgain(BuildContext context, CustomerAppState app) async {
    final sourceStore = order['store'];
    if (sourceStore is Map && '${sourceStore['id'] ?? ''}' != app.storeId) {
      try {
        await app.selectStore(Map<String, dynamic>.from(sourceStore));
      } catch (error) {
        if (mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('$error')));
        return;
      }
    }
    await app.changeTab(1);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _continueAddingFood(BuildContext context) async {
    final table = order['table'] is Map
        ? Map<String, dynamic>.from(order['table'])
        : <String, dynamic>{};
    final store = order['store'] is Map
        ? Map<String, dynamic>.from(order['store'])
        : <String, dynamic>{};
    final tableId = '${table['id'] ?? order['tableId'] ?? '0'}';
    final storeId = '${store['id'] ?? order['storeId'] ?? ''}';
    if (storeId.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => InStoreOrderPage(
          storeId: storeId,
          tableId: tableId,
          diningType: '${order['diningType'] ?? '4'}',
        ),
      ),
    );
  }
}

class RefundPage extends StatefulWidget {
  const RefundPage({super.key, required this.order});
  final Map<String, dynamic> order;

  @override
  State<RefundPage> createState() => _RefundPageState();
}

class _RefundPageState extends State<RefundPage> {
  final otherReason = TextEditingController();
  String selected = '0';
  bool submitting = false;

  @override
  void dispose() {
    otherReason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l = AppScope.of(context).language;
    final config = AppScope.of(context).app.config['orderSetting'] is Map
        ? Map<String, dynamic>.from(
            AppScope.of(context).app.config['orderSetting'],
          )
        : <String, dynamic>{};
    final reasons = config['onRefundReason'] == 1 && config['drawback'] is List
        ? (config['drawback'] as List)
              .where((value) => value != null && '$value'.isNotEmpty)
              .map((value) => '$value')
              .toList()
        : <String>[];
    final reason = reasons.isEmpty || selected == '0'
        ? otherReason.text.trim()
        : selected;
    if (reason.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('selectRefundReason'))));
      return;
    }
    setState(() => submitting = true);
    try {
      await AppScope.of(context).app.requestOrderRefund(
        '${widget.order['id']}',
        '${widget.order['storeId'] ?? widget.order['store']?['id'] ?? ''}',
        reason,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
    if (mounted) setState(() => submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final config = AppScope.of(context).app.config['orderSetting'] is Map
        ? Map<String, dynamic>.from(
            AppScope.of(context).app.config['orderSetting'],
          )
        : <String, dynamic>{};
    final reasons = config['onRefundReason'] == 1 && config['drawback'] is List
        ? (config['drawback'] as List)
              .where((value) => value != null && '$value'.isNotEmpty)
              .map((value) => '$value')
              .toList()
        : <String>[];
    return Scaffold(
      appBar: AppBar(title: Text(l.text('requestRefund'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '${l.text('orderNumber')}: ${widget.order['orderSn'] ?? ''}',
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.text('refundReason'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (reasons.isNotEmpty) ...[
                    for (final reason in reasons)
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: reason,
                        groupValue: selected,
                        title: Text(reason),
                        onChanged: (value) =>
                            setState(() => selected = value ?? '0'),
                      ),
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: '0',
                      groupValue: selected,
                      title: Text(l.text('otherReason')),
                      onChanged: (value) =>
                          setState(() => selected = value ?? '0'),
                    ),
                  ],
                  if (reasons.isEmpty || selected == '0')
                    TextField(
                      controller: otherReason,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: l.text('refundReasonHint'),
                        filled: true,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: submitting ? null : _submit,
            child: Text(
              submitting ? l.text('loading') : l.text('submitRefund'),
            ),
          ),
        ),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final mobileController = TextEditingController();
  final codeController = TextEditingController();
  Timer? cooldown;
  int seconds = 0;
  bool agreed = false;
  bool submitting = false;

  @override
  void dispose() {
    cooldown?.cancel();
    mobileController.dispose();
    codeController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    cooldown?.cancel();
    setState(() => seconds = 60);
    cooldown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (seconds <= 1) {
        timer.cancel();
        if (mounted) setState(() => seconds = 0);
      } else if (mounted) {
        setState(() => seconds--);
      }
    });
  }

  Future<void> _sendCode() async {
    final mobile = mobileController.text.trim();
    if (mobile.length < 8) return;
    try {
      await AppScope.of(context).app.sendLoginCode(mobile);
      if (mounted) _startCooldown();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppScope.of(context).language.text('networkError')),
          ),
        );
      }
    }
  }

  Future<void> _login() async {
    final l = AppScope.of(context).language;
    if (!agreed ||
        mobileController.text.trim().length < 8 ||
        codeController.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('completeLoginInfo'))));
      return;
    }
    setState(() => submitting = true);
    try {
      await AppScope.of(context).app.loginWithMobile(
        mobileController.text.trim(),
        codeController.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('loginFailed'))));
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('loginRegister'))),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 48),
          Text(
            l.text('loginRegister'),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 28),
          TextField(
            controller: mobileController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: l.text('phoneNumber'),
              prefixIcon: const Icon(Icons.phone_iphone),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: codeController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l.text('verificationCode'),
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: TextButton(
                onPressed: seconds > 0 ? null : _sendCode,
                child: Text(seconds > 0 ? '$seconds s' : l.text('sendCode')),
              ),
            ),
          ),
          const SizedBox(height: 18),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: agreed,
            onChanged: (value) => setState(() => agreed = value ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l.text('agreeTerms')),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: submitting ? null : _login,
            child: submitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l.text('loginNow')),
          ),
        ],
      ),
    );
  }
}

class MinePage extends StatelessWidget {
  const MinePage({super.key});
  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final pageSetting = app.userLayout['pageSetting'] is Map
        ? Map<String, dynamic>.from(app.userLayout['pageSetting'])
        : <String, dynamic>{};
    final rawNavStyles = pageSetting['styles'] is String
        ? _decodeJsonOrValue(pageSetting['styles'] as String)
        : pageSetting['styles'];
    final navStyles = rawNavStyles is Map
        ? Map<String, dynamic>.from(rawNavStyles)
        : <String, dynamic>{};
    final hasLayout = app.userLayout['list'] is List;
    final showNav = '${navStyles['navOpen'] ?? ''}' == '1';
    final copyright = app.layout['copyright'] is Map
        ? Map<String, dynamic>.from(app.layout['copyright'])
        : <String, dynamic>{};
    return Scaffold(
      backgroundColor:
          _parseColor(navStyles['colorIcon']?.toString()) ??
          Theme.of(context).scaffoldBackgroundColor,
      appBar: !hasLayout || showNav
          ? AppBar(
              title: Text(navStyles['navTitle']?.toString() ?? l.text('mine')),
              backgroundColor: _parseColor(navStyles['navColorBg']?.toString()),
              foregroundColor: _parseColor(navStyles['colorWord']?.toString()),
            )
          : null,
      body: AnimatedBuilder(
        animation: app,
        builder: (context, _) => Stack(
          children: [
            ListView(
              children: [
                ListTile(
                  title: Text(l.text('language')),
                  trailing: Text('${l.text(l.locale.name)}　›'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LanguagePage()),
                  ),
                ),
                if (!hasLayout)
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(24),
                    child: InkWell(
                      onTap: app.isLoggedIn
                          ? () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ProfilePage(),
                              ),
                            )
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LoginPage(),
                              ),
                            ),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            radius: 30,
                            child: Icon(Icons.person),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              app.isLoggedIn
                                  ? app.user['mobile']?.toString() ??
                                        l.text('profile')
                                  : l.text('loginToViewAccount'),
                              style: const TextStyle(fontSize: 18),
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                if (hasLayout)
                  for (final block in app.userLayout['list'] as List)
                    if (block is Map &&
                        ('${block['hide']}' == '1' || block['hide'] == true))
                      _userLayoutModule(
                        context,
                        Map<String, dynamic>.from(block),
                      ),
                ListTile(
                  leading: const Icon(Icons.settings_ethernet_outlined),
                  title: Text(l.text('apiSettings')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ApiSettingsPage()),
                  ),
                ),
                if (copyright.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 36),
                    child: Column(
                      children: [
                        if ('${copyright['appImg'] ?? ''}'.isNotEmpty)
                          _networkImage(
                            '${copyright['appImg']}',
                            width: 38,
                            height: 38,
                          ),
                        if ('${copyright['name'] ?? ''}'.isNotEmpty)
                          InkWell(
                            onTap: '${copyright['weChat'] ?? ''}' == '2'
                                ? () => openExternalUrl(
                                    'tel:${copyright['phone'] ?? '123456'}',
                                  )
                                : null,
                            child: Text(
                              '${copyright['name']}',
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ),
                        if ('${copyright['intro'] ?? ''}'.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '${copyright['intro']}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
            if (app.userLayout['userAd'] is List &&
                (app.userLayout['userAd'] as List).isNotEmpty)
              _HomeAdOverlay(
                ads: app.userLayout['userAd'] as List,
                gift: null,
                windowCoupon: null,
                birthday: null,
              ),
          ],
        ),
      ),
    );
  }
}

void _openMineItem(BuildContext context, String key, bool loggedIn) {
  if (key == 'profile') {
    if (!loggedIn) {
      Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      ).then((success) {
        if (success == true && context.mounted) {
          _openMineItem(context, key, true);
        }
      });
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ProfilePage()),
      );
    }
    return;
  }
  if (key == 'settings') {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LanguagePage()),
    );
    return;
  }
  if (key == 'memberBenefits') {
    _openSourceRoute(context, key);
    return;
  }
  if (key == 'equityCards' || key == 'collectPoints') {
    if (!loggedIn) {
      Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      ).then((success) {
        if (success == true && context.mounted) {
          _openMineItem(context, key, true);
        }
      });
      return;
    }
    _openSourceRoute(context, key);
    return;
  }
  if (!loggedIn) {
    Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    ).then((success) {
      if (success == true && context.mounted) {
        _openMineItem(context, key, true);
      }
    });
    return;
  }
  final page = key == 'addressManagement'
      ? const AddressBookPage()
      : _mineDestination(key);
  Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final picker = ImagePicker();
  final nickname = TextEditingController();
  final realName = TextEditingController();
  String sex = '1';
  String birthday = '';
  String avatar = '';
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final user = AppScope.of(context).app.user;
    nickname.text = user['nickname']?.toString() ?? '';
    realName.text = user['realName']?.toString() ?? '';
    sex = '${user['sex'] ?? 1}';
    birthday = user['birthday']?.toString() ?? '';
    avatar = user['avatar']?.toString() ?? '';
  }

  @override
  void dispose() {
    nickname.dispose();
    realName.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final language = AppScope.of(context).language;
    if (nickname.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(language.text('profileRequired'))));
      return;
    }
    setState(() => saving = true);
    try {
      await AppScope.of(context).app.updateCustomerProfile({
        'avatar': avatar,
        'nickname': nickname.text.trim(),
        'realName': realName.text.trim(),
        'sex': sex,
        if (birthday.isNotEmpty) 'birthday': birthday,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(language.text('profileSaved'))));
      Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _pickAvatar() async {
    try {
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final uploaded = await AppScope.of(
        context,
      ).app.uploadCustomerAvatar(base64Encode(bytes));
      if (uploaded.isNotEmpty && mounted) setState(() => avatar = uploaded);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  Future<void> _pickBirthday() async {
    if (birthday.isNotEmpty) return;
    final today = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime(today.year - 18, today.month, today.day),
      firstDate: DateTime(1900),
      lastDate: today,
    );
    if (selected != null) {
      setState(
        () => birthday =
            '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final mobile = app.user['mobile']?.toString() ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(l.text('profile'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: const EdgeInsets.only(top: 48, bottom: 16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  Transform.translate(
                    offset: const Offset(0, -36),
                    child: InkWell(
                      onTap: _pickAvatar,
                      borderRadius: BorderRadius.circular(48),
                      child: CircleAvatar(
                        radius: 40,
                        backgroundImage: avatar.isNotEmpty
                            ? NetworkImage(avatar)
                            : null,
                        child: avatar.isEmpty
                            ? const Icon(Icons.add_a_photo_outlined, size: 32)
                            : null,
                      ),
                    ),
                  ),
                  if (mobile.isNotEmpty)
                    _profileReadOnly(
                      l.text('userId'),
                      '${app.user['id'] ?? ''}',
                    ),
                  _profileInput(l.text('nickname'), nickname),
                  _profileReadOnly(l.text('phoneNumber'), mobile),
                  _profileInput(l.text('realName'), realName),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.text('gender')),
                    trailing: SegmentedButton<String>(
                      segments: [
                        ButtonSegment(value: '1', label: Text(l.text('male'))),
                        ButtonSegment(
                          value: '2',
                          label: Text(l.text('female')),
                        ),
                      ],
                      selected: {sex == '2' ? '2' : '1'},
                      onSelectionChanged: (selected) =>
                          setState(() => sex = selected.first),
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.text('birthday')),
                    subtitle: Text(
                      birthday.isEmpty ? l.text('birthdayLocked') : birthday,
                    ),
                    trailing: birthday.isEmpty
                        ? const Icon(Icons.chevron_right)
                        : null,
                    onTap: birthday.isEmpty ? _pickBirthday : null,
                  ),
                ],
              ),
            ),
          ),
          FilledButton(
            onPressed: saving ? null : _save,
            child: saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l.text('saveChanges')),
          ),
          if (mobile.isNotEmpty)
            TextButton(onPressed: app.logout, child: Text(l.text('logout'))),
        ],
      ),
    );
  }
}

Widget _profileInput(String title, TextEditingController controller) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: TextField(
    controller: controller,
    decoration: InputDecoration(
      labelText: title,
      border: const UnderlineInputBorder(),
    ),
  ),
);

Widget _profileReadOnly(String title, String value) => ListTile(
  contentPadding: EdgeInsets.zero,
  title: Text(title),
  trailing: Text(value, style: const TextStyle(color: Colors.black54)),
);

String _configuredLayoutUrl(dynamic target) {
  if (target is String) {
    try {
      final decoded = jsonDecode(target);
      if (decoded is Map) return _configuredLayoutUrl(decoded);
    } catch (_) {}
    return target;
  }
  if (target is! Map) return '';
  final link = target['link'];
  if (link is Map) {
    final type = '${link['type'] ?? ''}';
    if (type == 'webUrl') return '${link['url'] ?? ''}';
    if (type == 'miniUrl') return '${link['url'] ?? ''}';
    if (type == 'mini') {
      final path = '${link['path'] ?? link['xcx_name'] ?? ''}'.trim();
      return path.isNotEmpty && _layoutRouteKey(path).isNotEmpty
          ? path
          : 'miniProgramUnavailable';
    }
  }
  final params = '${target['params'] ?? ''}';
  final name = target['name'] is Map ? target['name'] as Map : const {};
  if (params == 'platform' && '${name['id'] ?? ''}' == 'distribution') {
    return 'pages/order/distribution/fxzx';
  }
  if (params == 'platform') {
    final routes = <String, String>{
      'index': 'pages/index/index',
      'takeFood': 'pages/index/goods',
      'takeoutfood': 'pages/index/goods',
      'goods': 'pages/index/goods',
      'myOrder': 'pages/index/order-index',
      'member': 'pages/index/my-index',
      'myAddress': 'pages/my/addres/addresses',
      'contactCustomer': 'pages/my/other/zkf',
      'conceal': 'pages/my/other/gywm?t=协议政策&p=1',
      'aboutUs': 'pages/my/other/gywmtwo',
      'helpCenter': 'pages/my/other/bzzx',
      'couponCenter': 'pages/other/coupon/center',
      'rollPackage':
          'pages/other/rollPackage/rolldl?id=${target['value'] is Map ? (target['value'] as Map)['id'] ?? '' : ''}',
      'myCoupon': 'pages/other/coupon/couponList',
      'giftCard': 'pages/other/giftCard/cardList',
      'balanceRecharge': 'pages/other/recharge/index',
      'signIndex': 'pages/my/signin/index',
      'integralShop': 'pages/my/integral/shop-index',
      'navigation': 'pages/shop/select/index?page=index',
      'cardIndex': 'pages/order/vip/wkk',
      'vipCode': 'pages/my/user/mr-code',
      'setPoint': 'pages/other/setPoint/pointdl',
      'exchange': 'pages/other/coupon/dhm',
      'cashier': 'pages/shop/in/dmf',
      'fastOrder': 'pages/shop/in/goods',
      'queuing': 'pages/my/lineup/pdqh',
      'reserve': 'pages/other/reserve/index',
      'oldWithNew': 'pages/order/invitation/yqyl',
      'wifi': 'pages/other/wifi',
      'pData': 'pages/other/chooseAvatar',
      'vipEquity': 'pages/my/vip/wkk',
      'pwCoupon': 'pages/other/pwCoupon/index',
      'drinks': 'pages/order/storage/list',
      'payVip': 'pages/other/payVip/index',
      'scanOrder': 'scanOrder',
    };
    final namedRoutes = <String, String>{
      'myOrder': 'pages/index/order-index',
      'waitPay': 'pages/index/order-index?state=0',
      'waitDelivery': 'pages/index/order-index?state=1',
      'waitTake': 'pages/index/order-index?state=2',
      'waitComment': 'pages/index/order-index?state=3',
      'allOrder': 'pages/index/order-index',
      'integral': 'pages/my/integral/my-integral',
      'integralLog': 'pages/my/integral/my-integral',
      'integralRecord': 'pages/my/integral/integral-record',
      'jfdd': 'pages/my/integral/integral-record',
      'couponHistory': 'pages/other/coupon/hisCoupon',
      'giftCardRedeem': 'pages/other/giftCard/dhCard',
      'giftCardHistory': 'pages/other/giftCard/hisCard',
      'myGiftCard': 'pages/other/giftCard/hisCard',
      'seeGoods': 'pages/shop/seeGoods',
    };
    final id = '${name['id'] ?? ''}';
    final normalizedId = id.toLowerCase();
    final normalizedRoutes = {
      for (final entry in routes.entries) entry.key.toLowerCase(): entry.value,
    };
    if (normalizedId == 'shopsignup' || normalizedId == 'shoporder') {
      return 'sourceUnavailable';
    }
    if (normalizedId == 'goods' && target['value'] is Map) {
      final storeId = '${(target['value'] as Map)['id'] ?? ''}';
      if (storeId.isNotEmpty) return 'pages/index/goods?storeId=$storeId';
    }
    if (id == 'couponCenter') {
      final couponId = target['value'] is Map
          ? '${(target['value'] as Map)['id'] ?? ''}'
          : '';
      return couponId.isEmpty
          ? 'pages/other/coupon/center'
          : 'pages/other/coupon/coupondl?couponId=$couponId';
    }
    if (id == 'officialLink') return 'officialLink';
    return normalizedRoutes[normalizedId] ?? namedRoutes[id] ?? '';
  }
  if (params == 'link') return '${target['category'] ?? ''}';
  if (params == 'call') {
    final phone = target['param'] is Map
        ? '${(target['param'] as Map)['phone'] ?? ''}'
        : '';
    return phone.isEmpty ? '' : 'tel:$phone';
  }
  if (params == 'productCategory') return 'pages/index/goods';
  if (params == 'product') {
    return 'pages/shop/out/goods-dl?gid=${name['id'] ?? ''}';
  }
  if (params == 'customPage') {
    return 'pages/order/other/custom?pid=${name['id'] ?? ''}';
  }
  if (params == 'appjump') {
    final path = '${name['path'] ?? ''}'.trim();
    return path.isNotEmpty && _layoutRouteKey(path).isNotEmpty
        ? path
        : 'miniProgramUnavailable';
  }
  return '${target['url'] ?? ''}';
}

class StoreLicensesPage extends StatefulWidget {
  const StoreLicensesPage({super.key, required this.infoJson});
  final String infoJson;

  @override
  State<StoreLicensesPage> createState() => _StoreLicensesPageState();
}

class _StoreLicensesPageState extends State<StoreLicensesPage> {
  int tab = 0;
  Map<String, dynamic> info = {};

  @override
  void initState() {
    super.initState();
    try {
      final decoded = jsonDecode(widget.infoJson);
      if (decoded is Map) info = Map<String, dynamic>.from(decoded);
    } catch (_) {}
  }

  List<String> get images {
    final raw = info[tab == 0 ? 'tradeLicense' : 'businessLicense'];
    if (raw is! List) return const [];
    return raw
        .map(
          (value) => value is Map
              ? '${value['url'] ?? value['img'] ?? value['path'] ?? ''}'
              : '$value',
        )
        .where((value) => value.isNotEmpty)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final titles = [l.text('tradeLicense'), l.text('businessLicense')];
    return Scaffold(
      appBar: AppBar(title: Text(titles[tab])),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(titles[0])),
                ButtonSegment(value: 1, label: Text(titles[1])),
              ],
              selected: {tab},
              onSelectionChanged: (value) => setState(() => tab = value.first),
            ),
          ),
          Expanded(
            child: images.isEmpty
                ? Center(child: Text(l.text('noMore')))
                : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                    itemCount: images.length,
                    itemBuilder: (context, index) => GestureDetector(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (_) => Dialog(
                          insetPadding: const EdgeInsets.all(12),
                          child: InteractiveViewer(
                            child: _networkImage(
                              images[index],
                              width: double.infinity,
                              height: MediaQuery.sizeOf(context).height * .7,
                            ),
                          ),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _networkImage(
                          images[index],
                          width: double.infinity,
                          height: double.infinity,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class CustomLayoutPage extends StatefulWidget {
  const CustomLayoutPage({super.key, required this.id});
  final String id;

  @override
  State<CustomLayoutPage> createState() => _CustomLayoutPageState();
}

class _CustomLayoutPageState extends State<CustomLayoutPage> {
  bool loading = true;
  Map<String, dynamic> layout = {};
  Object? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await AppScope.of(
        context,
      ).app.api.get('drag/${widget.id}');
      final value = response['data'] is Map
          ? response['data']
          : response['value'] is Map
          ? response['value']
          : response;
      layout = Map<String, dynamic>.from(value as Map);
      if (layout['list'] is String) {
        final parsed = jsonDecode(layout['list'] as String);
        layout['list'] = parsed;
      }
    } catch (e) {
      error = e;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final setting = layout['pageSetting'] is Map
        ? Map<String, dynamic>.from(layout['pageSetting'])
        : <String, dynamic>{};
    final styles = setting['styles'] is Map
        ? Map<String, dynamic>.from(setting['styles'])
        : <String, dynamic>{};
    final blocks = layout['list'] is List
        ? layout['list'] as List
        : <dynamic>[];
    return Scaffold(
      appBar: AppBar(title: Text('${styles['navTitle'] ?? ''}')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Center(child: Text('$error'))
          : ListView(
              children: [
                for (final block in blocks)
                  if (block is Map &&
                      ('${block['hide']}' == '1' || block['hide'] == true))
                    _userLayoutModule(
                      context,
                      Map<String, dynamic>.from(block),
                    ),
              ],
            ),
    );
  }
}

Widget _userLayoutModule(BuildContext context, Map<String, dynamic> module) {
  final app = AppScope.of(context).app;
  final language = AppScope.of(context).language;
  final name = '${module['name'] ?? ''}';
  final rawStyles = module['styles'];
  final parsedStyles = rawStyles is String ? jsonDecode(rawStyles) : rawStyles;
  final styles = parsedStyles is Map
      ? Map<String, dynamic>.from(parsedStyles)
      : <String, dynamic>{};
  final color = _parseColor(styles['colorBg']?.toString());
  final padding = EdgeInsets.fromLTRB(
    (double.tryParse('${styles['marginLR'] ?? 12}') ?? 12).clamp(0, 32),
    (double.tryParse('${styles['marginTop'] ?? 8}') ?? 8).clamp(0, 32),
    (double.tryParse('${styles['marginLR'] ?? 12}') ?? 12).clamp(0, 32),
    (double.tryParse('${styles['marginBottom'] ?? 8}') ?? 8).clamp(0, 32),
  );
  if (name == 'lines') {
    final height = double.tryParse('${styles['height'] ?? 1}') ?? 1;
    final margin = double.tryParse('${styles['marginTB'] ?? 20}') ?? 20;
    final lineColor =
        _parseColor(styles['lineBg']?.toString()) ?? const Color(0xffeeeeee);
    final type = '${styles['type'] ?? ''}';
    return Container(
      color: _parseColor(styles['colorBg']?.toString()),
      margin: EdgeInsets.symmetric(vertical: margin.clamp(0, 48)),
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: type == '3'
          ? Container(
              height: height,
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: lineColor),
                  bottom: BorderSide(color: lineColor),
                ),
              ),
            )
          : type == '4'
          ? CustomPaint(
              size: Size(double.infinity, height.clamp(1, 8)),
              painter: _DashedDividerPainter(lineColor),
            )
          : Container(height: height.clamp(1, 8), color: lineColor),
    );
  }
  if (name == 'picLunbo' || name == 'pictures') {
    final images = styles['imgUrl'] is List
        ? (styles['imgUrl'] as List).whereType<Map>().toList()
        : <Map>[];
    final configuredHeight =
        double.tryParse('${styles['height'] ?? 160}') ?? 160;
    final height =
        (configuredHeight *
                2 *
                (MediaQuery.sizeOf(context).width.clamp(0, 750) / 750))
            .clamp(80, 1000)
            .toDouble();
    if (name == 'picLunbo' && '${styles['picType'] ?? ''}' == '2') {
      final poster = images.isNotEmpty ? '${images.first['img'] ?? ''}' : '';
      return Padding(
        padding: padding,
        child: sourceVideo(
          url: '${styles['videoUrl'] ?? ''}',
          poster: poster,
          height: height,
          autoplay: '${styles['videoAutoplay'] ?? ''}' != '2',
          loop: '${styles['videoLoop'] ?? ''}' == '1',
          controls: false,
        ),
      );
    }
    if (images.isEmpty) return const SizedBox.shrink();
    final topRadius =
        double.tryParse('${styles['tCircle'] ?? styles['circle'] ?? 0}') ?? 0;
    final bottomRadius =
        double.tryParse('${styles['bCircle'] ?? styles['circle'] ?? 0}') ?? 0;
    Widget picture(Map item, {required double itemHeight}) => ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(topRadius.clamp(0, 120).toDouble()),
        bottom: Radius.circular(bottomRadius.clamp(0, 120).toDouble()),
      ),
      child: InkWell(
        onTap: () => _openLayoutLink(
          context,
          _configuredLayoutUrl(item),
          app.isLoggedIn,
        ),
        child: _networkImage(
          '${item['img'] ?? item['url'] ?? ''}',
          width: double.infinity,
          height: itemHeight,
          fit: name == 'pictures' ? BoxFit.contain : BoxFit.cover,
        ),
      ),
    );
    return Padding(
      padding: padding,
      child: name == 'picLunbo'
          ? SourceImageCarousel(
              images: images,
              height: height,
              topRadius: topRadius,
              bottomRadius: bottomRadius,
              interval: int.tryParse('${styles['timeCs'] ?? 5}') ?? 5,
              duration: int.tryParse('${styles['duration'] ?? 500}') ?? 500,
              builder: (item) =>
                  picture(Map<String, dynamic>.from(item), itemHeight: height),
            )
          : Column(
              children: [
                for (final item in images)
                  Padding(
                    padding: EdgeInsets.only(
                      top: item == images.first
                          ? 0
                          : (double.tryParse('${styles['paddingTop'] ?? 8}') ??
                                8),
                    ),
                    child: picture(
                      Map<String, dynamic>.from(item),
                      itemHeight: height,
                    ),
                  ),
              ],
            ),
    );
  }
  if (name == 'margic') {
    final images = styles['imgList1'] is List
        ? (styles['imgList1'] as List).whereType<Map>().toList()
        : <Map>[];
    if (images.isEmpty) return const SizedBox.shrink();
    final type = int.tryParse('${styles['type'] ?? 1}') ?? 1;
    final gap = (double.tryParse('${styles['shifting'] ?? 4}') ?? 4)
        .clamp(0, 48)
        .toDouble();
    final width = MediaQuery.sizeOf(context).width;
    final scale = width / 750;
    final itemHeight =
        (double.tryParse(
              '${styles['height'] ?? (type == 2 || type == 3 ? 125 : 180)}',
            ) ??
            (type == 2 || type == 3 ? 125 : 180)) *
        2 *
        scale;
    final radius = (double.tryParse('${styles['circle'] ?? 0}') ?? 0) * scale;
    Widget tile(Map item, {required double height}) => ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        onTap: () => _openLayoutLink(
          context,
          _configuredLayoutUrl(item['url']),
          app.isLoggedIn,
        ),
        child: _networkImage(
          '${item['img'] ?? ''}',
          width: double.infinity,
          height: height,
          fit: BoxFit.cover,
        ),
      ),
    );
    if (type == 4 || type == 6) {
      final maxItems = type == 6 ? 4 : 3;
      final selected = images.take(maxItems).toList();
      if (selected.length < 2) return const SizedBox.shrink();
      final sideItems = selected.skip(1).toList();
      final totalHeight =
          sideItems.length * itemHeight + (sideItems.length - 1) * gap;
      return Padding(
        padding: padding,
        child: SizedBox(
          height: totalHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tile(selected.first, height: totalHeight)),
              SizedBox(width: gap),
              Expanded(
                child: Column(
                  children: [
                    for (var i = 0; i < sideItems.length; i++) ...[
                      if (i > 0) SizedBox(height: gap),
                      Expanded(child: tile(sideItems[i], height: itemHeight)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (type == 5) {
      final selected = images.take(3).toList();
      return Padding(
        padding: padding,
        child: Column(
          children: [
            tile(selected.first, height: itemHeight),
            if (selected.length > 1) SizedBox(height: gap),
            if (selected.length > 1)
              SizedBox(
                height: itemHeight,
                child: Row(
                  children: [
                    for (var i = 1; i < selected.length; i++) ...[
                      if (i > 1) SizedBox(width: gap),
                      Expanded(child: tile(selected[i], height: itemHeight)),
                    ],
                  ],
                ),
              ),
          ],
        ),
      );
    }
    if (type == 7) {
      if (images.length < 4) return const SizedBox.shrink();
      Widget row(int first, int second) => SizedBox(
        height: itemHeight,
        child: Row(
          children: [
            SizedBox(width: gap),
            Expanded(child: tile(images[first], height: itemHeight)),
            SizedBox(width: gap),
            Expanded(child: tile(images[second], height: itemHeight)),
            SizedBox(width: gap),
          ],
        ),
      );
      return Padding(
        padding: padding,
        child: Column(
          children: [
            row(0, 2),
            SizedBox(height: gap),
            row(1, 3),
          ],
        ),
      );
    }
    final count = type == 1
        ? 2
        : type == 2
        ? 3
        : type == 3
        ? 4
        : 2;
    final selected = images.take(count).toList();
    return Padding(
      padding: padding,
      child: Row(
        children: [
          for (var i = 0; i < selected.length; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(child: tile(selected[i], height: itemHeight)),
          ],
        ],
      ),
    );
  }
  if (name == 'videos') {
    final posters = styles['imgUrl'] is List
        ? (styles['imgUrl'] as List).whereType<Map>().toList()
        : <Map>[];
    final videoRows = styles['imgUrlVideo'] is List
        ? styles['imgUrlVideo'] as List
        : <dynamic>[];
    final poster = posters.isNotEmpty ? '${posters.first['img'] ?? ''}' : '';
    final url = videoRows.isNotEmpty && videoRows.first is Map
        ? '${videoRows.first['img'] ?? ''}'
        : '${styles['videoUrl'] ?? ''}';
    if (url.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: sourceVideo(
        url: url,
        poster: poster,
        height: (double.tryParse('${styles['height'] ?? 220}') ?? 220).clamp(
          100,
          600,
        ),
        autoplay: '${styles['videoAutoplay'] ?? ''}' == '1',
        loop: '${styles['videoLoop'] ?? ''}' == '1',
      ),
    );
  }
  if (name == 'notice') {
    final notices = app.layout['notice'] is List
        ? app.layout['notice'] as List
        : <dynamic>[];
    if (notices.isEmpty) return const SizedBox.shrink();
    final notice = notices.first is Map
        ? Map<String, dynamic>.from(notices.first)
        : <String, dynamic>{};
    return Padding(
      padding: padding,
      child: Card(
        color: _parseColor(styles['colorBg']?.toString()),
        child: ListTile(
          leading: const Icon(Icons.campaign_outlined),
          title: Text(
            '${notice['title'] ?? ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _parseColor(styles['colorWord']?.toString()),
            ),
          ),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => InfoContentPage(
                contentKey: 'notice',
                title: '${notice['title'] ?? ''}',
                content: notice['contents'],
              ),
            ),
          ),
        ),
      ),
    );
  }
  if (name == 'hot') {
    final image = '${styles['img'] ?? ''}';
    final zones = styles['divStyles'] is List
        ? styles['divStyles'] as List
        : <dynamic>[];
    return Padding(
      padding: padding,
      child: Stack(
        children: [
          _networkImage(image, width: double.infinity),
          for (final raw in zones)
            if (raw is Map)
              Positioned(
                left: (double.tryParse('${raw['sX'] ?? 0}') ?? 0) / 2,
                top: (double.tryParse('${raw['sY'] ?? 0}') ?? 0) / 2,
                width: (double.tryParse('${raw['width'] ?? 0}') ?? 0) / 2,
                height: (double.tryParse('${raw['height'] ?? 0}') ?? 0) / 2,
                child: InkWell(
                  onTap: () => _openLayoutLink(
                    context,
                    _configuredLayoutUrl(raw['url']),
                    app.isLoggedIn,
                  ),
                ),
              ),
        ],
      ),
    );
  }
  if (name == 'setPoint') {
    return Padding(
      padding: padding,
      child: FutureBuilder<Map<String, dynamic>>(
        future: app.currentCollectActivity(),
        builder: (context, snapshot) {
          final activity = snapshot.data ?? {};
          if (activity.isEmpty) return const SizedBox.shrink();
          final total = int.tryParse('${activity['num'] ?? 0}') ?? 0;
          final userData = activity['userData'] is Map
              ? Map<String, dynamic>.from(activity['userData'])
              : <String, dynamic>{};
          final owned = int.tryParse('${userData['point'] ?? 0}') ?? 0;
          final progress = total <= 0 ? 0.0 : (owned / total).clamp(0.0, 1.0);
          final pointIcon = activity['jdICon'] is Map
              ? '${activity['jdICon']['img'] ?? ''}'
              : '';
          return Card(
            color: color,
            child: InkWell(
              onTap: () =>
                  _openMineItem(context, 'collectPoints', app.isLoggedIn),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      styles['titWord']?.toString() ??
                          language.text('collectPoints'),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize:
                            double.tryParse('${styles['titFontSize'] ?? 16}') ??
                            16,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (var i = 0; i < total.clamp(0, 12); i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 5),
                            child: pointIcon.isEmpty
                                ? Icon(
                                    i < owned
                                        ? Icons.local_cafe
                                        : Icons.circle_outlined,
                                    color: i < owned
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.black26,
                                    size: 22,
                                  )
                                : _networkImage(
                                    pointIcon,
                                    width: 22,
                                    height: 22,
                                  ),
                          ),
                        const Spacer(),
                        Text('$owned/$total'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: progress),
                    const SizedBox(height: 6),
                    Text(
                      language.text(
                        'collectProgress',
                        args: {
                          'owned': '$owned',
                          'total': '$total',
                          'unit':
                              activity['numName']?.toString() ??
                              language.text('collectPointUnit'),
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
  if (name == 'rollPackage') {
    return Padding(
      padding: padding,
      child: FutureBuilder<Map<String, dynamic>>(
        future: app.api.get(
          'couponPack',
          query: {'page': 1, 'size': 10, 'storeId': app.storeId},
        ),
        builder: (context, snapshot) {
          final packs = snapshot.data == null
              ? <dynamic>[]
              : _pageList(snapshot.data!);
          if (packs.isEmpty) return const SizedBox.shrink();
          return Card(
            color: color,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Text(
                    styles['titWord']?.toString() ??
                        language.text('couponPack'),
                    style: TextStyle(
                      fontSize:
                          double.tryParse('${styles['titFontSize'] ?? 16}') ??
                          16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Row(
                    children: [
                      for (final raw in packs)
                        if (raw is Map)
                          Container(
                            width: 210,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xfffff7e9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ListTile(
                              title: Text(
                                '¥${raw['price'] ?? 0}',
                                style: const TextStyle(
                                  color: Color(0xfff53c2a),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                '${raw['name'] ?? ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: FilledButton(
                                onPressed: () => _openLayoutLink(
                                  context,
                                  'rollpackage/rolldl?id=${raw['id']}',
                                  app.isLoggedIn,
                                ),
                                child: Text(language.text('buyNow')),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
  if (name == 'userInfo' || name == 'user-info' || name == 'user') {
    return Padding(
      padding: padding,
      child: Card(
        color: color,
        child: ListTile(
          onTap: () => _openMineItem(context, 'profile', app.isLoggedIn),
          leading: CircleAvatar(
            backgroundImage: app.user['avatar']?.toString().isNotEmpty == true
                ? NetworkImage(app.user['avatar'].toString())
                : null,
            child: app.user['avatar']?.toString().isNotEmpty == true
                ? null
                : const Icon(Icons.person),
          ),
          title: Text(
            app.user['nickname']?.toString() ?? language.text('profile'),
          ),
          subtitle: Text(
            app.user['mobile']?.toString() ??
                language.text('loginToViewAccount'),
          ),
          trailing: const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
  if (name == 'titles') {
    final first = styles['upLoad1'] is Map
        ? Map<String, dynamic>.from(styles['upLoad1'])
        : <String, dynamic>{};
    final second = styles['upLoad2'] is Map
        ? Map<String, dynamic>.from(styles['upLoad2'])
        : <String, dynamic>{};
    final firstText =
        '${first['text'] ?? styles['titWord'] ?? styles['title'] ?? ''}';
    final secondText = '${second['text'] ?? ''}';
    if (firstText.isEmpty && secondText.isEmpty) return const SizedBox.shrink();
    final width = MediaQuery.sizeOf(context).width;
    final scale = width.clamp(0, 750) / 750;
    final topRadius = double.tryParse('${styles['tCircle'] ?? 0}') ?? 0;
    final bottomRadius = double.tryParse('${styles['bCircle'] ?? 0}') ?? 0;
    void openConfigured(dynamic target) {
      final url = _configuredLayoutUrl(target);
      if (url.isNotEmpty) _openLayoutLink(context, url, app.isLoggedIn);
    }

    return Padding(
      padding: padding,
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(topRadius),
          bottom: Radius.circular(bottomRadius),
        ),
        child: Container(
          color: color ?? Colors.transparent,
          padding: EdgeInsets.symmetric(
            horizontal: 20 * scale,
            vertical: 15 * scale,
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => openConfigured(first),
                  child: Row(
                    mainAxisAlignment: styles['wordStatus'] == 'center'
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    children: [
                      if ('${first['img'] ?? ''}'.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4 * scale),
                          child: _networkImage(
                            '${first['img']}',
                            width: 48 * scale,
                            height: 48 * scale,
                          ),
                        ),
                        SizedBox(width: 10 * scale),
                      ],
                      Flexible(
                        child: Text(
                          firstText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color:
                                _parseColor(first['colorWord']?.toString()) ??
                                Colors.black87,
                            fontSize: 32 * scale,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (secondText.isNotEmpty || '${second['img'] ?? ''}'.isNotEmpty)
                InkWell(
                  onTap: () => openConfigured(second),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (secondText.isNotEmpty)
                        Text(
                          secondText,
                          style: TextStyle(
                            color:
                                _parseColor(second['colorWord']?.toString()) ??
                                Colors.black54,
                            fontSize: 24 * scale,
                          ),
                        ),
                      if ('${second['img'] ?? ''}'.isNotEmpty) ...[
                        SizedBox(width: 10 * scale),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4 * scale),
                          child: _networkImage(
                            '${second['img']}',
                            width: 48 * scale,
                            height: 48 * scale,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
  if (name == 'myVip') {
    final user = app.user;
    final loggedIn = app.isLoggedIn;
    final vip = user['vipCard'] is Map
        ? Map<String, dynamic>.from(user['vipCard'])
        : <String, dynamic>{};
    final account = user['account'] is Map
        ? Map<String, dynamic>.from(user['account'])
        : <String, dynamic>{};
    final imgList = styles['imgList'] is Map
        ? Map<String, dynamic>.from(styles['imgList'])
        : <String, dynamic>{};
    final cover = imgList.isNotEmpty ? '${imgList['img'] ?? ''}' : '';
    final type = '${styles['type'] ?? 1}';
    final scale = MediaQuery.sizeOf(context).width.clamp(0, 750) / 750;
    final nextVip = user['nextVip'] is Map
        ? Map<String, dynamic>.from(user['nextVip'])
        : <String, dynamic>{};
    final targetExp = double.tryParse('${nextVip['exp'] ?? ''}') ?? 0;
    final currentExp =
        double.tryParse('${account['exp'] ?? user['exp'] ?? 0}') ?? 0;
    final expProgress = targetExp <= 0
        ? 0.0
        : (currentExp / targetExp).clamp(0.0, 1.0).toDouble();
    final vipName = '${vip['name'] ?? language.text('memberCenter')}';
    final expWord = '${styles['expWord'] ?? language.text('growthValue')}';
    final birthdaySwitch =
        styles['birthdayGift'] is Map &&
        styles['birthdayGift']['perfect'] is Map &&
        '${styles['birthdayGift']['perfect']['switch'] ?? 0}' == '1';
    final birthdayMissing =
        birthdaySwitch && '${user['birthday'] ?? ''}'.isEmpty;

    Widget progress(Color foreground, Color background) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (loggedIn &&
            nextVip.isNotEmpty &&
            '${nextVip['level'] ?? ''}'.isNotEmpty)
          Text(
            '${nextVip['level'] == 10 ? nextVip['name'] ?? '' : language.text('vipProgressNext', args: {'exp': '${nextVip['exp'] ?? ''}', 'unit': expWord, 'name': '${nextVip['name'] ?? ''}'})}  ${currentExp.toStringAsFixed(0)}/${targetExp.toStringAsFixed(0)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: foreground.withValues(alpha: .8),
              fontSize: 11 * scale,
            ),
          ),
        if (loggedIn &&
            nextVip.isNotEmpty &&
            '${nextVip['level'] ?? ''}'.isNotEmpty) ...[
          SizedBox(height: 7 * scale),
          ClipRRect(
            borderRadius: BorderRadius.circular(8 * scale),
            child: LinearProgressIndicator(
              value: expProgress,
              minHeight: 5 * scale,
              backgroundColor: background,
              color: foreground,
            ),
          ),
        ],
      ],
    );

    final avatar =
        '${user['avatar'] ?? user['applylogo'] ?? user['headimg'] ?? ''}';
    final profileButton = birthdayMissing
        ? TextButton(
            onPressed: () => _openMineItem(context, 'profile', true),
            child: Text(language.text('completeProfile')),
          )
        : null;
    final qrButton =
        loggedIn &&
            '${user['mobile'] ?? ''}'.isNotEmpty &&
            '${styles['vipCode'] ?? 0}' == '1'
        ? IconButton(
            tooltip: language.text('memberCode'),
            icon: const Icon(Icons.qr_code_2),
            color: type == '1' ? Colors.white : null,
            onPressed: () => _openMineItem(context, 'memberCode', true),
          )
        : null;

    Widget memberHeader() {
      final height = 420 * scale;
      final headerContent = Padding(
        padding: EdgeInsets.fromLTRB(
          24 * scale,
          130 * scale,
          18 * scale,
          18 * scale,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            InkWell(
              onTap: () => _openMineItem(context, 'profile', loggedIn),
              child: ClipOval(
                child: avatar.isEmpty
                    ? Container(
                        width: 55 * scale,
                        height: 55 * scale,
                        color: Colors.white24,
                        child: Icon(
                          Icons.person,
                          color: Colors.white,
                          size: 34 * scale,
                        ),
                      )
                    : _networkImage(
                        avatar,
                        width: 55 * scale,
                        height: 55 * scale,
                      ),
              ),
            ),
            SizedBox(width: 14 * scale),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loggedIn
                        ? '${user['nickname'] ?? language.text('profile')}'
                        : language.text('becomeMember'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17 * scale,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 8 * scale),
                  if (loggedIn)
                    InkWell(
                      onTap: () =>
                          _openMineItem(context, 'memberBenefits', true),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 9 * scale,
                          vertical: 3 * scale,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(20 * scale),
                        ),
                        child: Text(
                          vipName,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11 * scale,
                          ),
                        ),
                      ),
                    )
                  else
                    Text(
                      language.text('memberBenefits'),
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12 * scale,
                      ),
                    ),
                  SizedBox(height: 14 * scale),
                  progress(Colors.white, Colors.white30),
                  if (profileButton != null) profileButton,
                ],
              ),
            ),
            if (qrButton != null) qrButton,
            if (!loggedIn ||
                (loggedIn &&
                    '${user['mobile'] ?? ''}'.isEmpty &&
                    qrButton == null))
              TextButton(
                onPressed: () => _openMineItem(context, 'login', false),
                child: Text(
                  language.text('login'),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
          ],
        ),
      );
      return Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color:
              _parseColor(styles['colorBg']?.toString()) ??
              const Color(0xff8c603d),
          image: cover.isEmpty
              ? null
              : DecorationImage(image: NetworkImage(cover), fit: BoxFit.cover),
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(
              (double.tryParse('${styles['tCircle'] ?? 0}') ?? 0) * scale,
            ),
          ),
        ),
        child: type == '1' ? headerContent : null,
      );
    }

    Widget typeTwoProfile() => Container(
      margin: EdgeInsets.only(top: -38 * scale),
      padding: EdgeInsets.fromLTRB(
        18 * scale,
        18 * scale,
        12 * scale,
        14 * scale,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10 * scale),
      ),
      child: Row(
        children: [
          ClipOval(
            child: avatar.isEmpty
                ? Container(
                    width: 58 * scale,
                    height: 58 * scale,
                    color: Colors.black12,
                    child: Icon(Icons.person, size: 32 * scale),
                  )
                : _networkImage(avatar, width: 58 * scale, height: 58 * scale),
          ),
          SizedBox(width: 12 * scale),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loggedIn
                      ? '${user['nickname'] ?? language.text('profile')}'
                      : language.text('becomeMember'),
                  style: TextStyle(
                    fontSize: 15 * scale,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 5 * scale),
                InkWell(
                  onTap: () =>
                      _openMineItem(context, 'memberBenefits', loggedIn),
                  child: Text(
                    vipName,
                    style: TextStyle(
                      fontSize: 11 * scale,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                SizedBox(height: 9 * scale),
                progress(Colors.black54, Colors.black12),
                if (profileButton != null) profileButton,
              ],
            ),
          ),
          if (qrButton != null) qrButton,
          if (!loggedIn)
            TextButton(
              onPressed: () => _openMineItem(context, 'login', false),
              child: Text(language.text('login')),
            ),
        ],
      ),
    );

    final sourcePropertyEntries = styles['proList'] is List
        ? styles['proList'] as List
        : const [];
    final propertyEntries = sourcePropertyEntries
        .whereType<Map>()
        .where((e) => '${e['open'] ?? 0}' == '1')
        .toList();
    final orderEntries = styles['orderList'] is List
        ? (styles['orderList'] as List)
              .whereType<Map>()
              .where((e) => '${e['open'] ?? 0}' == '1')
              .toList()
        : <Map>[];
    final visibleOrderEntries = orderEntries;
    Widget configuredItems(
      String heading,
      List<Map> entries, {
      required bool properties,
      int columns = 4,
    }) {
      if (entries.isEmpty) return const SizedBox.shrink();
      return Container(
        margin: EdgeInsets.only(top: 10 * scale),
        padding: EdgeInsets.fromLTRB(
          14 * scale,
          14 * scale,
          14 * scale,
          10 * scale,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10 * scale),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              heading,
              style: TextStyle(
                fontSize: 15 * scale,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 14 * scale),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: entries.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: properties ? 3 : columns,
                mainAxisExtent: 68 * scale,
              ),
              itemBuilder: (context, index) {
                final item = Map<String, dynamic>.from(entries[index]);
                final label = '${item['leftWord'] ?? ''}';
                final key = '${item['name'] ?? ''}';
                final amount = !loggedIn
                    ? '--'
                    : key == '积分'
                    ? account['integral'] ?? user['integral'] ?? 0
                    : key == '优惠券'
                    ? user['coupons'] ?? user['couponCount'] ?? 0
                    : key == '余额'
                    ? account['balance'] ?? user['balance'] ?? '0.00'
                    : '';
                final image = '${item['img'] ?? ''}';
                final iconName = '${item['icon'] ?? ''}';
                final icon = iconName.contains('integral')
                    ? Icons.stars_outlined
                    : iconName.contains('coupon')
                    ? Icons.confirmation_number_outlined
                    : iconName.contains('balance')
                    ? Icons.account_balance_wallet_outlined
                    : Icons.receipt_long_outlined;
                return InkWell(
                  onTap: () {
                    if (properties) {
                      final route = key == '积分'
                          ? 'points'
                          : key == '优惠券'
                          ? 'coupons'
                          : key == '余额'
                          ? 'balance'
                          : _layoutRouteKey('${item['url'] ?? ''}');
                      _openMineItem(context, route, loggedIn);
                    } else {
                      final url = _configuredLayoutUrl(item['url']);
                      if (url.isNotEmpty) {
                        _openLayoutLink(context, url, loggedIn);
                      } else if ('${(item['url'] is Map ? item['url']['name'] : '') is Map ? (item['url']['name'] as Map)['id'] ?? '' : ''}' ==
                          'contactCustomer') {
                        final basic = app.config['basicSetting'] is Map
                            ? Map<String, dynamic>.from(
                                app.config['basicSetting'],
                              )
                            : <String, dynamic>{};
                        final contact =
                            '${basic['phone'] ?? basic['mobile'] ?? ''}';
                        if (contact.isNotEmpty) openExternalUrl('tel:$contact');
                      }
                    }
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (image.isNotEmpty)
                        _networkImage(
                          image,
                          width: 26 * scale,
                          height: 26 * scale,
                        )
                      else
                        Icon(
                          icon,
                          size: 23 * scale,
                          color:
                              _parseColor(item['color']?.toString()) ??
                              const Color(0xffa67b55),
                        ),
                      SizedBox(height: 5 * scale),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11 * scale,
                          color:
                              _parseColor(item['leftColor']?.toString()) ??
                              Colors.black87,
                        ),
                      ),
                      if (properties)
                        Text(
                          '$amount',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10 * scale,
                            color: Colors.redAccent,
                          ),
                        ),
                      if (properties)
                        Text(
                          language.text(
                            'unusedUnit',
                            args: {'unit': '${item['unit'] ?? ''}'},
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9 * scale,
                            color: Colors.black45,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: padding,
      child: Column(
        children: [
          memberHeader(),
          if (type == '2') typeTwoProfile(),
          if ('${styles['myPro'] ?? 0}' == '1')
            configuredItems(
              language.text('myAssets'),
              propertyEntries,
              properties: true,
            ),
          if ('${styles['myOrder'] ?? 0}' == '1')
            configuredItems(
              language.text('myOrders'),
              visibleOrderEntries,
              properties: false,
              columns: 4,
            ),
        ],
      ),
    );
  }
  if (name == 'myBalance' || name == 'balance' || name == 'integral') {
    final isPoints = name == 'integral';
    final account = app.user['account'] is Map
        ? Map<String, dynamic>.from(app.user['account'])
        : <String, dynamic>{};
    final title =
        styles['balWord']?.toString() ??
        language.text(isPoints ? 'points' : 'balance');
    final amount = isPoints
        ? account['integral'] ?? app.user['integral'] ?? 0
        : account['balance'] ?? app.user['balance'] ?? '0.00';
    final compact = '${styles['type'] ?? 1}' == '2';
    final iconSetting = styles['imgList'] is Map
        ? Map<String, dynamic>.from(styles['imgList'])
        : <String, dynamic>{};
    final showIcon = '${styles['iconOpen'] ?? 0}' == '1';
    final wordColor1 =
        _parseColor(styles['wordColor1']?.toString()) ?? Colors.black87;
    final wordColor2 =
        _parseColor(styles['wordColor2']?.toString()) ?? Colors.black87;
    final buttonColor =
        _parseColor(styles['btnColor']?.toString()) ?? Colors.white;
    final buttonBackground =
        _parseColor(styles['btnColorBg']?.toString()) ??
        Theme.of(context).colorScheme.primary;
    final topRadius = double.tryParse('${styles['tCircle'] ?? 0}') ?? 0;
    final bottomRadius = double.tryParse('${styles['bCircle'] ?? 0}') ?? 0;
    void openBalance() =>
        _openMineItem(context, isPoints ? 'points' : 'balance', app.isLoggedIn);
    return Padding(
      padding: padding,
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(topRadius),
          bottom: Radius.circular(bottomRadius),
        ),
        child: Container(
          color: color ?? Colors.white,
          child: Column(
            children: [
              SizedBox(
                height: 50,
                child: InkWell(
                  onTap: openBalance,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        if (showIcon) ...[
                          if ('${iconSetting['img'] ?? ''}'.isNotEmpty)
                            _networkImage(
                              '${iconSetting['img']}',
                              width: 14,
                              height: 14,
                            )
                          else
                            Icon(
                              isPoints
                                  ? Icons.stars_outlined
                                  : Icons.account_balance_wallet_outlined,
                              size: 18,
                              color: Colors.black45,
                            ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              color: wordColor1,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (compact && app.isLoggedIn)
                          Text(
                            isPoints ? '$amount' : '¥$amount',
                            style: TextStyle(color: wordColor2, fontSize: 13),
                          ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.chevron_right,
                          size: 19,
                          color: Colors.black45,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!compact)
                SizedBox(
                  height: 60,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: openBalance,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: RichText(
                                text: TextSpan(
                                  style: TextStyle(
                                    color: wordColor2,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 25,
                                  ),
                                  children: [
                                    const TextSpan(
                                      text: '¥',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                    TextSpan(
                                      text: app.isLoggedIn ? '$amount' : '--',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: buttonBackground,
                            foregroundColor: buttonColor,
                            minimumSize: const Size(90, 32),
                            maximumSize: const Size(90, 32),
                            padding: EdgeInsets.zero,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () {
                            if (!app.isLoggedIn) {
                              _openMineItem(context, 'profile', false);
                              return;
                            }
                            final url = _configuredLayoutUrl(styles['urlLink']);
                            if (url.isNotEmpty) {
                              _openLayoutLink(context, url, app.isLoggedIn);
                            } else {
                              openBalance();
                            }
                          },
                          child: Text(
                            styles['btnWord']?.toString() ??
                                language.text('rechargeNow'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
  if (name == 'myAbility') {
    final items = styles['imgUrl'] is List
        ? styles['imgUrl'] as List
        : <dynamic>[];
    final account = app.user['account'] is Map
        ? Map<String, dynamic>.from(app.user['account'])
        : <String, dynamic>{};
    final screenWidth = MediaQuery.sizeOf(context).width;
    final scale = screenWidth / 750;
    final gap = 20 * scale;
    final itemWidth = ((screenWidth - padding.horizontal - gap) / 2)
        .clamp(0, screenWidth)
        .toDouble();
    final topRadius = double.tryParse('${styles['tCircle'] ?? 20}') ?? 20;
    final bottomRadius = double.tryParse('${styles['bCircle'] ?? 20}') ?? 20;
    return Padding(
      padding: padding,
      child: Wrap(
        spacing: 0,
        runSpacing: 0,
        children: [
          for (var index = 0; index < items.length; index++)
            Builder(
              builder: (context) {
                final raw = items[index];
                final item = raw is Map
                    ? Map<String, dynamic>.from(raw)
                    : <String, dynamic>{};
                final value = '${item['value'] ?? ''}';
                final key = value == 'jf'
                    ? 'points'
                    : value == 'yhq'
                    ? 'coupons'
                    : value == 'ye'
                    ? 'balance'
                    : value == 'lpk'
                    ? 'giftCard'
                    : 'memberCenter';
                final targetUrl = _configuredLayoutUrl(item['url']);
                final target = targetUrl.isNotEmpty
                    ? targetUrl
                    : value == 'jf'
                    ? 'pages/my/integral/my-integral'
                    : value == 'yhq'
                    ? 'pages/other/coupon/couponList'
                    : value == 'ye'
                    ? 'pages/other/recharge/index'
                    : value == 'lpk'
                    ? 'pages/other/giftCard/cardList'
                    : '';
                final amount = value == 'jf'
                    ? account['integral'] ?? app.user['integral'] ?? '--'
                    : value == 'yhq'
                    ? app.user['coupons'] ?? '--'
                    : value == 'ye'
                    ? account['balance'] ?? app.user['balance'] ?? '--'
                    : value == 'lpk'
                    ? '0'
                    : '';
                final amountText = app.isLoggedIn ? '$amount' : '--';
                final labelColor =
                    _parseColor(item['leftColor']?.toString()) ??
                    Colors.black87;
                return SizedBox(
                  width: itemWidth,
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: index.isOdd ? 0 : gap,
                      bottom: gap,
                    ),
                    child: InkWell(
                      onTap: () {
                        if (!app.isLoggedIn) {
                          _openMineItem(context, 'profile', false);
                        } else if (target.isNotEmpty) {
                          _openLayoutLink(context, target, app.isLoggedIn);
                        }
                      },
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(topRadius),
                        topRight: Radius.circular(topRadius),
                        bottomLeft: Radius.circular(bottomRadius),
                        bottomRight: Radius.circular(bottomRadius),
                      ),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20 * scale,
                          vertical: 40 * scale,
                        ),
                        decoration: BoxDecoration(
                          color:
                              _parseColor(styles['colorBg']?.toString()) ??
                              Colors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(topRadius),
                            topRight: Radius.circular(topRadius),
                            bottomLeft: Radius.circular(bottomRadius),
                            bottomRight: Radius.circular(bottomRadius),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Text(
                                    amountText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 50 * scale,
                                    ),
                                  ),
                                ),
                                if ('${item['unit'] ?? ''}'.isNotEmpty)
                                  Text('${item['unit']}'),
                              ],
                            ),
                            SizedBox(height: 20 * scale),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item['leftWord']?.toString() ??
                                        language.text(key),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: labelColor,
                                      fontSize: 24 * scale,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right,
                                  size: 18,
                                  color: Colors.black38,
                                ),
                                if (index == 0 &&
                                    '${item['rightWord'] ?? ''}'.isNotEmpty)
                                  Container(
                                    margin: EdgeInsets.only(left: 4 * scale),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 8 * scale,
                                      vertical: 4 * scale,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                      borderRadius: BorderRadius.circular(
                                        20 * scale,
                                      ),
                                    ),
                                    child: Text(
                                      '${item['rightWord']}',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 22 * scale,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
  if (name == 'listNav') {
    final items = styles['imgUrl'] is List
        ? styles['imgUrl'] as List
        : <dynamic>[];
    return Padding(
      padding: padding,
      child: Card(
        color: color,
        child: Column(
          children: [
            if (styles['titShow'] == 1)
              ListTile(title: Text(styles['titWord']?.toString() ?? '')),
            for (final raw in items)
              Builder(
                builder: (context) {
                  final item = raw is Map
                      ? Map<String, dynamic>.from(raw)
                      : <String, dynamic>{};
                  final title = item['leftWord']?.toString() ?? '';
                  return ListTile(
                    title: Text(title),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      final route = _configuredLayoutUrl(item['url']);
                      final key = _layoutRouteKey(route);
                      if (key.isNotEmpty) {
                        _openSourceRoute(
                          context,
                          key,
                          id: _routeId(route),
                          partyAid: _routeQuery(route, 'partyAid'),
                          title: _routeQuery(route, 't'),
                          mode:
                              _routeQuery(route, 'src') ??
                              _routeQuery(route, 'p') ??
                              _routeQuery(route, 'info') ??
                              _routeQuery(route, 'page') ??
                              _routeQuery(route, 'type'),
                          storeId: _routeQuery(route, 'storeId'),
                          tableId: _routeQuery(route, 'tableId'),
                          diningType: _routeQuery(route, 'diningType'),
                          initialTab: _routeQuery(route, 'idx'),
                          initialNote: _routeQuery(route, 'note'),
                          notePlaceholder: _routeQuery(route, 'bz'),
                          reservationSelection: _routeReservationSelection(
                            route,
                          ),
                        );
                      } else {
                        _openLayoutLink(context, route, app.isLoggedIn);
                      }
                    },
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
  if (name == 'btn') {
    final groups = styles['btnList'] is List
        ? styles['btnList'] as List
        : <dynamic>[];
    final items = groups
        .expand((group) => group is List ? group : <dynamic>[])
        .toList();
    return Padding(
      padding: padding,
      child: Card(
        color: color,
        child: Wrap(
          alignment: WrapAlignment.spaceAround,
          children: [
            for (final raw in items)
              Builder(
                builder: (context) {
                  final item = raw is Map
                      ? Map<String, dynamic>.from(raw)
                      : <String, dynamic>{};
                  return SizedBox(
                    width: 90,
                    child: InkWell(
                      onTap: () {
                        final route = _configuredLayoutUrl(item['url']);
                        final key = _layoutRouteKey(route);
                        if (key.isNotEmpty) {
                          _openSourceRoute(
                            context,
                            key,
                            id: _routeId(route),
                            partyAid: _routeQuery(route, 'partyAid'),
                            title: _routeQuery(route, 't'),
                            mode:
                                _routeQuery(route, 'src') ??
                                _routeQuery(route, 'p') ??
                                _routeQuery(route, 'info') ??
                                _routeQuery(route, 'page') ??
                                _routeQuery(route, 'type'),
                            storeId: _routeQuery(route, 'storeId'),
                            tableId: _routeQuery(route, 'tableId'),
                            diningType: _routeQuery(route, 'diningType'),
                            initialTab: _routeQuery(route, 'idx'),
                            initialNote: _routeQuery(route, 'note'),
                            notePlaceholder: _routeQuery(route, 'bz'),
                            reservationSelection: _routeReservationSelection(
                              route,
                            ),
                          );
                        } else {
                          _openLayoutLink(context, route, app.isLoggedIn);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          children: [
                            if ('${item['img'] ?? ''}'.isNotEmpty)
                              _networkImage(
                                '${item['img']}',
                                width: 34,
                                height: 34,
                              ),
                            const SizedBox(height: 6),
                            Text(
                              item['word']?.toString() ?? '',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
  final title = styles['title'] ?? styles['titWord'] ?? styles['name'] ?? '';
  final content = styles['content'] ?? styles['text'] ?? styles['notice'] ?? '';
  final rawImages = styles['imgUrl'] ?? styles['imgList'] ?? styles['list'];
  final images = rawImages is List ? rawImages : <dynamic>[];
  if ('$title'.isNotEmpty || '$content'.isNotEmpty || images.isNotEmpty) {
    return Padding(
      padding: padding,
      child: Card(
        color: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if ('$title'.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Text(
                  '$title',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            if ('$content'.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('$content'),
              ),
            if (images.isNotEmpty)
              SizedBox(
                height: 120,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final raw in images)
                      Builder(
                        builder: (context) {
                          final item = raw is Map
                              ? Map<String, dynamic>.from(raw)
                              : <String, dynamic>{'img': raw};
                          final image =
                              '${item['img'] ?? item['url'] ?? item['image'] ?? ''}';
                          return Padding(
                            padding: const EdgeInsets.all(4),
                            child: image.isEmpty
                                ? const SizedBox.shrink()
                                : ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: _networkImage(
                                      image,
                                      width: 180,
                                      height: 112,
                                    ),
                                  ),
                          );
                        },
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
  return const SizedBox.shrink();
}

void _openLayoutLink(BuildContext context, String url, bool loggedIn) {
  final lower = url.toLowerCase();
  if (url == 'officialLink') {
    final app = AppScope.of(context).app;
    final basic = app.config['basicSetting'] is Map
        ? Map<String, dynamic>.from(app.config['basicSetting'])
        : <String, dynamic>{};
    final source = basic['officialLink'];
    final link = source is Map
        ? '${source['url'] ?? source['src'] ?? ''}'
        : '$source';
    final uri = Uri.tryParse(link);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ExternalWebPage(url: link)),
      );
    }
    return;
  }
  if (url.startsWith('tel:')) {
    openExternalUrl(url);
    return;
  }
  if (url.startsWith('/') || url.startsWith('pages/')) {
    final sourceKey = _layoutRouteKey(url);
    if (sourceKey.isNotEmpty) {
      _openSourceRoute(
        context,
        sourceKey,
        id: _routeId(url),
        partyAid: _routeQuery(url, 'partyAid'),
        title: _routeQuery(url, 't'),
        mode:
            _routeQuery(url, 'src') ??
            _routeQuery(url, 'p') ??
            _routeQuery(url, 'info') ??
            _routeQuery(url, 'page') ??
            _routeQuery(url, 'type'),
        storeId: _routeQuery(url, 'storeId'),
        tableId: _routeQuery(url, 'tableId'),
        diningType: _routeQuery(url, 'diningType'),
        initialTab: _routeQuery(url, 'idx'),
        initialNote: _routeQuery(url, 'note'),
        notePlaceholder: _routeQuery(url, 'bz'),
        reservationSelection: _routeReservationSelection(url),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppScope.of(context).language.text('sourceRouteUnavailable'),
          ),
        ),
      );
    }
    return;
  }
  if (url == 'scanOrder') {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScanOrderPage()),
    );
    return;
  }
  if (url == 'sourceUnavailable' || url == 'miniProgramUnavailable') {
    final l = AppScope.of(context).language;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l.text('sourceRouteUnavailable'))));
    return;
  }
  final sourceKey = _layoutRouteKey(url);
  final parsed = Uri.tryParse(url);
  if (sourceKey == 'personalPayment') {
    _openSourceRoute(context, sourceKey);
    return;
  }
  if (sourceKey == 'webView') {
    _openSourceRoute(
      context,
      sourceKey,
      id: _routeId(url),
      title: _routeQuery(url, 't'),
      mode: _routeQuery(url, 'src') ?? _routeQuery(url, 'p'),
    );
    return;
  }
  if ((parsed?.scheme == 'https' || parsed?.scheme == 'http') &&
      sourceKey.isEmpty) {
    openExternalUrl(url);
    return;
  }
  if (sourceKey.isNotEmpty) {
    if (sourceKey == 'rootHome' ||
        sourceKey == 'rootOrders' ||
        sourceKey == 'rootMine') {
      _openSourceRoute(context, sourceKey);
      return;
    }
    _openSourceRoute(
      context,
      sourceKey,
      id: sourceKey == 'pointsMallCheckout'
          ? _routeGoodsId(url)
          : _routeId(url),
      partyAid: _routeQuery(url, 'partyAid'),
      title: _routeQuery(url, 't'),
      mode:
          _routeQuery(url, 'src') ??
          _routeQuery(url, 'p') ??
          _routeQuery(url, 'info') ??
          _routeQuery(url, 'page') ??
          _routeQuery(url, 'type'),
      storeId: _routeQuery(url, 'storeId'),
      tableId: _routeQuery(url, 'tableId'),
      diningType: _routeQuery(url, 'diningType'),
      initialTab: _routeQuery(url, 'idx'),
      initialNote: _routeQuery(url, 'note'),
      notePlaceholder: _routeQuery(url, 'bz'),
      reservationSelection: _routeReservationSelection(url),
    );
    return;
  }
  final key = lower.contains('rollpackage/rolldl')
      ? 'couponPackDetail'
      : lower.contains('coupon/coupondl') ||
            (lower.contains('couponcenter') && lower.contains('id='))
      ? 'couponActivityDetail'
      : lower.contains('coupon/centercp')
      ? 'couponCenter'
      : lower.contains('coupon/center')
      ? 'couponActivities'
      : lower.contains('couponcenter')
      ? 'couponCenter'
      : lower.contains('coupon/dhm') || lower.contains('exchange')
      ? 'couponRedeemCode'
      : lower.contains('coupon/couponlist') || lower.contains('mycoupon')
      ? 'coupons'
      : lower.contains('recharge/index')
      ? 'recharge'
      : lower.contains('recharge/yemx')
      ? 'balance'
      : lower.contains('distribution/txmx')
      ? 'withdrawalRecords'
      : lower.contains('distribution/tx')
      ? 'applyWithdrawal'
      : lower.contains('wifi')
      ? 'storeWifi'
      : lower.contains('payvip') && lower.contains('gmls')
      ? 'equityCardHistory'
      : lower.contains('payvip') && lower.contains('ckxq')
      ? 'equityCardOrderDetail'
      : lower.contains('payvip') && lower.contains('cardxq')
      ? 'equityCardDetail'
      : lower.contains('address')
      ? 'addressManagement'
      : lower.contains('mr-code') ||
            lower.contains('vipcode') ||
            lower.contains('membercode')
      ? 'memberCode'
      : lower.contains('myorder')
      ? 'orders'
      : lower.contains('helpcenter') || lower.contains('bzzx')
      ? 'helpCenter'
      : lower.contains('aboutus') || lower.contains('gywm')
      ? 'aboutUs'
      : lower.contains('conceal') || lower.contains('agreement')
      ? 'userAgreement'
      : lower.contains('giftcard') || lower.contains('cardlist')
      ? 'giftCard'
      : lower.contains('oldwithnew') ||
            lower.contains('invitation') ||
            lower.contains('yqyl')
      ? 'invitation'
      : lower.contains('fxdd') || lower.contains('partner/order')
      ? 'partnerOrders'
      : lower.contains('wdfs') || lower.contains('partner/downline')
      ? 'partnerTeam'
      : lower.contains('txmx') || lower.contains('withdrawal')
      ? 'withdrawalRecords'
      : lower.contains('syxq')
      ? 'commission'
      : lower.contains('drinks') || lower.contains('storage/list')
      ? 'drinkStorage'
      : lower.contains('reserve/ljyy')
      ? 'reservation'
      : lower.contains('partner') ||
            lower.contains('distribution') ||
            lower.contains('fxzx')
      ? 'distribution'
      : lower.contains('givedl') || lower.contains('couponregift')
      ? 'couponGifts'
      : lower.contains('wordcoupon') || lower.contains('pwcoupon')
      ? 'wordCoupon'
      : lower.contains('couponactivity')
      ? 'couponActivities'
      : lower.contains('wkk') || lower.contains('hydj')
      ? 'memberBenefits'
      : lower.contains('setpoint') || lower.contains('pointdl')
      ? 'collectPoints'
      : lower.contains('gmls')
      ? 'equityCardHistory'
      : lower.contains('ckxq')
      ? 'equityCardOrderDetail'
      : lower.contains('cardxq')
      ? 'equityCardDetail'
      : lower.contains('equitycard') || lower.contains('payvip')
      ? 'equityCards'
      : lower.contains('coupon')
      ? 'coupons'
      : lower.contains('point') &&
            (lower.contains('mall') || lower.contains('shop-index'))
      ? 'pointsMall'
      : lower.contains('integralrecord') || lower.contains('jfdd')
      ? 'pointsMallOrders'
      : lower.contains('integral') || lower.contains('point')
      ? 'points'
      : lower.contains('recharge/index')
      ? 'recharge'
      : lower.contains('recharge') || lower.contains('balance')
      ? 'balance'
      : lower.contains('reserve')
      ? 'reservation'
      : lower.contains('lineup') || lower.contains('queue')
      ? 'queueNumber'
      : lower.contains('vip')
      ? 'memberBenefits'
      : lower.contains('sign')
      ? 'signIn'
      : '';
  if (key.isNotEmpty) {
    const routeKeys = {
      'couponPackDetail',
      'couponActivityDetail',
      'couponRedeemCode',
      'storeWifi',
      'couponCenter',
      'recharge',
      'pointsMallProduct',
      'pointsMallOrderDetail',
      'pointsMallCheckout',
      'queueDetail',
      'reservationDetail',
      'equityCardDetail',
      'equityCardOrderDetail',
      'orderDetail',
      'refund',
      'productDetail',
      'helpCenter',
      'aboutUs',
      'infoContent',
      'customLayout',
      'productSearch',
      'storeActivity',
      'eligibleGoods',
      'selectStore',
      'selectCity',
      'checkout',
      'orders',
      'inStoreOrderDetail',
      'storeLicenses',
      'language',
      'menu',
      'contactUs',
      'invitationRecords',
      'invitationPoster',
      'distributionPoster',
      'distributionApply',
      'invitation',
      'invitationRules',
      'distribution',
      'commission',
      'partnerOrders',
      'partnerTeam',
      'withdrawalRecords',
      'applyWithdrawal',
      'drinkStorage',
      'drinkStorageDetail',
      'couponHistory',
      'couponGifts',
      'wordCoupon',
      'couponActivities',
      'coupons',
      'balance',
      'balanceHistory',
      'pointsMall',
      'pointsOrders',
      'points',
      'signIn',
      'queueNumber',
      'reservation',
      'giftCard',
      'giftCardRedeem',
      'giftCardPast',
      'giftCardReceived',
      'giftCardGiftHistory',
      'equityCardHistory',
      'equityCards',
      'memberBenefits',
      'collectPoints',
    };
    if (routeKeys.contains(key) &&
        (loggedIn ||
            const {
              'couponPackDetail',
              'couponActivityDetail',
              'orders',
              'couponCenter',
              'couponActivities',
              'coupons',
              'storeWifi',
              'memberBenefits',
              'signIn',
              'pointsMall',
              'pointsMallProduct',
              'reservation',
              'queueNumber',
              'productDetail',
              'productSearch',
              'storeActivity',
              'eligibleGoods',
              'selectStore',
              'selectCity',
              'storeLicenses',
              'helpCenter',
              'aboutUs',
              'infoContent',
              'contactUs',
              'customLayout',
            }.contains(key))) {
      _openSourceRoute(
        context,
        key,
        id: _routeId(url),
        partyAid: _routeQuery(url, 'partyAid'),
        mode:
            _routeQuery(url, 'info') ??
            _routeQuery(url, 'page') ??
            _routeQuery(url, 'type'),
        storeId: _routeQuery(url, 'storeId'),
        tableId: _routeQuery(url, 'tableId'),
        diningType: _routeQuery(url, 'diningType'),
        initialTab: _routeQuery(url, 'idx'),
        initialNote: _routeQuery(url, 'note'),
        notePlaceholder: _routeQuery(url, 'bz'),
        reservationSelection: _routeReservationSelection(url),
      );
    } else {
      _openMineItem(context, key, loggedIn);
    }
  }
}

String _layoutRouteKey(String url) {
  final lower = url.toLowerCase();
  final path = (Uri.tryParse(url)?.path ?? url.split('?').first).toLowerCase();
  if (path == 'pages/index/index' || path.endsWith('/pages/index/index')) {
    return 'rootHome';
  }
  if (path == 'pages/index/order-index' ||
      path.endsWith('/pages/index/order-index')) {
    return 'orders';
  }
  if (path.endsWith('/pages/my/integral/integral-record'))
    return 'pointsMallOrders';
  if (path.endsWith('/pages/my/integral/goods-list')) return 'pointsMall';
  if (path.endsWith('/pages/my/integral/save-order'))
    return 'pointsMallCheckout';
  if (path.endsWith('/pages/other/reserve/ljyy')) return 'reservationContact';
  if (path.endsWith('/pages/other/coupon/centercp')) return 'couponCenter';
  if (path.endsWith('/pages/other/coupon/center')) return 'couponActivities';
  if (path == 'pages/index/my-index' ||
      path.endsWith('/pages/index/my-index')) {
    return 'rootMine';
  }
  if (path.endsWith('/pages/other/setpoint/pointdl')) return 'collectPoints';
  if (path.endsWith('/pages/my/user/mr-code')) return 'memberCode';
  if (lower.contains('my/addres/add')) return 'addressForm';
  if (lower.contains('my/addres/addresses')) return 'addressManagement';
  if (lower.contains('my/other/bzzx')) return 'helpCenter';
  if (lower.contains('my/other/gywmtwo')) return 'aboutUs';
  if (lower.contains('my/other/gywm')) return 'infoContent';
  if (lower.contains('my/user/mr-code')) return 'memberCode';
  if (lower.contains('other/web-view')) return 'webView';
  if (lower.contains('shop/select/index')) return 'selectStore';
  if (lower.contains('shop/select/select')) return 'selectCity';
  if (lower.contains('shop/search/out')) return 'productSearch';
  if (lower.contains('shop/activity')) return 'storeActivity';
  if (lower.contains('shop/seegoods')) return 'eligibleGoods';
  if (lower.contains('shop/in/detail')) return 'inStoreOrderDetail';
  if (lower.contains('shop/in/dmf')) return 'personalPayment';
  if (path == 'pages/shop/out/bz' || path.endsWith('/pages/shop/out/bz')) {
    return 'orderNote';
  }
  if (lower.contains('shop/out/sjjs')) return 'storeLicenses';
  if (lower.contains('my/language/index')) return 'language';
  if (lower.contains('order/other/custom')) return 'customLayout';
  if (lower.contains('my/other/zkf') || lower.contains('contact-us')) {
    return 'contactUs';
  }
  if (lower.contains('order/refunddl')) return 'refund';
  if (lower.contains('order/detail')) return 'orderDetail';
  if (lower.contains('shop/in/pay-order')) return 'inStoreCheckout';
  if (lower.contains('shop/out/pay-order')) return 'checkout';
  if (lower.contains('shop/select/couponlist')) return 'couponSelect';
  if (lower.contains('chooseavatar')) return 'profile';
  if (lower.contains('shop/in/goods')) return 'inStoreMenu';
  if (lower.contains('shop/out/goods-dl') || lower.contains('shop/good-dl'))
    return 'productDetail';
  if (lower.contains('pages/index/goods')) return 'menu';
  if (lower.contains('giftcard/dhcard')) return 'giftCardRedeem';
  if (lower.contains('giftcard/hiscard')) return 'giftCardPast';
  if (lower.contains('giftcard/carddl')) return 'giftCardReceived';
  if (lower.contains('giftcard/givedl')) return 'giftCardGiftHistory';
  if (lower.contains('giftcard/cardlist')) return 'giftCard';
  if (lower.contains('invitation/yqgz')) return 'invitationRules';
  if (lower.contains('invitation/yqjl')) return 'invitationRecords';
  if (lower.contains('invitation/yqhb')) return 'invitationPoster';
  if (lower.contains('distribution/fxhb')) return 'distributionPoster';
  if (lower.contains('distribution/fxzx')) return 'distribution';
  if (lower.contains('distribution/sqfx')) return 'distributionApply';
  if (lower.contains('distribution/syxq')) return 'commission';
  if (lower.contains('distribution/wdfs')) return 'partnerTeam';
  if (lower.contains('distribution/fxdd')) return 'partnerOrders';
  if (lower.contains('distribution/txmx')) return 'withdrawalRecords';
  if (lower.contains('distribution/tx')) return 'applyWithdrawal';
  if (lower.contains('invitation/yqyl')) return 'invitation';
  if (lower.contains('rollpackage/rolldl')) return 'couponPackDetail';
  if (lower.contains('coupon/coupondl')) return 'couponActivityDetail';
  if (lower.contains('coupon/centercp')) return 'couponCenter';
  if (lower.contains('coupon/center')) return 'couponActivities';
  if (lower.contains('coupon/dhm')) return 'couponRedeemCode';
  if (lower.contains('coupon/hiscoupon')) return 'couponHistory';
  if (lower.contains('wifi')) return 'storeWifi';
  if (lower.contains('storage/detail')) return 'drinkStorageDetail';
  if (lower.contains('storage/list')) return 'drinkStorage';
  if (lower.contains('recharge/index')) return 'recharge';
  if (lower.contains('recharge/yemx')) return 'balanceHistory';
  if (lower.contains('payvip/gmls')) return 'equityCardHistory';
  if (lower.contains('payvip/cardxq')) return 'equityCardDetail';
  if (lower.contains('payvip/ckxq')) return 'equityCardOrderDetail';
  if (lower.contains('payvip/index')) return 'equityCards';
  if (lower.contains('coupon/couponlist')) return 'coupons';
  if (lower.contains('coupon/givedl')) return 'couponGifts';
  if (lower.contains('pwcoupon/index')) return 'wordCoupon';
  if (lower.contains('coupon/hiscoupon')) return 'couponHistory';
  if (lower.contains('integral/details')) return 'pointsMallProduct';
  if (lower.contains('integral/order-dl')) return 'pointsMallOrderDetail';
  if (lower.contains('integral/save-order')) return 'pointsMallCheckout';
  if (lower.contains('integral/integral-record')) return 'pointsMallOrders';
  if (lower.contains('integral/shop-index')) return 'pointsMall';
  if (lower.contains('integral/my-integral')) return 'points';
  if (lower.contains('signin/index')) return 'signIn';
  if (lower.contains('lineup/pdxq')) return 'queueDetail';
  if (lower.contains('lineup/pdqh')) return 'queueNumber';
  if (lower.contains('reserve/yyxq')) return 'reservationDetail';
  if (lower.contains('reserve/index')) return 'reservation';
  if (lower.contains('reserve/ljyy')) return 'reservationContact';
  if (lower.contains('payvip') && lower.contains('gmls'))
    return 'equityCardHistory';
  if (lower.contains('payvip') && lower.contains('ckxq'))
    return 'equityCardOrderDetail';
  if (lower.contains('payvip') && lower.contains('cardxq'))
    return 'equityCardDetail';
  if (lower.contains('payvip/index')) return 'equityCards';
  if (lower.contains('wkk')) return 'memberBenefits';
  if (lower.contains('pointdl') || lower.contains('setpoint'))
    return 'collectPoints';
  return '';
}

Future<void> _openSourceRoute(
  BuildContext context,
  String key, {
  String? id,
  String? partyAid,
  String? title,
  String? mode,
  String? storeId,
  String? tableId,
  String? diningType,
  String? initialTab,
  String? initialNote,
  String? notePlaceholder,
  Map<String, Object?>? reservationSelection,
}) async {
  if (key == 'personalPayment') {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppScope.of(context).language.text('paymentUnavailable')),
      ),
    );
    return;
  }
  if (key == 'coupons' && id?.isNotEmpty == true) {
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: _webSourceUrl(key, id: id)),
        builder: (_) => CouponGiftReceivePage(id: id!),
      ),
    );
    return;
  }
  final rootTab = switch (key) {
    'rootHome' => 0,
    'rootOrders' => 2,
    'rootMine' => 3,
    _ => null,
  };
  if (rootTab != null) {
    await AppScope.of(context).app.changeTab(rootTab);
    if (!context.mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    web_history.showRoot();
    return;
  }
  if (_loginRequiredSourceRoutes.contains(key) &&
      !AppScope.of(context).app.isLoggedIn) {
    final loggedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
    if (loggedIn == true && context.mounted) {
      await _openSourceRoute(
        context,
        key,
        id: id,
        partyAid: partyAid,
        title: title,
        mode: mode,
        storeId: storeId,
        tableId: tableId,
        diningType: diningType,
        initialTab: initialTab,
        initialNote: initialNote,
        notePlaceholder: notePlaceholder,
        reservationSelection: reservationSelection,
      );
    }
    return;
  }
  if (key == 'addressForm') {
    Map<String, dynamic>? address;
    if (id != null && id.isNotEmpty) {
      try {
        final values = await AppScope.of(context).app.addressBook();
        final found = values.where((value) => '${value['id']}' == id);
        if (found.isNotEmpty) {
          address = Map<String, dynamic>.from(found.first as Map);
        }
      } catch (_) {}
    }
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: _webSourceUrl(key, id: id)),
        builder: (_) => AddressFormPage(address: address),
      ),
    );
    return;
  }
  if (key == 'webView') {
    final raw = mode ?? id ?? '';
    dynamic source = raw;
    try {
      source = jsonDecode(raw);
    } catch (_) {
      try {
        source = jsonDecode(Uri.decodeComponent(raw));
      } catch (_) {}
    }
    final externalUrl = source is String
        ? source
        : source is Map
        ? '${source['url'] ?? source['src'] ?? source['link'] ?? ''}'
        : '';
    final uri = Uri.tryParse(externalUrl);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(
            name: _webSourceUrl(key, id: id, mode: mode),
          ),
          builder: (_) => ExternalWebPage(url: externalUrl, title: title),
        ),
      );
    }
    return;
  }
  if (key == 'infoContent') {
    final app = AppScope.of(context).app;
    final basic = app.config['basicSetting'] is Map
        ? Map<String, dynamic>.from(app.config['basicSetting'])
        : <String, dynamic>{};
    final integral = app.config['integralSetting'] is Map
        ? Map<String, dynamic>.from(app.config['integralSetting'])
        : <String, dynamic>{};
    final storage = app.config['storageVal'] is Map
        ? Map<String, dynamic>.from(app.config['storageVal'])
        : <String, dynamic>{};
    final birthday = app.config['birthdayGift'] is Map
        ? Map<String, dynamic>.from(app.config['birthdayGift'])
        : <String, dynamic>{};
    final distributor = app.config['distributor'] is Map
        ? Map<String, dynamic>.from(app.config['distributor'])
        : <String, dynamic>{};
    final page = int.tryParse(mode ?? '') ?? 0;
    final contentKey = switch (page) {
      1 => 'agreementCon',
      2 => 'privacyAgreement',
      3 => 'aboutUs',
      4 => 'ruleContent',
      6 => 'agreementContent',
      7 => 'birthdayContent',
      8 => 'profileContent',
      9 => 'dealContent',
      _ => 'aboutUs',
    };
    final content = switch (page) {
      1 => basic['agreementCon'],
      2 => basic['privacyAgreement'] ?? basic['privacy_agreement'],
      3 => basic['aboutUs'] ?? basic['about_us'],
      4 => integral['ruleContent'],
      6 => storage['agreementContent'],
      7 =>
        (birthday['birthday'] is Map ? birthday['birthday']['content'] : null),
      8 => (birthday['perfect'] is Map ? birthday['perfect']['content'] : null),
      9 => distributor['dealContent'],
      _ => basic['aboutUs'],
    };
    final resolvedTitle = page == 1
        ? basic['agreementTitle']?.toString()
        : title;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: _webSourceUrl(key, mode: mode)),
        builder: (_) => InfoContentPage(
          contentKey: contentKey,
          title: resolvedTitle,
          content: content,
        ),
      ),
    );
    return;
  }
  if (key == 'inStoreCheckout' || key == 'inStoreMenu') {
    final app = AppScope.of(context).app;
    if (key == 'inStoreCheckout' && !app.isLoggedIn) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      return;
    }
    final selectedStoreId = storeId?.isNotEmpty == true
        ? storeId!
        : app.storeId;
    final selectedTableId = tableId ?? '0';
    final selectedDiningType = diningType ?? '4';
    try {
      if (key == 'inStoreCheckout') {
        await app.enterInStoreMode(
          storeId: selectedStoreId,
          tableId: selectedTableId,
          diningType: selectedDiningType,
        );
      }
      if (!context.mounted) return;
      final page = key == 'inStoreCheckout'
          ? const InStoreCheckoutPage()
          : InStoreOrderPage(
              storeId: selectedStoreId,
              tableId: selectedTableId,
              diningType: selectedDiningType,
            );
      Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(name: _webSourceUrl(key)),
          builder: (_) => page,
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
    return;
  }
  if (key == 'equityCardOrderDetail') {
    if (id == null || id.isEmpty) return;
    final orderSn = id.startsWith('sn=') ? id.substring(3) : id;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: _webSourceUrl(key, id: orderSn)),
        builder: (_) => EquityCardOrderDetailPage(id: orderSn),
      ),
    );
    return;
  }
  if (key == 'pointsMallOrderDetail') {
    if (id == null || id.isEmpty) return;
    final orderSn = id.startsWith('sn=') ? id.substring(3) : id;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: _webSourceUrl(key, id: orderSn)),
        builder: (_) => PointsMallOrderDetailPage(orderSn: orderSn),
      ),
    );
    return;
  }
  if (key == 'queueDetail') {
    if (id == null || id.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: _webSourceUrl(key, id: id)),
        builder: (_) => QueueDetailPage(id: id),
      ),
    );
    return;
  }
  if (key == 'reservationDetail') {
    if (id == null || id.isEmpty) return;
    final orderSn = id.startsWith('sn=') ? id.substring(3) : id;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: _webSourceUrl(key, id: orderSn)),
        builder: (_) => ReservationDetailPage(orderSn: orderSn),
      ),
    );
    return;
  }
  if (key == 'orderDetail') {
    if (id == null || id.isEmpty) return;
    final orderId = id.startsWith('sn=') ? id.substring(3) : id;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: _webSourceUrl(key, id: orderId)),
        builder: (_) => OrderDetailPage(order: {'orderSn': orderId}),
      ),
    );
    return;
  }
  if (key == 'refund') {
    if (id == null || id.isEmpty) return;
    try {
      final orderId = id.startsWith('sn=') ? id.substring(3) : id;
      final order = await AppScope.of(context).app.orderDetail(orderId);
      if (!context.mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(name: _webSourceUrl(key, id: id)),
          builder: (_) => RefundPage(order: order),
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
    return;
  }
  if (key == 'productDetail') {
    if (id == null || id.isEmpty) return;
    try {
      final product = await AppScope.of(context).app.productDetail(id);
      if (!context.mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(name: _webSourceUrl(key, id: id)),
          builder: (_) => ProductDetailPage(product: product),
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
    return;
  }
  if (key == 'customLayout') {
    if (id == null || id.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: _webSourceUrl(key, id: id)),
        builder: (_) => CustomLayoutPage(id: id),
      ),
    );
    return;
  }
  if (key == 'applyWithdrawal') {
    try {
      final app = AppScope.of(context).app;
      final partner = await app.partnerAccount();
      if (!context.mounted) return;
      final account = partner['account'] is Map
          ? Map<String, dynamic>.from(partner['account'])
          : <String, dynamic>{};
      final distributor = app.config['distributor'] is Map
          ? Map<String, dynamic>.from(app.config['distributor'])
          : <String, dynamic>{};
      final withdrawal = distributor['withdrawal'] is Map
          ? Map<String, dynamic>.from(distributor['withdrawal'])
          : <String, dynamic>{};
      Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(name: _webSourceUrl(key)),
          builder: (_) => ApplyWithdrawalPage(
            config: withdrawal,
            available:
                double.tryParse('${account['canWithdrawalAmount'] ?? 0}') ?? 0,
          ),
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
    return;
  }
  if (key == 'pointsMallCheckout') {
    final goodsId = id ?? '';
    if (goodsId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppScope.of(context).language.text('networkError')),
        ),
      );
      return;
    }
    _openPointsCheckout(
      context,
      goodsId,
      initialDiningType: int.tryParse(diningType ?? ''),
    );
    return;
  }
  if (key == 'reservationContact') {
    if (reservationSelection != null && reservationSelection.isNotEmpty) {
      _pushSourcePage(
        context,
        key,
        ReservationContactPage(
          config: const {},
          selection: reservationSelection,
        ),
        id: id,
        storeId: storeId,
        reservationSelection: reservationSelection,
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(name: _webSourceUrl('reservation')),
          builder: (_) => ReservationPage(storeId: storeId ?? id),
        ),
      );
    }
    return;
  }
  if (key == 'invitationRules') {
    try {
      final data = await AppScope.of(context).app.invitationActivity();
      final activity = data['activity'] is Map
          ? Map<String, dynamic>.from(data['activity'])
          : <String, dynamic>{};
      if (!context.mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(name: _webSourceUrl(key, id: id)),
          builder: (_) => InvitationRulesPage(activity: activity),
        ),
      );
    } catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
    }
    return;
  }
  final Widget page = switch (key) {
    'productSearch' => ProductSearchPage(inStore: mode == 'inGoods'),
    'orderNote' => OrderNotePage(
      initialNote: initialNote ?? '',
      placeholder: notePlaceholder,
    ),
    'storeActivity' => StoreActivityPage(type: int.tryParse(mode ?? '') ?? 1),
    'eligibleGoods' => const EligibleGoodsPage(),
    'selectStore' => const StoreSelectPage(),
    'selectCity' => const CitySelectPage(),
    'checkout' => const CheckoutPage(),
    'orders' => const OrdersPage(),
    'inStoreOrderDetail' => OrderDetailPage(
      order: {'id': id ?? ''},
      sourceInStore: true,
    ),
    'storeLicenses' => StoreLicensesPage(infoJson: mode ?? ''),
    'language' => const LanguagePage(),
    'rootHome' => const SizedBox.shrink(),
    'rootOrders' => const SizedBox.shrink(),
    'rootMine' => const SizedBox.shrink(),
    'addressManagement' => const AddressBookPage(),
    'profile' => const ProfilePage(),
    'memberCode' => const MemberCodePage(),
    'helpCenter' => const HelpCenterPage(),
    'aboutUs' => const InfoContentPage(contentKey: 'aboutUs'),
    'menu' => const MenuPage(),
    'customLayout' => CustomLayoutPage(id: id ?? ''),
    'contactUs' => const ContactUsPage(),
    'orderDetail' => OrderDetailPage(order: {'orderSn': id ?? ''}),
    'invitationRecords' => InvitationRecordsPage(activityId: id ?? ''),
    'invitationPoster' => InvitationPosterPage(
      id: id ?? '',
      distribution: false,
    ),
    'distributionPoster' => InvitationPosterPage(
      id: id ?? '',
      distribution: true,
    ),
    'distributionApply' => PartnerApplyPage(
      config: AppScope.of(context).app.config['distributor'] is Map
          ? Map<String, dynamic>.from(
              AppScope.of(context).app.config['distributor'],
            )
          : <String, dynamic>{},
    ),
    'invitation' => InvitationPage(partyAid: partyAid),
    'distribution' => const DistributionHomePage(),
    'commission' => const CommissionPage(),
    'partnerOrders' => const PartnerOrdersPage(),
    'partnerTeam' => const PartnerTeamPage(),
    'withdrawalRecords' => const WithdrawalRecordsPage(),
    'drinkStorage' => const DrinkStoragePage(),
    'drinkStorageDetail' => DrinkStorageDetailPage(id: id ?? ''),
    'couponPackDetail' => CouponPackDetailPage(id: id ?? ''),
    'couponActivityDetail' => CouponActivityDetailPage(id: id ?? ''),
    'couponRedeemCode' => const CouponRedeemCodePage(),
    'couponSelect' => const CheckoutCouponSelectPage(),
    'storeWifi' => const StoreWifiPage(),
    'couponCenter' => const CouponCenterPage(),
    'couponHistory' => const CouponWalletPage(historyMode: true, initialTab: 0),
    'couponGifts' => const CouponGiftRecordsPage(),
    'wordCoupon' => const WordCouponPage(),
    'couponActivities' => const CouponActivitiesPage(),
    'coupons' => const CouponWalletPage(),
    'recharge' => const RechargePage(),
    'balance' => const BalancePage(),
    'balanceHistory' => const BalancePage(),
    'pointsMallProduct' => PointsMallProductPage(id: id ?? ''),
    'pointsMallOrderDetail' => PointsMallOrderDetailPage(
      orderSn: id?.startsWith('sn=') == true ? id!.substring(3) : id ?? '',
    ),
    'pointsMall' => const PointsMallPage(),
    'pointsOrders' => const PointsPage(),
    'pointsMallOrders' => PointsMallOrdersPage(
      orderSn: id,
      initialTab: int.tryParse(initialTab ?? '') ?? 0,
    ),
    'points' => const PointsPage(),
    'signIn' => const SignInPage(),
    'queueDetail' => QueueDetailPage(id: id ?? ''),
    'queueNumber' => QueuePage(storeId: storeId),
    'reservation' ||
    'reservationContact' => ReservationPage(storeId: storeId ?? id),
    'reservationDetail' => ReservationDetailPage(
      orderSn: id?.startsWith('sn=') == true ? id!.substring(3) : id ?? '',
    ),
    'giftCard' => const GiftCardPage(),
    'giftCardRedeem' => const GiftCardRedeemPage(),
    'giftCardPast' => GiftCardHistoryPage(
      kind: 'past',
      title: AppScope.of(context).language.text('pastGiftCards'),
    ),
    'giftCardReceived' => GiftCardHistoryPage(
      kind: 'received',
      title: AppScope.of(context).language.text('cardHistory'),
    ),
    'giftCardGiftHistory' => GiftCardHistoryPage(
      kind: 'gifted',
      title: AppScope.of(context).language.text('giftHistory'),
    ),
    'equityCardHistory' => const EquityCardHistoryPage(),
    'equityCards' => const EquityCardsPage(),
    'equityCardOrderDetail' => EquityCardOrderDetailPage(
      id: id?.startsWith('sn=') == true ? id!.substring(3) : id ?? '',
    ),
    'equityCardDetail' => EquityCardDetailPage(id: id ?? ''),
    'memberBenefits' => const MemberBenefitsPage(),
    'collectPoints' => const CollectPointsPage(),
    _ => const SourceUnavailablePage(),
  };
  _pushSourcePage(
    context,
    key,
    page,
    id: id,
    partyAid: partyAid,
    mode: mode,
    storeId: storeId,
    tableId: tableId,
    diningType: diningType,
    initialTab: initialTab,
    initialNote: initialNote,
    notePlaceholder: notePlaceholder,
    reservationSelection: reservationSelection,
  );
}

void _pushSourcePage(
  BuildContext context,
  String key,
  Widget page, {
  String? id,
  String? partyAid,
  String? mode,
  String? storeId,
  String? tableId,
  String? diningType,
  String? initialTab,
  String? initialNote,
  String? notePlaceholder,
  Map<String, Object?>? reservationSelection,
}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      settings: RouteSettings(
        name: _webSourceUrl(
          key,
          id: id,
          mode: mode,
          partyAid: partyAid,
          storeId: storeId,
          tableId: tableId,
          diningType: diningType,
          initialTab: initialTab,
          initialNote: initialNote,
          notePlaceholder: notePlaceholder,
          reservationSelection: reservationSelection,
        ),
      ),
      builder: (_) => page,
    ),
  );
}

String _webSourceUrl(
  String key, {
  String? id,
  String? mode,
  String? partyAid,
  String? storeId,
  String? tableId,
  String? diningType,
  String? initialTab,
  String? initialNote,
  String? notePlaceholder,
  Map<String, Object?>? reservationSelection,
}) {
  final path = switch (key) {
    'memberBenefits' => 'pages/my/vip/wkk',
    'equityCards' => 'pages/other/payVip/index',
    'equityCardDetail' => 'pages/other/payVip/cardxq',
    'equityCardHistory' => 'pages/other/payVip/gmls',
    'equityCardOrderDetail' => 'pages/other/payVip/ckxq',
    'points' || 'pointsOrders' => 'pages/my/integral/my-integral',
    'collectPoints' => 'pages/other/setPoint/pointdl',
    'pointsMall' => 'pages/my/integral/shop-index',
    'pointsMallProduct' => 'pages/my/integral/details',
    'pointsMallCheckout' => 'pages/my/integral/save-order',
    'pointsMallOrders' => 'pages/my/integral/integral-record',
    'pointsMallOrderDetail' => 'pages/my/integral/order-dl',
    'signIn' => 'pages/my/signin/index',
    'reservation' => 'pages/other/reserve/index',
    'reservationContact' => 'pages/other/reserve/ljyy',
    'reservationDetail' => 'pages/other/reserve/yyxq',
    'queueNumber' => 'pages/my/lineup/pdqh',
    'queueDetail' => 'pages/my/lineup/pdxq',
    'coupons' => 'pages/other/coupon/couponList',
    'couponCenter' => 'pages/other/coupon/centercp',
    'couponActivities' => 'pages/other/coupon/center',
    'couponActivityDetail' => 'pages/other/coupon/coupondl',
    'couponPackDetail' => 'pages/other/rollPackage/rolldl',
    'couponHistory' => 'pages/other/coupon/hisCoupon',
    'couponGifts' => 'pages/other/coupon/givedl',
    'couponRedeemCode' => 'pages/other/coupon/dhm',
    'recharge' => 'pages/other/recharge/index',
    'balance' || 'balanceHistory' => 'pages/other/recharge/yemx',
    'orderDetail' => 'pages/order/detail',
    'inStoreOrderDetail' => 'pages/shop/in/detail',
    'personalPayment' => 'pages/shop/in/dmf',
    'refund' => 'pages/order/refunddl',
    'invitation' => 'pages/order/invitation/yqyl',
    'invitationRules' => 'pages/order/invitation/yqgz',
    'invitationRecords' => 'pages/order/invitation/yqjl',
    'invitationPoster' => 'pages/order/invitation/yqhb',
    'distribution' => 'pages/order/distribution/fxzx',
    'distributionApply' => 'pages/order/distribution/sqfx',
    'commission' => 'pages/order/distribution/syxq',
    'partnerTeam' => 'pages/order/distribution/wdfs',
    'partnerOrders' => 'pages/order/distribution/fxdd',
    'applyWithdrawal' => 'pages/order/distribution/tx',
    'withdrawalRecords' => 'pages/order/distribution/txmx',
    'distributionPoster' => 'pages/order/distribution/fxhb',
    'drinkStorage' => 'pages/order/storage/list',
    'drinkStorageDetail' => 'pages/order/storage/detail',
    'profile' => 'pages/other/chooseAvatar',
    'addressManagement' => 'pages/my/addres/addresses',
    'addressForm' => 'pages/my/addres/add',
    'memberCode' => 'pages/my/user/mr-code',
    'helpCenter' => 'pages/my/other/bzzx',
    'aboutUs' => 'pages/my/other/gywmtwo',
    'infoContent' => 'pages/my/other/gywm',
    'contactUs' => 'pages/my/other/zkf',
    'language' => 'pages/my/language/index',
    'giftCard' => 'pages/other/giftCard/cardList',
    'giftCardRedeem' => 'pages/other/giftCard/dhCard',
    'giftCardReceived' => 'pages/other/giftCard/carddl',
    'giftCardPast' => 'pages/other/giftCard/hisCard',
    'giftCardGiftHistory' => 'pages/other/giftCard/givedl',
    'storeWifi' => 'pages/other/wifi',
    'webView' => 'pages/other/web-view',
    'wordCoupon' => 'pages/other/pwCoupon/index',
    'customLayout' => 'pages/order/other/custom',
    'menu' => 'pages/index/goods',
    'selectStore' => 'pages/shop/select/index',
    'selectCity' => 'pages/shop/select/select',
    'couponSelect' => 'pages/shop/select/couponList',
    'checkout' => 'pages/shop/out/pay-order',
    'orderNote' => 'pages/shop/out/bz',
    'storeLicenses' => 'pages/shop/out/sjjs',
    'productSearch' => 'pages/shop/search/out',
    'storeActivity' => 'pages/shop/activity',
    'eligibleGoods' => 'pages/shop/seeGoods',
    'inStoreMenu' => 'pages/shop/in/goods',
    'inStoreCheckout' => 'pages/shop/in/pay-order',
    'productDetail' => 'pages/shop/good-dl',
    'orders' => 'pages/index/order-index',
    'rootHome' => 'pages/index/index',
    'rootOrders' => 'pages/index/order-index',
    'rootMine' => 'pages/index/my-index',
    _ => 'pages/index/my-index',
  };
  final params = <String, String>{};
  if (key == 'coupons' && id?.isNotEmpty == true) {
    params['couponId'] = id!;
  } else if (key == 'couponActivityDetail' && id?.isNotEmpty == true) {
    params['couponId'] = id!;
  } else if (key == 'pointsMallOrders' && id?.isNotEmpty == true) {
    params['orderSn'] = id!;
  } else if (id?.isNotEmpty == true) {
    params['id'] = id!;
  }
  if (mode?.isNotEmpty == true) params['type'] = mode!;
  if (partyAid?.isNotEmpty == true) params['partyAid'] = partyAid!;
  if (storeId?.isNotEmpty == true) params['storeId'] = storeId!;
  if (tableId?.isNotEmpty == true) params['tableId'] = tableId!;
  if (diningType?.isNotEmpty == true) params['diningType'] = diningType!;
  if (initialTab?.isNotEmpty == true) params['idx'] = initialTab!;
  if (key == 'orderNote' && initialNote?.isNotEmpty == true) {
    params['note'] = initialNote!;
  }
  if (key == 'orderNote' && notePlaceholder?.isNotEmpty == true) {
    params['bz'] = notePlaceholder!;
  }
  if (key == 'reservationContact' && reservationSelection?.isNotEmpty == true) {
    params['selection'] = jsonEncode(reservationSelection);
  }
  final uri = Uri(path: path, queryParameters: params.isEmpty ? null : params);
  return uri.toString();
}

Future<void> _openPointsCheckout(
  BuildContext context,
  String goodsId, {
  int? initialDiningType,
}) async {
  try {
    final item = await AppScope.of(context).app.api.get('pointsMall/$goodsId');
    final rawChannels = item['deliveryChannel'];
    final channels = rawChannels is List
        ? rawChannels
              .map((value) => int.tryParse('$value') ?? 0)
              .where((value) => value > 0)
              .toList()
        : <int>[];
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(
          name: _webSourceUrl(
            'pointsMallCheckout',
            id: goodsId,
            diningType: '${initialDiningType ?? ''}',
          ),
        ),
        builder: (_) => PointsMallCheckoutPage(
          goodsId: goodsId,
          supportedChannels: channels,
          initialDiningType: initialDiningType,
        ),
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppScope.of(context).language.text('networkError')),
        ),
      );
    }
  }
}

Map<String, String> _sourceRouteParameters(String source) {
  final parameters = <String, String>{
    ...?Uri.tryParse(source)?.queryParameters,
  };
  final nested = parameters['q'];
  if (nested == null || nested.isEmpty) return parameters;
  final nestedUri = Uri.tryParse(nested);
  if (nestedUri != null && nestedUri.hasQuery) {
    for (final entry in nestedUri.queryParameters.entries) {
      parameters.putIfAbsent(entry.key, () => entry.value);
    }
    return parameters;
  }
  final queryStart = nested.indexOf('?');
  final query = queryStart >= 0 ? nested.substring(queryStart + 1) : nested;
  try {
    for (final entry in Uri.splitQueryString(query).entries) {
      parameters.putIfAbsent(entry.key, () => entry.value);
    }
  } on FormatException {
    // Ignore malformed nested share data and preserve the outer parameters.
  }
  return parameters;
}

String? _routeId(String source) {
  final parameters = _sourceRouteParameters(source);
  for (final name in [
    'id',
    'gid',
    'pid',
    'activityId',
    'orderId',
    'orderSn',
    'couponId',
  ]) {
    final value = parameters[name];
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}

String? _routeGoodsId(String source) {
  final parameters = _sourceRouteParameters(source);
  for (final name in ['goodsId', 'goods_id', 'gid', 'id']) {
    final value = parameters[name];
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}

Map<String, Object?>? _routeReservationSelection(String source) {
  final raw = _routeQuery(source, 'selection');
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map) return Map<String, Object?>.from(decoded);
  } catch (_) {}
  return null;
}

String? _routeQuery(String source, String name) =>
    _sourceRouteParameters(source)[name];

bool _flagEnabled(dynamic value) =>
    value == true || value == 1 || value?.toString() == '1';

Color? _parseColor(String? source) {
  if (source == null || source.isEmpty) return null;
  final value = source.replaceAll('#', '');
  final hex = value.length == 6 ? 'ff$value' : value;
  final parsed = int.tryParse(hex, radix: 16);
  return parsed == null ? null : Color(parsed);
}

Widget _mineDestination(String key) => switch (key) {
  'recharge' => const RechargePage(),
  'couponCenter' => const CouponActivitiesPage(),
  'couponRedeemCode' => const CouponRedeemCodePage(),
  'storeWifi' => const StoreWifiPage(),
  'invitation' => const InvitationPage(),
  'distribution' => const DistributionHomePage(),
  'partnerOrders' => const PartnerOrdersPage(),
  'partnerTeam' => const PartnerTeamPage(),
  'withdrawalRecords' => const WithdrawalRecordsPage(),
  'commission' => const CommissionPage(),
  'drinkStorage' => const DrinkStoragePage(),
  'giftCard' => const GiftCardPage(),
  'helpCenter' => const HelpCenterPage(),
  'contactUs' => const ContactUsPage(),
  'aboutUs' => const InfoContentPage(contentKey: 'aboutUs'),
  'userAgreement' => const InfoContentPage(contentKey: 'agreementCon'),
  'couponGifts' => const CouponGiftRecordsPage(),
  'memberCode' => const MemberCodePage(),
  'orders' => const OrdersPage(),
  'wordCoupon' => const WordCouponPage(),
  'couponActivities' => const CouponActivitiesPage(),
  'profile' => const ProfilePage(),
  'addressForm' => const AddressFormPage(),
  'memberCenter' => const MemberCenterPage(),
  'memberBenefits' => const MemberBenefitsPage(),
  'collectPoints' => const CollectPointsPage(),
  'coupons' => const CouponWalletPage(),
  'couponHistory' => const CouponWalletPage(historyMode: true, initialTab: 0),
  'points' => const PointsPage(),
  'pointsMall' => const PointsMallPage(),
  'pointsOrders' => const PointsPage(),
  'pointsMallOrders' => const PointsMallOrdersPage(),
  'balance' => const BalancePage(),
  'reservation' => const ReservationPage(),
  'queueNumber' => const QueuePage(),
  'signIn' => const SignInPage(),
  'equityCards' => const EquityCardsPage(),
  'equityCardHistory' => const EquityCardHistoryPage(),
  _ => const SourceUnavailablePage(),
};

List<dynamic> _pageList(Map<String, dynamic> data) {
  final raw = data['list'] ?? data['data'] ?? data['value'];
  if (raw is List) return raw;
  if (raw is Map && raw['data'] is List) return raw['data'] as List;
  return <dynamic>[];
}

class SourceDefaultEmptyState extends StatelessWidget {
  const SourceDefaultEmptyState({
    super.key,
    required this.imageIndex,
    required this.message,
  });

  final int imageIndex;
  final String message;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context).app;
    dynamic configured = app.layout['defaultImg'];
    if (configured is String) {
      try {
        configured = jsonDecode(configured);
      } catch (_) {
        configured = null;
      }
    }
    final images = configured is List ? configured : const <dynamic>[];
    final image = imageIndex < images.length && images[imageIndex] is Map
        ? Map<String, dynamic>.from(images[imageIndex] as Map)
        : <String, dynamic>{};
    final configuredUrl = '${image['upUrl'] ?? image['url'] ?? ''}'.trim();
    final parsed = Uri.tryParse(configuredUrl);
    final imageUrl = configuredUrl.isEmpty
        ? ''
        : parsed?.hasAuthority == true
        ? configuredUrl
        : Uri.tryParse(app.api.baseUrl)?.resolve(configuredUrl).toString() ??
              '';
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (imageUrl.isNotEmpty)
            Image.network(
              imageUrl,
              width: 150,
              height: 150,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Icon(
                Icons.inbox_outlined,
                size: 76,
                color: Colors.grey.shade300,
              ),
            )
          else
            Icon(Icons.inbox_outlined, size: 76, color: Colors.grey.shade300),
          const SizedBox(height: 25),
          Text(
            message,
            style: const TextStyle(color: Colors.black54),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 25),
        ],
      ),
    );
  }
}

String _reservationStatus(LanguageController language, dynamic raw) =>
    switch ('$raw') {
      '0' => language.text('cancelled'),
      '1' => language.text('pendingPay'),
      '2' => language.text('pendingAccept'),
      '3' => language.text('accepted'),
      '6' => language.text('completed'),
      '8' => language.text('refunded'),
      _ => '$raw',
    };

Widget _reservationOptionStrip(List<Widget> options) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 17.5),
  child: SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.only(left: 25, right: 16),
    child: Row(
      children: [
        for (final option in options)
          Padding(padding: const EdgeInsets.only(right: 8), child: option),
      ],
    ),
  ),
);

Widget _reservationPill({
  required Color active,
  required bool selected,
  required String label,
  required VoidCallback onTap,
  String? detail,
  bool enabled = true,
}) => InkWell(
  onTap: enabled ? onTap : null,
  borderRadius: BorderRadius.circular(30),
  child: Container(
    constraints: const BoxConstraints(minWidth: 68, minHeight: 45),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: selected ? active.withOpacity(.13) : Colors.transparent,
      borderRadius: BorderRadius.circular(30),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          style: TextStyle(
            color: !enabled
                ? Colors.grey
                : selected
                ? active
                : Colors.black87,
            fontSize: 14,
          ),
        ),
        if (detail != null && detail.isNotEmpty)
          Text(
            detail,
            style: TextStyle(
              color: !enabled
                  ? Colors.grey
                  : selected
                  ? active
                  : Colors.black54,
              fontSize: 10,
            ),
          ),
      ],
    ),
  ),
);

String _pointsMallStatus(
  LanguageController language,
  dynamic state,
  dynamic diningType,
) => switch ('$state') {
  '0' => language.text('cancelled'),
  '1' => language.text('pendingPay'),
  '2' => language.text(
    '${diningType ?? 0}' == '2' ? 'awaitingPickup' : 'awaitingShipment',
  ),
  '3' => language.text('shipped'),
  '6' => language.text('completed'),
  '7' => language.text('refundInProgress'),
  '8' => language.text('refunded'),
  _ => '$state',
};

class EquityCardsPage extends StatefulWidget {
  const EquityCardsPage({super.key});
  @override
  State<EquityCardsPage> createState() => _EquityCardsPageState();
}

class _EquityCardsPageState extends State<EquityCardsPage> {
  int tab = 0;
  int period = 0;
  bool loading = true;
  List<dynamic> cards = [];
  List<dynamic> myCards = [];
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final app = AppScope.of(context).app;
      final results = await Future.wait([
        app.equityCards(),
        app.myEquityCards(state: period == 0 ? 'start' : 'end'),
      ]);
      if (!mounted) return;
      setState(() {
        cards = _pageList(results[0]);
        myCards = _pageList(results[1]);
        loading = false;
      });
    } catch (e) {
      if (mounted)
        setState(() {
          error = e.toString();
          loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final items = tab == 0 ? cards : myCards;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.text('equityCards')),
        actions: [
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EquityCardHistoryPage()),
            ),
            icon: const Icon(Icons.receipt_long_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(l.text('buyEquityCard'))),
                ButtonSegment(value: 1, label: Text(l.text('myEquityCards'))),
              ],
              selected: {tab},
              onSelectionChanged: (v) {
                setState(() => tab = v.first);
                _load();
              },
            ),
          ),
          if (tab == 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 0, label: Text(l.text('active'))),
                  ButtonSegment(value: 1, label: Text(l.text('expired'))),
                ],
                selected: {period},
                onSelectionChanged: (v) {
                  setState(() => period = v.first);
                  _load();
                },
              ),
            ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                ? Center(child: Text(error!))
                : items.isEmpty
                ? Center(child: Text(l.text('noEquityCards')))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = Map<String, dynamic>.from(
                        items[index] as Map,
                      );
                      final card = item['equityCard'] is Map
                          ? Map<String, dynamic>.from(item['equityCard'])
                          : item;
                      final imageType = '${card['imageType'] ?? ''}';
                      final image = '${card['image'] ?? ''}';
                      final textColor = '${card['textColor'] ?? '0'}' == '1'
                          ? Colors.white
                          : const Color(0xff202020);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              height: 176,
                              decoration: BoxDecoration(
                                color: imageType == '1'
                                    ? (_parseColor(image) ??
                                          const Color(0xffd6c8a4))
                                    : const Color(0xffd6c8a4),
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (imageType == '2' && image.isNotEmpty)
                                    _networkImage(
                                      image,
                                      width: double.infinity,
                                      height: 176,
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.all(18),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          card['name']?.toString() ?? '',
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        if ('${card['desc'] ?? ''}'.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 8,
                                            ),
                                            child: Text(
                                              '${card['desc']}',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: textColor,
                                              ),
                                            ),
                                          ),
                                        const Spacer(),
                                        if (tab == 1) ...[
                                          Text(
                                            '${l.text('cardDuration')}: ${item['endTime'] ?? '-'}',
                                            style: TextStyle(color: textColor),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${l.text('orders')}: ${item['orderCount'] ?? 0} · ${l.text('goodsCount')}: ${item['goods_count'] ?? 0}',
                                            style: TextStyle(color: textColor),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${l.text('cardPrice')}: ¥${card['money'] ?? item['money'] ?? '0'}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (card['day'] != null)
                                    Text('${card['day']} ${l.text('days')}'),
                                ],
                              ),
                            ),
                            if (tab == 0)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  0,
                                  12,
                                  12,
                                ),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: FilledButton(
                                    onPressed: null,
                                    child: Text(l.text('paymentUnavailable')),
                                  ),
                                ),
                              ),
                            if (tab == 1)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  14,
                                ),
                                child: Text(
                                  '${l.text('cardDuration')}: ${card['day'] ?? '-'} ${l.text('days')}',
                                  style: const TextStyle(color: Colors.black54),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class EquityCardHistoryPage extends StatefulWidget {
  const EquityCardHistoryPage({super.key});
  @override
  State<EquityCardHistoryPage> createState() => _EquityCardHistoryPageState();
}

class _EquityCardHistoryPageState extends State<EquityCardHistoryPage> {
  List<dynamic> items = [];
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      items = _pageList(await AppScope.of(context).app.equityCardHistory());
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('equityCardHistory'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Builder(
              builder: (context) {
                if (items.isEmpty)
                  return Center(child: Text(l.text('noEquityCards')));
                return ListView(
                  children: [
                    for (final value in items)
                      Builder(
                        builder: (context) {
                          final item = Map<String, dynamic>.from(value as Map);
                          final card = item['equityCard'] is Map
                              ? Map<String, dynamic>.from(item['equityCard'])
                              : <String, dynamic>{};
                          return ListTile(
                            title: Text(card['name']?.toString() ?? ''),
                            subtitle: Text(
                              '${l.text('cardPrice')}: ¥${item['money'] ?? ''}',
                            ),
                            trailing: TextButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => EquityCardOrderDetailPage(
                                    id: '${item['id'] ?? item['orderSn'] ?? ''}',
                                    initialOrder: item,
                                  ),
                                ),
                              ),
                              child: Text(l.text('viewDetails')),
                            ),
                          );
                        },
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class EquityCardOrderDetailPage extends StatefulWidget {
  const EquityCardOrderDetailPage({
    super.key,
    required this.id,
    this.initialOrder,
  });
  final String id;
  final Map<String, dynamic>? initialOrder;
  @override
  State<EquityCardOrderDetailPage> createState() =>
      _EquityCardOrderDetailPageState();
}

class _EquityCardOrderDetailPageState extends State<EquityCardOrderDetailPage> {
  Map<String, dynamic> order = {};
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      order =
          widget.initialOrder ??
          await AppScope.of(context).app.equityCardOrder(widget.id);
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('equityCardHistory'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Builder(
              builder: (context) {
                final card = order['equityCard'] is Map
                    ? Map<String, dynamic>.from(order['equityCard'])
                    : <String, dynamic>{};
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${card['name'] ?? ''}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if ('${card['desc'] ?? ''}'.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text('${card['desc']}'),
                              ),
                            const Divider(height: 28),
                            _equityDetailLine(
                              l.text('orderNumber'),
                              order['orderSn'],
                            ),
                            _equityDetailLine(
                              l.text('orderTime'),
                              order['created_at'],
                            ),
                            _equityDetailLine(
                              l.text('expiryTime'),
                              order['endTime'],
                            ),
                            _equityDetailLine(
                              l.text('paymentAmount'),
                              '¥${order['money'] ?? 0}',
                            ),
                            if (card['day'] != null)
                              _equityDetailLine(
                                l.text('cardDuration'),
                                '${card['day']} ${l.text('days')}',
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton(
                      onPressed: () => Navigator.of(
                        context,
                      ).popUntil((route) => route.isFirst),
                      child: Text(l.text('continueOrdering')),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class EquityCardDetailPage extends StatefulWidget {
  const EquityCardDetailPage({super.key, required this.id});
  final String id;
  @override
  State<EquityCardDetailPage> createState() => _EquityCardDetailPageState();
}

class _EquityCardDetailPageState extends State<EquityCardDetailPage> {
  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('orderDetail'))),
      body: const SizedBox.expand(),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: () async {
                await AppScope.of(context).app.changeTab(1);
                if (!context.mounted) return;
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.primary,
                side: BorderSide(color: Theme.of(context).colorScheme.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(l.text('goToOrder')),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _equityDetailLine(String title, dynamic value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: Row(
    children: [
      Expanded(child: Text(title)),
      Text(
        '${value ?? '-'}',
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
    ],
  ),
);

class MemberCodePage extends StatefulWidget {
  const MemberCodePage({super.key});
  @override
  State<MemberCodePage> createState() => _MemberCodePageState();
}

class _MemberCodePageState extends State<MemberCodePage> {
  Map<String, dynamic> code = {};
  Timer? timer;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  Future<void> _load() async {
    try {
      final fresh = await AppScope.of(context).app.api.get('qrcode');
      if (mounted)
        setState(() {
          code = fresh;
          loading = false;
        });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Widget _qr(String? value, {double height = 120}) {
    if (value == null || value.isEmpty) return SizedBox(height: height);
    final source = value.trim();
    final normalizedUrl = source.startsWith('//') ? 'https:$source' : source;
    final uri = Uri.tryParse(normalizedUrl);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return Image.network(
        normalizedUrl,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => SizedBox(
          height: height,
          child: const Center(child: Icon(Icons.qr_code_2, size: 42)),
        ),
      );
    }
    final encoded = source.startsWith('data:image/') && source.contains(',')
        ? source.substring(source.indexOf(',') + 1)
        : source.contains(',')
        ? source.substring(source.indexOf(',') + 1)
        : source;
    try {
      return Image.memory(
        base64Decode(encoded.replaceAll(RegExp(r'\s'), '')),
        height: height,
        fit: BoxFit.contain,
      );
    } catch (_) {
      return SizedBox(height: height);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final account = app.user['account'] is Map
        ? Map<String, dynamic>.from(app.user['account'])
        : <String, dynamic>{};
    final shortcuts = [
      (
        label: l.text('coupons'),
        value: app.user['coupons'] ?? app.user['couponCount'] ?? 0,
        icon: Icons.confirmation_number_outlined,
        page: const CouponWalletPage(),
      ),
      (
        label: l.text('points'),
        value: account['integral'] ?? app.user['integral'] ?? 0,
        icon: Icons.stars_outlined,
        page: const PointsMallPage(),
      ),
      (
        label: l.text('balance'),
        value: account['balance'] ?? app.user['balance'] ?? 0,
        icon: Icons.account_balance_wallet_outlined,
        page: const BalancePage(),
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.text('memberCode'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: Card(
                margin: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 38,
                        backgroundImage:
                            app.user['avatar']?.toString().isNotEmpty == true
                            ? NetworkImage('${app.user['avatar']}')
                            : null,
                        child: app.user['avatar']?.toString().isNotEmpty == true
                            ? null
                            : const Icon(Icons.person, size: 38),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        app.user['nickname']?.toString() ?? l.text('profile'),
                        style: const TextStyle(fontSize: 18),
                      ),
                      const SizedBox(height: 20),
                      _qr(code['oneCode']?.toString()),
                      if (app.user['vipCardNum'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${l.text('membershipNumber')}: ${app.user['vipCardNum']}',
                          ),
                        ),
                      const SizedBox(height: 18),
                      _qr(code['towCode']?.toString(), height: 190),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: Text(l.text('memberCodeRefresh')),
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1),
                      Row(
                        children: [
                          for (final item in shortcuts)
                            Expanded(
                              child: InkWell(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => item.page),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: Column(
                                    children: [
                                      Icon(item.icon, size: 20),
                                      const SizedBox(height: 5),
                                      Text('${item.value}'),
                                      Text(
                                        item.label,
                                        style: const TextStyle(
                                          color: Colors.black54,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class WordCouponPage extends StatefulWidget {
  const WordCouponPage({super.key});
  @override
  State<WordCouponPage> createState() => _WordCouponPageState();
}

class _WordCouponPageState extends State<WordCouponPage> {
  final code = TextEditingController();
  Map<String, dynamic> info = {};
  bool loading = true;
  bool submitting = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      info = await AppScope.of(context).app.wordCouponInfo();
    } catch (_) {
      info = {};
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _redeem() async {
    final l = AppScope.of(context).language;
    if (code.text.trim().isEmpty) return;
    setState(() => submitting = true);
    try {
      await AppScope.of(
        context,
      ).app.redeemWordCoupon('${info['id']}', code.text.trim());
      if (!mounted) return;
      code.clear();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('success'))));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final theme =
        _parseColor(info['bg']?.toString()) ?? const Color(0xfff37c41);
    return Scaffold(
      appBar: AppBar(title: Text(l.text('couponCode'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : info['id'] == null
          ? Center(child: Text(l.text('activityEnded')))
          : Container(
              color: theme,
              width: double.infinity,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if ('${info['logo'] ?? ''}'.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: _networkImage(
                        '${info['logo']}',
                        width: double.infinity,
                        height: 220,
                      ),
                    ),
                  Card(
                    margin: const EdgeInsets.only(top: 16),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Text(
                            info['name']?.toString() ?? l.text('couponCode'),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextField(
                            controller: code,
                            textAlign: TextAlign.center,
                            decoration: InputDecoration(
                              hintText: l.text('enterCouponCode'),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: submitting ? null : _redeem,
                              child: Text(
                                submitting
                                    ? l.text('loading')
                                    : l.text('redeemCouponCode'),
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const CouponWalletPage(),
                              ),
                            ),
                            child: Text(l.text('coupons')),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if ('${info['body'] ?? ''}'.isNotEmpty)
                    Card(
                      margin: const EdgeInsets.only(top: 14),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.text('pointsRules'),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text('${info['body']}'),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class CouponRedeemCodePage extends StatefulWidget {
  const CouponRedeemCodePage({super.key});
  @override
  State<CouponRedeemCodePage> createState() => _CouponRedeemCodePageState();
}

class _CouponRedeemCodePageState extends State<CouponRedeemCodePage> {
  final code = TextEditingController();
  bool submitting = false;

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> _redeem() async {
    if (code.text.trim().isEmpty || submitting) return;
    final l = AppScope.of(context).language;
    setState(() => submitting = true);
    try {
      await AppScope.of(context).app.redeemCouponCode(code.text.trim());
      if (!mounted) return;
      code.clear();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('success'))));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('couponCode'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                size: 72,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: code,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  hintText: l.text('enterCouponCode'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: submitting ? null : _redeem,
                child: Text(
                  submitting ? l.text('loading') : l.text('redeemCouponCode'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CouponPackDetailPage extends StatefulWidget {
  const CouponPackDetailPage({super.key, required this.id});
  final String id;
  @override
  State<CouponPackDetailPage> createState() => _CouponPackDetailPageState();
}

class _CouponPackDetailPageState extends State<CouponPackDetailPage> {
  late Future<Map<String, dynamic>> future;

  @override
  void initState() {
    super.initState();
    future = AppScope.of(context).app.couponPackDetail(widget.id);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('couponPack'))),
      body: FutureBuilder<Map<String, dynamic>>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done)
            return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text(l.text('networkError')));
          final raw = snap.data?['value'] is Map
              ? snap.data!['value']
              : snap.data;
          final pack = raw is Map
              ? Map<String, dynamic>.from(raw)
              : <String, dynamic>{};
          final coupons = pack['couponList'] is List
              ? pack['couponList'] as List
              : const [];
          final soldOut = '${pack['stock'] ?? pack['num'] ?? 1}' == '0';
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              if ('${pack['image'] ?? pack['img'] ?? ''}'.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _networkImage(
                    '${pack['image'] ?? pack['img']}',
                    width: double.infinity,
                    height: 210,
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                '${pack['name'] ?? ''}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if ('${pack['price'] ?? ''}'.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    '¥${pack['price']}',
                    style: const TextStyle(
                      fontSize: 20,
                      color: Colors.deepOrange,
                    ),
                  ),
                ),
              if ('${pack['endTime'] ?? ''}'.isNotEmpty)
                Text('${l.text('validUntil')}: ${pack['endTime']}'),
              const SizedBox(height: 16),
              for (final item in coupons)
                if (item is Map)
                  Card(
                    child: ListTile(
                      title: Text(
                        '${item['name'] ?? item['coupon']?['name'] ?? ''}',
                      ),
                      subtitle: Text('${item['num'] ?? item['count'] ?? ''}'),
                    ),
                  ),
              if ('${pack['body'] ?? pack['content'] ?? ''}'.isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('${pack['body'] ?? pack['content']}'),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: null,
                child: Text(
                  soldOut ? l.text('soldOut') : l.text('paymentUnavailable'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class CouponActivityDetailPage extends StatefulWidget {
  const CouponActivityDetailPage({super.key, required this.id});
  final String id;
  @override
  State<CouponActivityDetailPage> createState() =>
      _CouponActivityDetailPageState();
}

class _CouponActivityDetailPageState extends State<CouponActivityDetailPage> {
  late Future<Map<String, dynamic>> future;
  bool claiming = false;
  @override
  void initState() {
    super.initState();
    future = AppScope.of(context).app.couponActivityDetail(widget.id);
  }

  Future<void> _claimActivity(Map<String, dynamic> activity) async {
    if (claiming) return;
    final app = AppScope.of(context).app;
    if (!app.isLoggedIn) {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      if (!mounted || !AppScope.of(context).app.isLoggedIn) return;
    }
    setState(() => claiming = true);
    final l = AppScope.of(context).language;
    try {
      await app.claimCouponActivity('${activity['id'] ?? widget.id}');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('success'))));
      await Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(name: _webSourceUrl('coupons')),
          builder: (_) => const CouponWalletPage(),
        ),
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => claiming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('couponActivities'))),
      bottomNavigationBar: FutureBuilder<Map<String, dynamic>>(
        future: future,
        builder: (context, snap) {
          final raw = snap.data?['value'] is Map
              ? snap.data!['value']
              : snap.data;
          final activity = raw is Map
              ? Map<String, dynamic>.from(raw)
              : <String, dynamic>{};
          final end = DateTime.tryParse('${activity['endTime'] ?? ''}');
          final ended = end != null && DateTime.now().isAfter(end);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                onPressed: !snap.hasData || claiming || ended
                    ? null
                    : () => _claimActivity(activity),
                child: Text(
                  claiming
                      ? l.text('loading')
                      : ended
                      ? l.text('promotionEnded')
                      : l.text('claimNow'),
                ),
              ),
            ),
          );
        },
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done)
            return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text(l.text('networkError')));
          final raw = snap.data?['value'] is Map
              ? snap.data!['value']
              : snap.data;
          final activity = raw is Map
              ? Map<String, dynamic>.from(raw)
              : <String, dynamic>{};
          final coupons = activity['couponList'] is List
              ? activity['couponList'] as List
              : const [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if ('${activity['bodyImg'] ?? ''}'.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _networkImage(
                    '${activity['bodyImg']}',
                    width: double.infinity,
                    height: 200,
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                '${activity['name'] ?? ''}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if ('${activity['startTime'] ?? ''}'.isNotEmpty ||
                  '${activity['endTime'] ?? ''}'.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    '${activity['startTime'] ?? ''} - ${activity['endTime'] ?? ''}',
                  ),
                ),
              for (final rawCoupon in coupons)
                if (rawCoupon is Map)
                  Builder(
                    builder: (context) {
                      final c = Map<String, dynamic>.from(rawCoupon);
                      final coupon = c['coupon'] is Map
                          ? Map<String, dynamic>.from(c['coupon'])
                          : c;
                      return Card(
                        child: ListTile(
                          title: Text('${coupon['name'] ?? ''}'),
                          subtitle: Text('${coupon['description'] ?? ''}'),
                          trailing: FilledButton(
                            onPressed: () async {
                              try {
                                await AppScope.of(
                                  context,
                                ).app.claimCouponActivity(
                                  '${coupon['id'] ?? c['couponId'] ?? c['id']}',
                                );
                                if (context.mounted)
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(l.text('success'))),
                                  );
                              } catch (e) {
                                if (context.mounted)
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(e.toString())),
                                  );
                              }
                            },
                            child: Text(l.text('claimCoupon')),
                          ),
                        ),
                      );
                    },
                  ),
              if ('${activity['body'] ?? ''}'.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text('${activity['body']}'),
                ),
              if ('${activity['bodyImg'] ?? ''}'.isEmpty &&
                  '${activity['image'] ?? ''}'.isNotEmpty)
                _networkImage('${activity['image']}', width: double.infinity),
            ],
          );
        },
      ),
    );
  }
}

class StoreWifiPage extends StatelessWidget {
  const StoreWifiPage({super.key});
  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final setting = app.store['storeWifiSetting'] is Map
        ? Map<String, dynamic>.from(app.store['storeWifiSetting'])
        : <String, dynamic>{};
    final ssid = '${setting['name'] ?? ''}';
    final password = '${setting['password'] ?? ''}';
    return Scaffold(
      appBar: AppBar(title: Text(l.text('storeWifi'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            margin: const EdgeInsets.all(20),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.wifi,
                    size: 72,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 20),
                  if (ssid.isEmpty)
                    Text(l.text('wifiUnavailable'))
                  else ...[
                    _WifiValue(label: l.text('wifiName'), value: ssid),
                    const SizedBox(height: 12),
                    _WifiValue(
                      label: l.text('wifiPassword'),
                      value: password,
                      copy: true,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l.text('wifiConnectHelp'),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WifiValue extends StatelessWidget {
  const _WifiValue({
    required this.label,
    required this.value,
    this.copy = false,
  });
  final String label, value;
  final bool copy;
  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(label),
    subtitle: SelectableText(value),
    trailing: copy
        ? IconButton(
            icon: const Icon(Icons.copy),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: value));
              if (context.mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(AppScope.of(context).language.text('copied')),
                  ),
                );
            },
          )
        : null,
  );
}

class CouponActivitiesPage extends StatefulWidget {
  const CouponActivitiesPage({super.key});
  @override
  State<CouponActivitiesPage> createState() => _CouponActivitiesPageState();
}

class _CouponActivitiesPageState extends State<CouponActivitiesPage> {
  bool loading = true;
  bool loadingMore = false;
  bool hasMore = true;
  int page = 1;
  int requestId = 0;
  List<dynamic> items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (loadingMore || !hasMore) return;
      setState(() => loadingMore = true);
    } else {
      requestId++;
      setState(() {
        loading = true;
        loadingMore = false;
        hasMore = true;
        page = 1;
        items = [];
      });
    }
    final request = requestId;
    final requestedPage = page;
    try {
      final result = await AppScope.of(context).app.pagedData(
        'couponActivity',
        query: {'page': requestedPage, 'size': 10},
      );
      if (!mounted || request != requestId) return;
      final next = _pageList(result);
      items = [...items, ...next];
      hasMore = next.length >= 10;
      page = requestedPage + 1;
    } catch (_) {
      if (!more) items = [];
    }
    if (mounted && request == requestId) {
      setState(() {
        loading = false;
        loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('couponActivities'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? Center(child: Text(l.text('noMore')))
          : NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.extentAfter < 180) {
                  _load(more: true);
                }
                return false;
              },
              child: ListView.builder(
                itemCount: items.length + (hasMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i >= items.length) {
                    if (!loadingMore) _load(more: true);
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final activity = Map<String, dynamic>.from(items[i] as Map);
                  return Card(
                    margin: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openSourceRoute(
                        context,
                        'couponActivityDetail',
                        id: '${activity['id'] ?? ''}',
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if ('${activity['logo'] ?? ''}'.isNotEmpty)
                            _networkImage(
                              '${activity['logo']}',
                              width: double.infinity,
                              height: 150,
                            ),
                          ListTile(
                            title: Text(activity['name']?.toString() ?? ''),
                            subtitle: Text(
                              '${activity['startTime'] ?? ''} - ${activity['endTime'] ?? ''}',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class CouponGiftReceivePage extends StatefulWidget {
  const CouponGiftReceivePage({super.key, required this.id});
  final String id;
  @override
  State<CouponGiftReceivePage> createState() => _CouponGiftReceivePageState();
}

class _CouponGiftReceivePageState extends State<CouponGiftReceivePage> {
  Map<String, dynamic> gift = {};
  bool loading = true;
  bool receiving = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      gift = await AppScope.of(context).app.couponGiftDetail(widget.id);
    } catch (_) {
      gift = {};
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _receive() async {
    final l = AppScope.of(context).language;
    if (!AppScope.of(context).app.isLoggedIn) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      if (!mounted || !AppScope.of(context).app.isLoggedIn) return;
    }
    setState(() => receiving = true);
    try {
      await AppScope.of(context).app.receiveCouponGift('${gift['id']}');
      await _load();
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('couponGiftReceived'))));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => receiving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final coupon = gift['coupon'] is Map
        ? Map<String, dynamic>.from(gift['coupon'])
        : <String, dynamic>{};
    final sender = gift['member'] is Map
        ? Map<String, dynamic>.from(gift['member'])
        : <String, dynamic>{};
    final received = gift['state'] == 1 || gift['state'] == '1';
    return Scaffold(
      appBar: AppBar(title: Text(l.text('couponGift'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : gift.isEmpty
          ? Center(child: Text(l.text('activityEnded')))
          : Center(
              child: Card(
                margin: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (sender['avatar']?.toString().isNotEmpty == true)
                        CircleAvatar(
                          backgroundImage: NetworkImage('${sender['avatar']}'),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        sender['nickname']?.toString() ?? '',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        coupon['name']?.toString() ?? '',
                        style: const TextStyle(fontSize: 22),
                      ),
                      if (coupon['startSwitch'] == 1)
                        Text(
                          '${l.text('minimumSpend')} ¥${coupon['startMoney'] ?? 0}',
                        ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: received || receiving ? null : _receive,
                        child: Text(
                          received
                              ? l.text('couponGiftReceived')
                              : l.text('receiveCouponGift'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class CouponGiftRecordsPage extends StatefulWidget {
  const CouponGiftRecordsPage({super.key});
  @override
  State<CouponGiftRecordsPage> createState() => _CouponGiftRecordsPageState();
}

class _CouponGiftRecordsPageState extends State<CouponGiftRecordsPage> {
  int tab = 0;
  bool loading = true;
  List<dynamic> items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final result = await AppScope.of(
        context,
      ).app.couponGiftRecords(tab == 0 ? 'giveing' : 'receive');
      items = _pageList(result);
    } catch (_) {
      items = [];
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _cancel(String id) async {
    final l = AppScope.of(context).language;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l.text('cancelGiftConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.text('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.text('confirm')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AppScope.of(context).app.cancelCouponGift(id);
      await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('giftRecords'))),
      body: Column(
        children: [
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, label: Text(l.text('giving'))),
              ButtonSegment(value: 1, label: Text(l.text('gifted'))),
            ],
            selected: {tab},
            onSelectionChanged: (v) {
              setState(() => tab = v.first);
              _load();
            },
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                ? Center(child: Text(l.text('noMore')))
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final item = Map<String, dynamic>.from(items[i] as Map);
                      final coupon = item['coupon'] is Map
                          ? Map<String, dynamic>.from(item['coupon'])
                          : <String, dynamic>{};
                      return ListTile(
                        title: Text(coupon['name']?.toString() ?? ''),
                        subtitle: Text('${item['created_at'] ?? ''}'),
                        trailing: tab == 0
                            ? TextButton(
                                onPressed: () => _cancel('${item['id']}'),
                                child: Text(l.text('cancelGift')),
                              )
                            : Text('${item['updated_at'] ?? ''}'),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class CouponWalletPage extends StatefulWidget {
  const CouponWalletPage({
    super.key,
    this.initialTab = 0,
    this.historyMode = false,
  });
  final int initialTab;
  final bool historyMode;
  @override
  State<CouponWalletPage> createState() => _CouponWalletPageState();
}

class _CouponWalletPageState extends State<CouponWalletPage> {
  late int tab = widget.initialTab;
  bool loading = true;
  bool loadingMore = false;
  bool hasMore = true;
  int page = 1;
  int requestId = 0;
  List<dynamic> items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (loadingMore || !hasMore) return;
      setState(() => loadingMore = true);
    } else {
      requestId++;
      setState(() {
        loading = true;
        loadingMore = false;
        hasMore = true;
        page = 1;
        items = [];
      });
    }
    final request = requestId;
    final requestedPage = page;
    try {
      final states = widget.historyMode
          ? const ['use', 'overdue']
          : const ['normal', 'use', 'overdue'];
      final state = states[tab.clamp(0, states.length - 1)];
      final data = await AppScope.of(context).app.pagedData(
        'my/coupon',
        query: {'state': state, 'page': requestedPage, 'size': 10},
      );
      if (!mounted || request != requestId) return;
      final next = _pageList(data);
      items = [...items, ...next];
      hasMore = next.length >= 10;
      page = requestedPage + 1;
    } catch (_) {
      if (!more) items = [];
    }
    if (mounted && request == requestId) {
      setState(() {
        loading = false;
        loadingMore = false;
      });
    }
  }

  Future<void> _giftCoupon(String couponId, String name) async {
    final l = AppScope.of(context).language;
    try {
      await AppScope.of(context).app.createCouponGift(couponId);
      final webUrl = kIsWeb ? Uri.base : Uri.tryParse(customerWebUrl);
      final link = webUrl == null || webUrl.scheme.isEmpty
          ? ''
          : webUrl
                .replace(
                  queryParameters: {
                    ...webUrl.queryParameters..remove('couponGiftId'),
                    'couponGiftId': couponId,
                  },
                )
                .toString();
      if (link.isNotEmpty) {
        await SharePlus.instance.share(
          ShareParams(text: name, uri: Uri.parse(link)),
        );
      } else {
        await Clipboard.setData(ClipboardData(text: couponId));
        if (mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l.text('giftLinkCopied'))));
      }
      await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _showCouponQr(String couponId) async {
    final l = AppScope.of(context).language;
    final future = AppScope.of(context).app.couponQrCode(couponId);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l.text('couponCode'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              FutureBuilder<String>(
                future: future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const SizedBox.square(
                      dimension: 220,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError ||
                      snapshot.data == null ||
                      snapshot.data!.isEmpty) {
                    return SizedBox(
                      height: 220,
                      child: Center(child: Text(l.text('networkError'))),
                    );
                  }
                  return _couponQrImage(snapshot.data!, 220);
                },
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l.text('close')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final tabLabels = widget.historyMode
        ? [l.text('usedCoupons'), l.text('expiredCoupons')]
        : [
            l.text('availableCoupons'),
            l.text('usedCoupons'),
            l.text('expiredCoupons'),
          ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l.text(widget.historyMode ? 'couponHistoryTitle' : 'coupons'),
        ),
        actions: [
          if (!widget.historyMode)
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  settings: RouteSettings(
                    name: _webSourceUrl('couponActivities'),
                  ),
                  builder: (_) => const CouponActivitiesPage(),
                ),
              ),
              child: Text(l.text('couponCenter')),
            ),
        ],
      ),
      bottomNavigationBar: widget.historyMode
          ? null
          : SafeArea(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CouponWalletPage(
                              initialTab: 1,
                              historyMode: true,
                            ),
                          ),
                        ),
                        child: Text(l.text('expiredCoupons')),
                      ),
                    ),
                    const SizedBox(
                      height: 22,
                      child: VerticalDivider(width: 1),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CouponGiftRecordsPage(),
                          ),
                        ),
                        child: Text(l.text('giftRecords')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: Column(
        children: [
          Material(
            color: Colors.white,
            child: SizedBox(
              height: 46,
              child: Row(
                children: [
                  for (var i = 0; i < tabLabels.length; i++)
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          if (tab == i) return;
                          setState(() => tab = i);
                          _load();
                        },
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Text(
                              tabLabels[i],
                              style: TextStyle(
                                color: Colors.black,
                                fontWeight: tab == i
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                fontSize: 15,
                              ),
                            ),
                            if (tab == i)
                              Positioned(
                                bottom: 0,
                                child: Container(
                                  width: 42,
                                  height: 2,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                ? Center(child: Text(l.text('noCoupons')))
                : RefreshIndicator(
                    onRefresh: () => _load(),
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: items.length + (hasMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= items.length) {
                          if (!loadingMore) _load(more: true);
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final item = Map<String, dynamic>.from(items[index]);
                        final coupon = item['coupon'] is Map
                            ? Map<String, dynamic>.from(item['coupon'])
                            : item;
                        final rule = coupon['rule'] is Map
                            ? Map<String, dynamic>.from(coupon['rule'])
                            : <String, dynamic>{};
                        final type = '${coupon['type'] ?? ''}';
                        final offer = type == '2'
                            ? '${rule['discount'] ?? ''}${l.text('discountUnit')}'
                            : type == '3'
                            ? l.text('exchangeCoupon')
                            : '¥${rule['money'] ?? 0}';
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 82,
                                  child: Column(
                                    children: [
                                      Text(
                                        offer,
                                        style: const TextStyle(
                                          fontSize: 22,
                                          color: Color(0xffd94b42),
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        coupon['startSwitch'] == 1
                                            ? '${l.text('minimumSpend')} ¥${coupon['startMoney'] ?? 0}'
                                            : l.text('noThreshold'),
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        coupon['name']?.toString() ?? '',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${item['startTime'] ?? coupon['startTime'] ?? ''}  ${item['endTime'] ?? coupon['endTime'] ?? ''}',
                                        style: const TextStyle(
                                          color: Colors.black54,
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (item['num'] != null)
                                        Text('×${item['num']}'),
                                      if (!widget.historyMode &&
                                          ((tab == 0 &&
                                                  coupon['regiftSwitch'] ==
                                                      1) ||
                                              _selectionFlag(
                                                coupon['verificationSwitch'],
                                              )))
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (!widget.historyMode &&
                                                  _selectionFlag(
                                                    coupon['verificationSwitch'],
                                                  ))
                                                IconButton(
                                                  tooltip: l.text('couponCode'),
                                                  onPressed: () =>
                                                      _showCouponQr(
                                                        '${item['id']}',
                                                      ),
                                                  icon: const Icon(
                                                    Icons.qr_code_2,
                                                  ),
                                                ),
                                              if (!widget.historyMode &&
                                                  tab == 0 &&
                                                  coupon['regiftSwitch'] == 1)
                                                TextButton.icon(
                                                  onPressed: () => _giftCoupon(
                                                    '${item['id']}',
                                                    coupon['name']
                                                            ?.toString() ??
                                                        '',
                                                  ),
                                                  icon: const Icon(
                                                    Icons
                                                        .card_giftcard_outlined,
                                                    size: 18,
                                                  ),
                                                  label: Text(
                                                    l.text('giftRecords'),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class CouponCenterPage extends StatefulWidget {
  const CouponCenterPage({super.key});
  @override
  State<CouponCenterPage> createState() => _CouponCenterPageState();
}

class _CouponCenterPageState extends State<CouponCenterPage> {
  bool loading = true;
  bool loadingMore = false;
  bool hasMore = true;
  int page = 1;
  List<dynamic> items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (loadingMore || !hasMore) return;
      setState(() => loadingMore = true);
    } else {
      setState(() {
        loading = true;
        loadingMore = false;
        hasMore = true;
        page = 1;
        items = [];
      });
    }
    try {
      final result = await AppScope.of(
        context,
      ).app.pagedData('coupon', query: {'page': page, 'size': 10});
      final next = _pageList(result);
      items = [...items, ...next];
      hasMore = next.length >= 10;
      page++;
    } catch (_) {
      if (!more) items = [];
    }
    if (mounted) {
      setState(() {
        loading = false;
        loadingMore = false;
      });
    }
  }

  Future<void> _claim(String id) async {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    if (!app.isLoggedIn) {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      if (!mounted || !AppScope.of(context).app.isLoggedIn) return;
    }
    try {
      await app.claimCoupon(id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('success'))));
      _load();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('networkError'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('couponCenter'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? Center(child: Text(l.text('noneAvailable')))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length + (hasMore ? 1 : 0),
              itemBuilder: (context, i) {
                if (i >= items.length) {
                  if (!loadingMore) _load(more: true);
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final c = Map<String, dynamic>.from(items[i]);
                final rule = c['rule'] is Map
                    ? Map<String, dynamic>.from(c['rule'])
                    : <String, dynamic>{};
                return Card(
                  child: ListTile(
                    title: Text(c['name']?.toString() ?? ''),
                    subtitle: Text(
                      c['startSwitch'] == 1
                          ? '${l.text('minimumSpend')} ¥${c['startMoney'] ?? 0}'
                          : l.text('noThreshold'),
                    ),
                    leading: Text(
                      c['type'] == 2
                          ? '${rule['discount'] ?? ''}${l.text('discountUnit')}'
                          : '¥${rule['money'] ?? 0}',
                    ),
                    trailing: FilledButton(
                      onPressed: () => _claim('${c['id']}'),
                      child: Text(l.text('claimCoupon')),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class PointsPage extends StatefulWidget {
  const PointsPage({super.key});
  @override
  State<PointsPage> createState() => _PointsPageState();
}

class _PointsPageState extends State<PointsPage> {
  bool loading = true;
  bool loadingMore = false;
  bool hasMore = true;
  int page = 1;
  List<dynamic> items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (loadingMore || !hasMore) return;
      setState(() => loadingMore = true);
    } else {
      setState(() {
        loading = true;
        page = 1;
        hasMore = true;
        items = [];
      });
    }
    try {
      final app = AppScope.of(context).app;
      final result = await app.pagedData(
        'integralLog',
        query: {'page': page, 'size': 10},
      );
      final next = _pageList(result);
      items = [...items, ...next];
      hasMore = next.length >= 10;
      page++;
    } catch (_) {
      if (!more) items = [];
    }
    if (mounted) {
      setState(() {
        loading = false;
        loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('pointsHistory'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? SourceDefaultEmptyState(
              imageIndex: 7,
              message: l.text('noPointsHistory'),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(top: 15),
              itemCount: items.length + (hasMore ? 1 : 0),
              itemBuilder: (context, i) {
                if (i >= items.length) {
                  if (!loadingMore) _load(more: true);
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final row = Map<String, dynamic>.from(items[i]);
                final positive = '${row['type']}' == '1';
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      bottom: BorderSide(color: Color(0xffeff3f6)),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              row['behaviorFormat']?.toString() ??
                                  row['notes']?.toString() ??
                                  '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${positive ? '+' : '-'}${row['value'] ?? 0}',
                            style: TextStyle(
                              color: positive
                                  ? const Color(0xffff4400)
                                  : const Color(0xfff56c6c),
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${row['notes'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Text(
                            '${row['created_at'] ?? ''}',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class PointsMallPage extends StatefulWidget {
  const PointsMallPage({super.key});
  @override
  State<PointsMallPage> createState() => _PointsMallPageState();
}

class _PointsMallPageState extends State<PointsMallPage> {
  bool loading = true;
  List<dynamic> categories = [];
  List<dynamic> goods = [];
  String categoryId = '0';
  int page = 1;
  int _listRequest = 0;
  bool hasMore = true;
  bool loadingMore = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final app = AppScope.of(context).app;
      final categoryData = await app.pagedData(
        'pointsMallClassification',
        query: {'pageNo': 1, 'pageSize': 999},
      );
      categories = [
        {'id': 0, 'name': AppScope.of(context).language.text('all')},
        ..._pageList(categoryData),
      ];
      await _loadGoods(reset: true);
    } catch (_) {
      goods = [];
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _selectCategory(String id) async {
    if (id == categoryId) return;
    categoryId = id;
    setState(() => loading = true);
    await _loadGoods(reset: true);
    if (mounted) setState(() => loading = false);
  }

  Future<void> _loadGoods({bool reset = false}) async {
    if (reset) {
      _listRequest++;
      page = 1;
      goods = [];
      hasMore = true;
      loadingMore = false;
    }
    if (loadingMore || !hasMore) return;
    final request = _listRequest;
    loadingMore = true;
    try {
      final data = await AppScope.of(context).app.pagedData(
        'pointsMall',
        query: {
          'page': page,
          'size': 10,
          'type_id': categoryId == '0' ? '' : categoryId,
        },
      );
      final rows = _pageList(data);
      if (request != _listRequest) return;
      goods = [...goods, ...rows];
      page++;
      hasMore = rows.length >= 10;
    } catch (_) {
      if (request == _listRequest) hasMore = false;
    } finally {
      if (request == _listRequest) {
        loadingMore = false;
        if (mounted) setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final account = app.user['account'] is Map
        ? Map<String, dynamic>.from(app.user['account'])
        : <String, dynamic>{};
    final currentPoints = app.isLoggedIn
        ? account['integral'] ?? app.user['integral'] ?? 0
        : 0;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('pointsMall'))),
      bottomNavigationBar: _sourceTabBar(
        context,
        currentRoute: 'pages/my/integral/shop-index',
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  color: Theme.of(context).colorScheme.primary,
                  padding: const EdgeInsets.fromLTRB(15, 20, 15, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.stars,
                            color: Colors.white,
                            size: 25,
                          ),
                          const SizedBox(width: 14),
                          Text(
                            '$currentPoints',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          for (final entry in [
                            ('pointsMallOrders', l.text('redeemHistory')),
                            ('points', l.text('pointsHistory')),
                            ('infoContent', l.text('pointsRules')),
                          ])
                            Expanded(
                              child: InkWell(
                                onTap: () {
                                  if (entry.$1 == 'infoContent') {
                                    _openLayoutLink(
                                      context,
                                      '/pages/my/other/gywm?t=${Uri.encodeQueryComponent(l.text('pointsRules'))}&p=4',
                                      app.isLoggedIn,
                                    );
                                  } else if (entry.$1 == 'pointsMallOrders') {
                                    _openSourceRoute(context, entry.$1);
                                  } else {
                                    _openSourceRoute(context, entry.$1);
                                  }
                                },
                                child: Container(
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    border: entry.$1 == 'infoContent'
                                        ? null
                                        : const Border(
                                            right: BorderSide(
                                              color: Colors.white54,
                                            ),
                                          ),
                                  ),
                                  child: Text(
                                    entry.$2,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 50,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final raw in categories)
                        Builder(
                          builder: (context) {
                            final item = Map<String, dynamic>.from(raw);
                            final id = '${item['id'] ?? 0}';
                            final selected = id == categoryId;
                            final active = Theme.of(
                              context,
                            ).colorScheme.primary;
                            return InkWell(
                              onTap: () => _selectCategory(id),
                              child: SizedBox(
                                width: 100,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Center(
                                        child: Text(
                                          item['name']?.toString() ?? '',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: selected
                                                ? active
                                                : Colors.black87,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      height: 2,
                                      width: 42,
                                      color: selected
                                          ? active
                                          : Colors.transparent,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: goods.isEmpty
                      ? SourceDefaultEmptyState(
                          imageIndex: 7,
                          message: l.text('noRedeemItems'),
                        )
                      : NotificationListener<ScrollNotification>(
                          onNotification: (notification) {
                            if (notification.metrics.extentAfter < 240 &&
                                hasMore &&
                                !loadingMore) {
                              _loadGoods();
                            }
                            return false;
                          },
                          child: GridView.builder(
                            padding: const EdgeInsets.all(12),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  childAspectRatio: .72,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                ),
                            itemCount: goods.length + (hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= goods.length) {
                                return const Center(
                                  child: CircularProgressIndicator(),
                                );
                              }
                              final item = Map<String, dynamic>.from(
                                goods[index],
                              );
                              return Card(
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      settings: RouteSettings(
                                        name: _webSourceUrl(
                                          'pointsMallProduct',
                                          id: '${item['id']}',
                                        ),
                                      ),
                                      builder: (_) => PointsMallProductPage(
                                        id: '${item['id']}',
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            _networkImage(
                                              '${item['icon'] ?? item['logo'] ?? item['image'] ?? ''}',
                                              width: double.infinity,
                                            ),
                                            if ('${item['hot_switch'] ?? 0}' ==
                                                '1')
                                              Align(
                                                alignment: Alignment.topRight,
                                                child: Container(
                                                  margin: const EdgeInsets.all(
                                                    5,
                                                  ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xffe85757,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          5,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    l.text('popular'),
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item['name']?.toString() ?? '',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                if ((double.tryParse(
                                                          '${item['integral'] ?? item['points'] ?? 0}',
                                                        ) ??
                                                        0) >
                                                    0)
                                                  Text(
                                                    '${item['integral'] ?? item['points']} ${l.text('points')}',
                                                    style: TextStyle(
                                                      color: Theme.of(
                                                        context,
                                                      ).colorScheme.primary,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                if ((double.tryParse(
                                                          '${item['money'] ?? 0}',
                                                        ) ??
                                                        0) >
                                                    0) ...[
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '+ ${item['money']} ${l.text('currencyUnit')}',
                                                    style: const TextStyle(
                                                      color: Color(0xff999999),
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${l.text('stockPrefix')} ${item['stock'] ?? 0} ${l.text('stockUnit')}',
                                              style: const TextStyle(
                                                color: Color(0xff999999),
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}

double _pointsMallCashDue(
  Map<String, dynamic> pay,
  Map<String, dynamic> order,
  Map<String, dynamic> goods,
) {
  double amount(dynamic value) => double.tryParse('$value') ?? 0;
  final delivery = amount(
    order['deliveryMoney'] ?? order['delivery_fee'] ?? goods['delivery_fee'],
  );
  final totals = [
    amount(pay['money']),
    amount(order['money']) + delivery,
    amount(goods['money']) + delivery,
  ];
  return totals.reduce((left, right) => left > right ? left : right);
}

class PointsMallProductPage extends StatefulWidget {
  const PointsMallProductPage({super.key, required this.id});
  final String id;
  @override
  State<PointsMallProductPage> createState() => _PointsMallProductPageState();
}

class _PointsMallProductPageState extends State<PointsMallProductPage> {
  bool loading = true;
  Map<String, dynamic> item = {};
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      item = await AppScope.of(context).app.api.get('pointsMall/${widget.id}');
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _redeem() async {
    final l = AppScope.of(context).language;
    try {
      final api = AppScope.of(context).app.api;
      if ('${item['product_type'] ?? 0}' == '1') {
        final rawChannels = item['deliveryChannel'];
        final channels = rawChannels is List
            ? rawChannels
                  .map((value) => int.tryParse('$value') ?? 0)
                  .where((value) => value > 0)
                  .toList()
            : <int>[];
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PointsMallCheckoutPage(
              goodsId: widget.id,
              supportedChannels: channels,
            ),
          ),
        );
        return;
      }
      final currentPreview = await api.get(
        'pointsMall/checkout',
        query: {'goodsId': widget.id},
      );
      final pay = currentPreview['pay'] is Map
          ? Map<String, dynamic>.from(currentPreview['pay'])
          : <String, dynamic>{};
      final order = currentPreview['order'] is Map
          ? Map<String, dynamic>.from(currentPreview['order'])
          : <String, dynamic>{};
      final cashDue = _pointsMallCashDue(pay, order, item);
      if (cashDue > 0) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l.text('paymentUnavailable'))));
        }
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l.text('confirm')),
          content: Text(
            '${item['name'] ?? ''}\n${item['integral'] ?? 0} ${l.text('points')}${(double.tryParse('${item['money'] ?? 0}') ?? 0) > 0 ? ' + ¥${item['money']}' : ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l.text('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l.text('redeem')),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      final orderSn = '${pay['orderSn'] ?? order['orderSn'] ?? ''}';
      if (orderSn.isEmpty) throw StateError(l.text('networkError'));
      await api.post('pointsMall');
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          settings: RouteSettings(
            name: _webSourceUrl('pointsMallOrders', id: orderSn),
          ),
          builder: (_) => PointsMallOrdersPage(orderSn: orderSn),
        ),
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('networkError'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final hasCashPrice = (double.tryParse('${item['money'] ?? 0}') ?? 0) > 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(item['name']?.toString() ?? l.text('pointsMall')),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _networkImage(
                  '${item['icon'] ?? item['logo'] ?? item['image'] ?? ''}',
                  height: 260,
                  width: double.infinity,
                ),
                const SizedBox(height: 16),
                Text(
                  item['name']?.toString() ?? '',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${item['integral'] ?? item['points'] ?? 0} ${l.text('points')}',
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${l.text('salesPrefix')}: ${item['sales'] ?? 0}'),
                    Text('${l.text('stockPrefix')}: ${item['stock'] ?? 0}'),
                  ],
                ),
                if ((double.tryParse('${item['money'] ?? 0}') ?? 0) > 0)
                  Text(
                    '¥${item['money']}',
                    style: const TextStyle(
                      fontSize: 20,
                      color: Color(0xffd94b42),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if ((double.tryParse('${item['original_price'] ?? 0}') ?? 0) >
                    0)
                  Text(
                    '${l.text('originalPrice')}: ¥${item['original_price']}',
                  ),
                const SizedBox(height: 14),
                Text(
                  l.text('productDetails'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (item['body'] != null) Text('${item['body']}'),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: hasCashPrice ? null : _redeem,
                  child: Text(
                    hasCashPrice
                        ? l.text('paymentUnavailable')
                        : l.text('redeem'),
                  ),
                ),
              ],
            ),
    );
  }
}

class PointsMallOrderDetailPage extends StatefulWidget {
  const PointsMallOrderDetailPage({super.key, required this.orderSn});
  final String orderSn;
  @override
  State<PointsMallOrderDetailPage> createState() =>
      _PointsMallOrderDetailPageState();
}

class _PointsMallOrderDetailPageState extends State<PointsMallOrderDetailPage> {
  bool loading = true;
  Map<String, dynamic> order = {};
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      order = await AppScope.of(
        context,
      ).app.api.get('pointsMallOrder/${widget.orderSn}');
    } catch (_) {
      order = {};
    }
    if (mounted) setState(() => loading = false);
  }

  Widget _line(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 122,
          child: Text(title, style: const TextStyle(color: Colors.black54)),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final goods = order['goods'] is Map
        ? Map<String, dynamic>.from(order['goods'])
        : <String, dynamic>{};
    final address = order['address'] is Map
        ? Map<String, dynamic>.from(order['address'])
        : <String, dynamic>{};
    final store = order['store'] is Map
        ? Map<String, dynamic>.from(order['store'])
        : <String, dynamic>{};
    final state = '${order['state'] ?? ''}';
    final type = '${order['diningType'] ?? 0}';
    final verificationCode = '${order['verificationCode'] ?? ''}';
    final verificationUri = Uri.tryParse(verificationCode);
    return Scaffold(
      appBar: AppBar(title: Text(l.text('orderDetail'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : order.isEmpty
          ? Center(child: Text(l.text('noOrders')))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _pointsMallStatus(l, state, type),
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (order['qrCode'] != null &&
                            '${order['qrCode']}'.isNotEmpty &&
                            type == '2')
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${l.text('pickupCode')}: ${order['qrCode']}',
                                    style: const TextStyle(fontSize: 18),
                                  ),
                                ),
                                if (state == '2')
                                  IconButton(
                                    onPressed: () => showDialog<void>(
                                      context: context,
                                      builder: (dialogContext) => Dialog(
                                        child: Padding(
                                          padding: const EdgeInsets.all(20),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (verificationUri != null &&
                                                  (verificationUri.scheme ==
                                                          'http' ||
                                                      verificationUri.scheme ==
                                                          'https'))
                                                _networkImage(
                                                  verificationCode,
                                                  width: 180,
                                                  height: 180,
                                                  fit: BoxFit.contain,
                                                )
                                              else
                                                Container(
                                                  width: 220,
                                                  height: 120,
                                                  alignment: Alignment.center,
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xfff5f5f5,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: SelectableText(
                                                    verificationCode.isEmpty
                                                        ? '${order['qrCode']}'
                                                        : verificationCode,
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      fontSize: 26,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      letterSpacing: 2,
                                                    ),
                                                  ),
                                                ),
                                              const SizedBox(height: 12),
                                              Text(l.text('pickupCode')),
                                              const SizedBox(height: 8),
                                              TextButton(
                                                onPressed: () => Navigator.pop(
                                                  dialogContext,
                                                ),
                                                child: Text(l.text('close')),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    icon: const Icon(Icons.qr_code_2),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (type == '1' && address.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.text('shippingAddress'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${address['contact'] ?? ''} (${address['call'] ?? ''})   ${address['mobile'] ?? ''}',
                          ),
                          Text(
                            '${address['address'] ?? ''} ${address['description'] ?? ''}',
                          ),
                        ],
                      ),
                    ),
                  ),
                if (type == '2' && store.isNotEmpty)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.store_outlined),
                      title: Text(l.text('pickupStore')),
                      subtitle: Text(
                        '${store['contact'] ?? ''} ${store['storeMobile'] ?? ''}\n${store['name'] ?? ''}\n${store['address'] ?? ''}',
                      ),
                    ),
                  ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              width: 78,
                              height: 78,
                              child: _networkImage(
                                '${goods['icon'] ?? ''}',
                                width: 78,
                                height: 78,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    goods['name']?.toString() ?? '',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${goods['integral'] ?? 0} ${l.text('points')}${(double.tryParse('${goods['money'] ?? 0}') ?? 0) > 0 ? ' + ¥${goods['money']}' : ''}',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 28),
                        _line(l.text('purchaseQuantity'), '×1'),
                        _line(
                          l.text('productType'),
                          '${goods['product_type'] ?? ''}',
                        ),
                        if ('${goods['product_type'] ?? ''}' == '1')
                          _line(
                            l.text('deliveryType'),
                            type == '1'
                                ? l.text('courierDelivery')
                                : l.text('storePickup'),
                          ),
                        _line(
                          l.text('paymentAmount'),
                          '${order['points'] ?? goods['integral'] ?? 0} ${l.text('points')}${(double.tryParse('${order['money'] ?? 0}') ?? 0) > 0 ? ' + ¥${order['money']}' : ''}',
                        ),
                        if ((double.tryParse(
                                  '${order['deliveryMoney'] ?? 0}',
                                ) ??
                                0) >
                            0)
                          _line(
                            l.text('deliveryFee'),
                            '¥${order['deliveryMoney']}',
                          ),
                      ],
                    ),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.text('orderInfo'),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        _line(
                          l.text('orderNumber'),
                          '${order['orderSn'] ?? widget.orderSn}',
                        ),
                        if ('${order['payTime'] ?? ''}'.isNotEmpty)
                          _line(l.text('payTime'), '${order['payTime']}'),
                        if ('${order['deliveryName'] ?? ''}'.isNotEmpty)
                          _line(
                            l.text('deliveryCompany'),
                            '${order['deliveryName']}',
                          ),
                        if ('${order['deliverySn'] ?? ''}'.isNotEmpty)
                          _line(
                            l.text('trackingNumber'),
                            '${order['deliverySn']}',
                          ),
                        if (order['orderIndex'] is Map)
                          _line(
                            l.text('paymentMethod'),
                            '${order['orderIndex']['payTypeFormat'] ?? ''}',
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class PointsMallCheckoutPage extends StatefulWidget {
  const PointsMallCheckoutPage({
    super.key,
    required this.goodsId,
    required this.supportedChannels,
    this.initialDiningType,
  });
  final String goodsId;
  final List<int> supportedChannels;
  final int? initialDiningType;
  @override
  State<PointsMallCheckoutPage> createState() => _PointsMallCheckoutPageState();
}

class _PointsMallCheckoutPageState extends State<PointsMallCheckoutPage> {
  bool loading = true, submitting = false;
  late int diningType =
      widget.supportedChannels.contains(widget.initialDiningType)
      ? widget.initialDiningType!
      : widget.supportedChannels.isEmpty
      ? 0
      : widget.supportedChannels.first;
  List<dynamic> addresses = [];
  Map<String, dynamic>? selectedAddress;
  Map<String, dynamic> preview = {};
  late final TextEditingController mobile;

  @override
  void initState() {
    super.initState();
    mobile = TextEditingController(
      text: AppScope.of(context).app.user['mobile']?.toString() ?? '',
    );
    _load();
  }

  @override
  void dispose() {
    mobile.dispose();
    super.dispose();
  }

  double _cashDue(
    Map<String, dynamic> pay,
    Map<String, dynamic> order,
    Map<String, dynamic> goods,
  ) {
    return _pointsMallCashDue(pay, order, goods);
  }

  Future<void> _load() async {
    try {
      final app = AppScope.of(context).app;
      if (widget.supportedChannels.contains(1)) {
        addresses = await app.addressBook();
        if (addresses.isNotEmpty)
          selectedAddress = Map<String, dynamic>.from(addresses.first as Map);
      }
      await _refresh();
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _refresh() async {
    final app = AppScope.of(context).app;
    preview = await app.api.get(
      'pointsMall/checkout',
      query: {
        'goodsId': widget.goodsId,
        'storeId': app.storeId,
        'diningType': diningType,
        if (mobile.text.trim().isNotEmpty) 'mobile': mobile.text.trim(),
        'addressId': diningType == 1 && selectedAddress != null
            ? selectedAddress!['id']
            : null,
      },
    );
    if (mounted) setState(() {});
  }

  Future<void> _chooseAddress() async {
    final chosen = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AddressBookPage(selectionMode: true, initialAddresses: addresses),
      ),
    );
    if (chosen != null) {
      setState(() => selectedAddress = chosen);
      await _refresh();
    }
  }

  Future<void> _chooseStore() async {
    final selected = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: _webSourceUrl('selectStore')),
        builder: (_) => const StoreSelectPage(),
      ),
    );
    if (selected == true) await _refresh();
  }

  Future<void> _submit() async {
    final l = AppScope.of(context).language;
    if (diningType == 1 && selectedAddress == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('selectAddressTip'))));
      return;
    }
    final app = AppScope.of(context).app;
    if (diningType == 2 && app.storeId.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('selectStore'))));
      return;
    }
    setState(() => submitting = true);
    try {
      await _refresh();
      final pay = preview['pay'] is Map
          ? Map<String, dynamic>.from(preview['pay'])
          : <String, dynamic>{};
      final order = preview['order'] is Map
          ? Map<String, dynamic>.from(preview['order'])
          : <String, dynamic>{};
      final goods = preview['goods'] is Map
          ? Map<String, dynamic>.from(preview['goods'])
          : <String, dynamic>{};
      final cashDue = _cashDue(pay, order, goods);
      if (cashDue > 0) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('paymentUnavailable'))));
        return;
      }
      final orderSn = '${pay['orderSn'] ?? order['orderSn'] ?? ''}';
      if (orderSn.isEmpty) throw StateError(l.text('networkError'));
      await AppScope.of(context).app.api.post(
        'pointsMall',
        data: {
          'goodsId': widget.goodsId,
          'storeId': AppScope.of(context).app.storeId,
          'diningType': diningType,
          if (mobile.text.trim().isNotEmpty) 'mobile': mobile.text.trim(),
          if (diningType == 1 && selectedAddress != null)
            'addressId': selectedAddress!['id'],
        },
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          settings: RouteSettings(
            name: _webSourceUrl('pointsMallOrderDetail', id: orderSn),
          ),
          builder: (_) => PointsMallOrderDetailPage(orderSn: orderSn),
        ),
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final goods = preview['goods'] is Map
        ? Map<String, dynamic>.from(preview['goods'])
        : <String, dynamic>{};
    final order = preview['order'] is Map
        ? Map<String, dynamic>.from(preview['order'])
        : <String, dynamic>{};
    final cashDue = _cashDue(
      preview['pay'] is Map
          ? Map<String, dynamic>.from(preview['pay'])
          : <String, dynamic>{},
      order,
      goods,
    );
    final supported = widget.supportedChannels;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('confirmOrder'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (supported.length > 1)
                  SegmentedButton<int>(
                    segments: [
                      if (supported.contains(1))
                        ButtonSegment(
                          value: 1,
                          label: Text(l.text('courierDelivery')),
                        ),
                      if (supported.contains(2))
                        ButtonSegment(
                          value: 2,
                          label: Text(l.text('storePickup')),
                        ),
                    ],
                    selected: {diningType},
                    onSelectionChanged: (v) async {
                      setState(() => diningType = v.first);
                      await _refresh();
                    },
                  ),
                if (diningType == 1)
                  Card(
                    child: ListTile(
                      onTap: _chooseAddress,
                      leading: const Icon(Icons.location_on_outlined),
                      title: Text(l.text('shippingAddress')),
                      subtitle: selectedAddress == null
                          ? Text(l.text('selectAddressTip'))
                          : Text(
                              '${selectedAddress!['contact'] ?? ''} ${selectedAddress!['mobile'] ?? ''}\n${selectedAddress!['address'] ?? ''} ${selectedAddress!['description'] ?? ''}',
                            ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),
                if (diningType == 2)
                  Card(
                    child: ListTile(
                      onTap:
                          '${(preview['store'] is Map ? preview['store']['isolate'] : AppScope.of(context).app.store['isolate']) ?? ''}' ==
                              '1'
                          ? null
                          : _chooseStore,
                      leading: const Icon(Icons.store_outlined),
                      title: Text(
                        preview['store'] is Map
                            ? '${preview['store']['name'] ?? l.text('pickupStore')}'
                            : '${AppScope.of(context).app.store['name'] ?? l.text('pickupStore')}',
                      ),
                      subtitle: Text(
                        '${preview['store'] is Map ? preview['store']['address'] ?? '' : AppScope.of(context).app.store['address'] ?? ''}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),
                if (diningType == 2)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: TextField(
                      controller: mobile,
                      keyboardType: TextInputType.phone,
                      onChanged: (_) => _refresh(),
                      decoration: InputDecoration(
                        labelText: l.text('phoneNumber'),
                        hintText: l.text('phonePlaceholder'),
                        suffixIcon: TextButton(
                          onPressed: () {
                            mobile.text =
                                AppScope.of(
                                  context,
                                ).app.user['mobile']?.toString() ??
                                '';
                            _refresh();
                          },
                          child: Text(l.text('fillFromProfile')),
                        ),
                      ),
                    ),
                  ),
                Card(
                  child: ListTile(
                    leading: SizedBox(
                      width: 64,
                      child: _networkImage(
                        '${goods['icon'] ?? ''}',
                        height: 64,
                        width: 64,
                      ),
                    ),
                    title: Text(goods['name']?.toString() ?? ''),
                    subtitle: Text(
                      '1 × ${goods['integral'] ?? 0} ${l.text('points')}${(double.tryParse('${goods['money'] ?? 0}') ?? 0) > 0 ? ' + ¥${goods['money']}' : ''}',
                    ),
                  ),
                ),
                if (diningType == 1)
                  ListTile(
                    title: Text(l.text('deliveryFee')),
                    trailing: Text('¥${goods['delivery_fee'] ?? 0}'),
                  ),
                ListTile(
                  title: Text(l.text('paymentAmount')),
                  trailing: Text('¥${order['money'] ?? goods['money'] ?? 0}'),
                ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: submitting || cashDue > 0 ? null : _submit,
            child: Text(
              cashDue > 0
                  ? l.text('paymentUnavailable')
                  : submitting
                  ? l.text('loading')
                  : l.text('submitOrder'),
            ),
          ),
        ),
      ),
    );
  }
}

class PointsMallOrdersPage extends StatefulWidget {
  const PointsMallOrdersPage({super.key, this.orderSn, this.initialTab = 0});
  final String? orderSn;
  final int initialTab;
  @override
  State<PointsMallOrdersPage> createState() => _PointsMallOrdersPageState();
}

class _PointsMallOrdersPageState extends State<PointsMallOrdersPage> {
  bool loading = true;
  bool loadingMore = false;
  bool hasMore = true;
  int page = 1;
  int _requestId = 0;
  late int tab = widget.initialTab.clamp(0, 3);
  List<dynamic> orders = [];
  final ScrollController _scrollController = ScrollController();
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (loadingMore || !hasMore) return;
      setState(() => loadingMore = true);
    } else {
      _requestId++;
      setState(() {
        loading = true;
        loadingMore = false;
        hasMore = true;
        page = 1;
        orders = [];
      });
    }
    final requestId = _requestId;
    final requestPage = page;
    final requestTab = tab;
    try {
      final state = ['', 'unDelivery', 'delivery', 'complete'][requestTab];
      final result = await AppScope.of(context).app.pagedData(
        'pointsMallOrder',
        query: {
          'page': requestPage,
          'size': 10,
          if (state.isNotEmpty) 'state': state,
        },
      );
      if (!mounted || requestId != _requestId || requestTab != tab) return;
      final next = _pageList(result);
      orders = [...orders, ...next];
      hasMore = next.length >= 10;
      page = requestPage + 1;
      final target = widget.orderSn;
      if (target != null && target.isNotEmpty) {
        final found = orders.indexWhere(
          (row) => '${row['orderSn'] ?? ''}' == target,
        );
        if (found >= 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_scrollController.hasClients || !mounted) return;
            final position = (found * 112.0).clamp(
              0.0,
              _scrollController.position.maxScrollExtent,
            );
            _scrollController.animateTo(
              position,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOut,
            );
          });
        }
      }
    } catch (_) {
      if (!more) orders = [];
    }
    if (mounted && requestId == _requestId) {
      setState(() {
        loading = false;
        loadingMore = false;
      });
    }
  }

  Future<void> _action(Map<String, dynamic> order, String action) async {
    final l = AppScope.of(context).language;
    if (action == 'refundApply') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(l.text('requestRefund')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.text('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.text('confirm')),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    try {
      final sn = '${order['orderSn'] ?? ''}';
      await AppScope.of(context).app.api.post('pointsMallOrder/$action/$sn');
      await _load();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('networkError'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('redeemHistory'))),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in [
                  l.text('all'),
                  l.text('awaitingShipment'),
                  l.text('shipped'),
                  l.text('completed'),
                ].asMap().entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: tab == entry.key,
                      onSelected: (_) {
                        setState(() => tab = entry.key);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : orders.isEmpty
                ? Center(child: Text(l.text('noOrders')))
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(10),
                    itemCount: orders.length + (hasMore ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i >= orders.length) {
                        if (!loadingMore) _load(more: true);
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final item = Map<String, dynamic>.from(orders[i]);
                      final goods = item['goods'] is Map
                          ? Map<String, dynamic>.from(item['goods'])
                          : <String, dynamic>{};
                      final state = '${item['state'] ?? ''}';
                      final diningType = '${item['diningType'] ?? 0}';
                      return Card(
                        child: Column(
                          children: [
                            ListTile(
                              onTap: () async {
                                final orderSn = '${item['orderSn'] ?? ''}';
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    settings: RouteSettings(
                                      name: _webSourceUrl(
                                        'pointsMallOrderDetail',
                                        id: orderSn,
                                      ),
                                    ),
                                    builder: (_) => PointsMallOrderDetailPage(
                                      orderSn: orderSn,
                                    ),
                                  ),
                                );
                                _load();
                              },
                              leading: SizedBox(
                                width: 54,
                                height: 54,
                                child: _networkImage(
                                  '${goods['icon'] ?? ''}',
                                  width: 54,
                                  height: 54,
                                ),
                              ),
                              title: Text(
                                goods['name']?.toString() ??
                                    item['orderSn']?.toString() ??
                                    '',
                              ),
                              subtitle: Text(
                                '${item['orderSn'] ?? ''}\n${item['created_at'] ?? ''} · ${_pointsMallStatus(l, state, diningType)}',
                              ),
                              isThreeLine: true,
                              trailing: Text(
                                '${goods['integral'] ?? item['points'] ?? 0} ${l.text('points')}',
                              ),
                            ),
                            if (state == '1' || state == '2' || state == '3')
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  0,
                                  12,
                                  12,
                                ),
                                child: Wrap(
                                  alignment: WrapAlignment.end,
                                  spacing: 8,
                                  children: [
                                    if (state == '1')
                                      OutlinedButton(
                                        onPressed: () => _action(item, 'close'),
                                        child: Text(l.text('cancelOrder')),
                                      ),
                                    if (state == '2' && diningType != '2')
                                      OutlinedButton(
                                        onPressed: () =>
                                            _action(item, 'refundApply'),
                                        child: Text(l.text('requestRefund')),
                                      ),
                                    if (state == '3' && diningType == '1')
                                      FilledButton(
                                        onPressed: () =>
                                            _action(item, 'complete'),
                                        child: Text(l.text('confirmReceipt')),
                                      ),
                                    if (state == '2' && diningType == '2')
                                      Padding(
                                        padding: const EdgeInsets.only(left: 4),
                                        child: Wrap(
                                          spacing: 8,
                                          children: [
                                            OutlinedButton(
                                              onPressed: () =>
                                                  _action(item, 'refundApply'),
                                              child: Text(
                                                l.text('requestRefund'),
                                              ),
                                            ),
                                            FilledButton(
                                              onPressed: () =>
                                                  _action(item, 'complete'),
                                              child: Text(
                                                l.text('confirmPickup'),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class RechargePage extends StatefulWidget {
  const RechargePage({super.key});
  @override
  State<RechargePage> createState() => _RechargePageState();
}

class _RechargePageState extends State<RechargePage> {
  bool loading = true, agreed = false;
  List<dynamic> rules = [];
  int selected = 0;
  final customAmount = TextEditingController();
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    customAmount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      rules = _pageList(await AppScope.of(context).app.pagedData('storeValue'));
    } catch (_) {
      rules = [];
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final config = AppScope.of(context).app.config['storageVal'] is Map
        ? Map<String, dynamic>.from(
            AppScope.of(context).app.config['storageVal'],
          )
        : <String, dynamic>{};
    final enabled = '${config['state'] ?? 0}' == '1';
    return Scaffold(
      appBar: AppBar(title: Text(l.text('recharge'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : !enabled
          ? Center(child: Text(l.text('rechargeUnavailable')))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  l.text('accountBalance'),
                  style: const TextStyle(fontSize: 16),
                ),
                Text(
                  '¥${AppScope.of(context).app.user['balance'] ?? '0.00'}',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (var i = 0; i < rules.length; i++)
                      Builder(
                        builder: (context) {
                          final rule = Map<String, dynamic>.from(rules[i]);
                          return ChoiceChip(
                            label: Text('¥${rule['amount'] ?? 0}'),
                            selected: selected == i,
                            onSelected: (_) => setState(() => selected = i),
                          );
                        },
                      ),
                  ],
                ),
                if ('${config['topUpPrice'] ?? 0}' == '1') ...[
                  const SizedBox(height: 12),
                  ChoiceChip(
                    label: Text(l.text('otherAmount')),
                    selected: selected == -1,
                    onSelected: (_) => setState(() => selected = -1),
                  ),
                  if (selected == -1)
                    TextField(
                      controller: customAmount,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l.text('rechargeAmount'),
                        helperText:
                            '${l.text('minimumRecharge')}: ¥${config['minPrice'] ?? 0}',
                      ),
                    ),
                ],
                const SizedBox(height: 20),
                CheckboxListTile(
                  value: agreed,
                  onChanged: (v) => setState(() => agreed = v ?? false),
                  title: Text(l.text('agreeRechargeTerms')),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: null,
                  child: Text(l.text('paymentUnavailable')),
                ),
              ],
            ),
    );
  }
}

class BalancePage extends StatefulWidget {
  const BalancePage({super.key});
  @override
  State<BalancePage> createState() => _BalancePageState();
}

class _BalancePageState extends State<BalancePage> {
  bool loading = true;
  bool loadingMore = false;
  bool hasMore = true;
  int page = 1;
  int selectedFilter = 0;
  List<dynamic> items = [];
  Map<String, dynamic> profile = {};
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (loadingMore || !hasMore) return;
      setState(() => loadingMore = true);
    } else {
      setState(() {
        loading = true;
        page = 1;
        hasMore = true;
        items = [];
      });
    }
    try {
      final filter = selectedFilter == 1
          ? 'storedValue'
          : selectedFilter == 2
          ? 'pay'
          : '';
      final r = await Future.wait([
        AppScope.of(context).app.pagedData(
          'accountLog',
          query: {
            'page': page,
            'size': 10,
            if (filter.isNotEmpty) 'state': filter,
          },
        ),
        if (!more) AppScope.of(context).app.customerProfile(),
      ]);
      final next = _pageList(r[0]);
      items = [...items, ...next];
      hasMore = next.length >= 10;
      page++;
      if (!more && r.length > 1) profile = r[1];
    } catch (_) {
      if (!more) items = [];
    }
    if (mounted)
      setState(() {
        loading = false;
        loadingMore = false;
      });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.text('balance')),
        actions: [
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RechargePage()),
            ),
            child: Text(l.text('rechargeNow')),
          ),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  color: Colors.white,
                  child: Column(
                    children: [
                      Text(l.text('balance')),
                      Text(
                        '¥${profile['balance'] ?? AppScope.of(context).app.user['balance'] ?? '0.00'}',
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children:
                        [
                              l.text('all'),
                              l.text('rechargeRecords'),
                              l.text('spendRecords'),
                            ]
                            .asMap()
                            .entries
                            .map(
                              (entry) => Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: ChoiceChip(
                                    label: Center(child: Text(entry.value)),
                                    selected: selectedFilter == entry.key,
                                    onSelected: (_) {
                                      setState(
                                        () => selectedFilter = entry.key,
                                      );
                                      _load();
                                    },
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? Center(child: Text(l.text('noMore')))
                      : ListView.builder(
                          itemCount: items.length + (hasMore ? 1 : 0),
                          itemBuilder: (context, i) {
                            if (i >= items.length) {
                              if (!loadingMore) _load(more: true);
                              return const Padding(
                                padding: EdgeInsets.all(16),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            }
                            final row = Map<String, dynamic>.from(items[i]);
                            final positive = '${row['type']}' == '1';
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                border: Border(
                                  bottom: BorderSide(color: Color(0xffeff3f6)),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          row['behaviorFormat']?.toString() ??
                                              row['notes']?.toString() ??
                                              '',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        '${positive ? '+' : '-'}¥${row['value'] ?? 0}',
                                        style: TextStyle(
                                          color: positive
                                              ? Colors.green
                                              : Colors.red,
                                          fontSize: 17,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${row['notes'] ?? ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.grey,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${row['created_at'] ?? ''}',
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class MemberCenterPage extends StatefulWidget {
  const MemberCenterPage({super.key});
  @override
  State<MemberCenterPage> createState() => _MemberCenterPageState();
}

class _MemberCenterPageState extends State<MemberCenterPage> {
  bool loading = true;
  Map<String, dynamic> profile = {};
  List<dynamic> levels = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final app = AppScope.of(context).app;
      profile = await app.refreshCustomerProfile();
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final vip = profile['vipCard'] is Map
        ? Map<String, dynamic>.from(profile['vipCard'])
        : <String, dynamic>{};
    return Scaffold(
      appBar: AppBar(title: Text(l.text('memberCenter'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        Text(
                          vip['name']?.toString() ?? l.text('memberCenter'),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${l.text('growthValue')}: ${profile['exp'] ?? 0}',
                        ),
                        Text(
                          '${l.text('points')}: ${profile['integral'] ?? 0}',
                        ),
                        Text(
                          '${l.text('balance')}: ¥${profile['balance'] ?? 0}',
                        ),
                      ],
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.qr_code_2),
                  title: Text(l.text('memberCode')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MemberCodePage()),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.workspace_premium_outlined),
                  title: Text(l.text('equityCards')),
                  subtitle: Text(l.text('myEquityCards')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const EquityCardsPage()),
                  ),
                ),
              ],
            ),
    );
  }
}

class MemberBenefitsPage extends StatefulWidget {
  const MemberBenefitsPage({super.key});
  @override
  State<MemberBenefitsPage> createState() => _MemberBenefitsPageState();
}

class _MemberBenefitsPageState extends State<MemberBenefitsPage> {
  bool loading = true;
  List<dynamic> levels = [];
  int selected = 0;
  int currentLevel = 0;
  final PageController _levelController = PageController(viewportFraction: .84);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final app = AppScope.of(context).app;
      await app.refreshCustomerProfile();
      final data = await app.pagedData('vipCard');
      levels = _pageList(data);
      final user = app.user;
      final vip = user['vipCard'] is Map
          ? Map<String, dynamic>.from(user['vipCard'])
          : <String, dynamic>{};
      final current = levels.indexWhere(
        (e) => '${e['level']}' == '${vip['level']}',
      );
      if (current >= 0) {
        selected = current;
        currentLevel = current;
      }
    } catch (_) {}
    if (mounted) {
      setState(() => loading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_levelController.hasClients && selected > 0) {
          _levelController.jumpToPage(selected);
        }
      });
    }
  }

  @override
  void dispose() {
    _levelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final active = levels.isEmpty
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(levels[selected]);
    final powers = active['power'] is Map
        ? Map<String, dynamic>.from(active['power'])
        : <String, dynamic>{};
    const standardPowerKeys = {
      'balance',
      'integral',
      'couponGive',
      'discount',
      'integralMultiplier',
      'freeMail',
    };
    final hasCustomPower = powers.keys.any(
      (key) => !standardPowerKeys.contains(key),
    );
    final ext = active['extPowerData'] is List
        ? List<dynamic>.from(active['extPowerData'])
        : <dynamic>[];
    final hasUpgradeReward =
        _flagEnabled(active['balanceSwitch']) ||
        _flagEnabled(active['integralSwitch']) ||
        _flagEnabled(active['couponSwitch']);
    final hasMemberPerk =
        _flagEnabled(active['discountSwitch']) ||
        _flagEnabled(active['integralMultiplierSwitch']) ||
        _flagEnabled(active['freeMailSwitch']) ||
        hasCustomPower ||
        ext.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('memberBenefits'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : levels.isEmpty
          ? Center(child: Text(l.text('noMore')))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '${AppScope.of(context).app.user['vipCard'] is Map ? AppScope.of(context).app.user['vipCard']['name'] ?? '' : ''}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 68,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: levels.length,
                    itemBuilder: (context, i) {
                      final item = Map<String, dynamic>.from(levels[i]);
                      final isCurrent = i == currentLevel;
                      return InkWell(
                        onTap: () => _levelController.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        ),
                        child: SizedBox(
                          width: 92,
                          child: Column(
                            children: [
                              Text(
                                '${item['exp'] ?? 0}',
                                style: TextStyle(
                                  color: isCurrent
                                      ? Theme.of(context).colorScheme.primary
                                      : Colors.black54,
                                  fontWeight: isCurrent
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: isCurrent
                                      ? Theme.of(context).colorScheme.primary
                                      : Colors.black26,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${item['name'] ?? ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 220,
                  child: PageView.builder(
                    controller: _levelController,
                    itemCount: levels.length,
                    onPageChanged: (value) => setState(() => selected = value),
                    itemBuilder: (context, i) {
                      final item = Map<String, dynamic>.from(levels[i]);
                      final image = '${item['imgUrl'] ?? ''}';
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: image.isNotEmpty
                              ? _networkImage(
                                  image,
                                  width: double.infinity,
                                  height: 220,
                                )
                              : Container(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.primaryContainer,
                                  alignment: Alignment.center,
                                  child: Text(
                                    '${item['name'] ?? ''}',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Text(
                            '${active['name'] ?? ''} ${l.text('memberBenefits')}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const Divider(height: 24),
                        if (hasUpgradeReward)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              l.text('upgradeRewards'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (_flagEnabled(active['balanceSwitch']))
                          _benefitRow(
                            context,
                            l.text('balance'),
                            active['balance'],
                            power: powers['balance'],
                          ),
                        if (_flagEnabled(active['integralSwitch']))
                          _benefitRow(
                            context,
                            l.text('points'),
                            active['integral'],
                            power: powers['integral'],
                          ),
                        if (_flagEnabled(active['couponSwitch']))
                          for (final c
                              in (active['couponGive'] as List? ?? const []))
                            _benefitRow(
                              context,
                              '${c['name'] ?? l.text('coupons')}',
                              '×${c['num'] ?? 1}',
                              power: powers['couponGive'],
                            ),
                        if (hasMemberPerk) ...[
                          if (hasUpgradeReward) const Divider(height: 24),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              l.text('memberPerks'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        if (_flagEnabled(active['discountSwitch']))
                          _benefitRow(
                            context,
                            l.text('memberPrice'),
                            '${active['discount'] ?? ''}',
                            power: powers['discount'],
                          ),
                        if (_flagEnabled(active['integralMultiplierSwitch']))
                          _benefitRow(
                            context,
                            l.text('pointsMultiplier'),
                            '${active['integralMultiplier'] ?? ''}×',
                            power: powers['integralMultiplier'],
                          ),
                        if (_flagEnabled(active['freeMailSwitch']))
                          _benefitRow(
                            context,
                            l.text('freeDelivery'),
                            '${active['freeMailLimit'] ?? ''}',
                            power: powers['freeMail'],
                          ),
                        for (final key in powers.keys)
                          if (!standardPowerKeys.contains(key))
                            _benefitRow(
                              context,
                              '${powers[key] is Map ? powers[key]['showName'] ?? powers[key]['name'] ?? key : key}',
                              '${powers[key] is Map ? powers[key]['describe'] ?? '' : ''}',
                              power: powers[key],
                            ),
                        for (final v in ext)
                          _benefitRow(
                            context,
                            '${v['showName'] ?? v['name'] ?? ''}',
                            '${v['describe'] ?? ''}',
                            power: v,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _benefitRow(
    BuildContext context,
    String title,
    dynamic value, {
    dynamic power,
  }) {
    final details = power is Map
        ? Map<String, dynamic>.from(power)
        : <String, dynamic>{};
    final description = '${details['describe'] ?? ''}';
    final iconUrl = '${details['icon'] ?? ''}';
    return InkWell(
      onTap: description.isEmpty
          ? null
          : () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: Text(title),
                content: Text(description),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(AppScope.of(context).language.text('confirm')),
                  ),
                ],
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            if (iconUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: _networkImage(iconUrl, width: 32, height: 32),
                ),
              ),
            Expanded(child: Text(title)),
            Text('$value', style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class CollectPointsPage extends StatefulWidget {
  const CollectPointsPage({super.key});

  @override
  State<CollectPointsPage> createState() => _CollectPointsPageState();
}

class _CollectPointsPageState extends State<CollectPointsPage> {
  late Future<Map<String, dynamic>> activityFuture;

  @override
  void initState() {
    super.initState();
    activityFuture = AppScope.of(context).app.currentCollectActivity();
  }

  void _retry() {
    setState(() {
      activityFuture = AppScope.of(context).app.currentCollectActivity();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('collectPoints'))),
      body: FutureBuilder<Map<String, dynamic>>(
        future: activityFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done)
            return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError)
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l.text('networkError')),
                  const SizedBox(height: 8),
                  TextButton(onPressed: _retry, child: Text(l.text('retry'))),
                ],
              ),
            );
          final activity = snapshot.data ?? {};
          if (activity.isEmpty) return Center(child: Text(l.text('noMore')));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: 1,
            itemBuilder: (context, index) {
              final item = Map<String, dynamic>.from(activity);
              final total = int.tryParse('${item['num'] ?? 0}') ?? 0;
              final userData = item['userData'] is Map
                  ? Map<String, dynamic>.from(item['userData'])
                  : <String, dynamic>{};
              final owned = int.tryParse('${userData['point'] ?? 0}') ?? 0;
              final name =
                  item['numName']?.toString() ?? l.text('collectPointUnit');
              final progress = total <= 0
                  ? 0.0
                  : (owned / total).clamp(0.0, 1.0);
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item['name'] ?? ''}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      LinearProgressIndicator(value: progress),
                      const SizedBox(height: 8),
                      Text(
                        l.text(
                          'collectProgress',
                          args: {
                            'owned': '$owned',
                            'total': '$total',
                            'unit': name,
                          },
                        ),
                      ),
                      if ('${item['body'] ?? ''}'.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text('${item['body']}'),
                        ),
                      const SizedBox(height: 8),
                      if (item['balanceSwitch'] == 1)
                        Text('${l.text('balance')}: ¥${item['balance'] ?? 0}'),
                      if (item['integralSwitch'] == 1)
                        Text('${l.text('points')}: ${item['integral'] ?? 0}'),
                      if (item['couponGive'] is List)
                        for (final c in item['couponGive'])
                          Text(
                            '${c['name'] ?? l.text('coupons')} ×${c['num'] ?? 1}',
                          ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  bool loading = true;
  bool signInEnabled = true;
  Map<String, dynamic> info = {};
  Map<String, dynamic> signInConfig = {};
  late int year = DateTime.now().year;
  late int month = DateTime.now().month;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => loading = true);
    try {
      final app = AppScope.of(context).app;
      final results = await Future.wait([
        app.signInInfo(year, month),
        app.api.post(
          'configFormMap',
          jsonBody: true,
          data: {
            'idents': ['singInSetting'],
          },
        ),
      ]);
      info = results[0];
      final rawConfig = results[1]['singInSetting'];
      signInConfig = rawConfig is Map
          ? Map<String, dynamic>.from(rawConfig)
          : <String, dynamic>{};
      signInEnabled = '${signInConfig['switch'] ?? 1}' == '1';
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _changeMonth(int delta) async {
    final next = DateTime(year, month + delta, 1);
    setState(() {
      year = next.year;
      month = next.month;
    });
    await _load();
  }

  Future<void> _sign() async {
    final l = AppScope.of(context).language;
    if (!signInEnabled) return;
    if (!AppScope.of(context).app.isLoggedIn) {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      if (!mounted || !AppScope.of(context).app.isLoggedIn) return;
    }
    try {
      await AppScope.of(context).app.signIn();
      await _load();
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('success'))));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('networkError'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final logs = info['singInList'] is List
        ? info['singInList'] as List
        : <dynamic>[];
    final todayValue = info['today'];
    final today =
        todayValue != null &&
        todayValue != false &&
        todayValue != 0 &&
        todayValue != '';
    final signedDays = logs.map((value) {
      final day = value is Map ? value['day'] : value;
      return day?.toString().substring(0, 10) ?? '';
    }).toSet();
    final firstDay = DateTime(year, month, 1);
    final calendarStart = firstDay.subtract(
      Duration(days: firstDay.weekday - 1),
    );
    final calendarDays = List.generate(
      42,
      (index) => calendarStart.add(Duration(days: index)),
    );
    final series = signInConfig['series'] is List
        ? signInConfig['series'] as List
        : <dynamic>[];
    return Scaffold(
      appBar: AppBar(title: Text(l.text('dailySignIn'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${l.text('continuousDays')}: ${info['continuous'] ?? 0}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        today
                            ? l.text('signedInToday')
                            : l.text('notSignedInToday'),
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 18),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.primary,
                          ),
                          onPressed: today || !signInEnabled ? null : _sign,
                          child: Text(
                            !signInEnabled
                                ? l.text('signInClosed')
                                : today
                                ? l.text('signedInToday')
                                : l.text('signInNow'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Card(
                  margin: const EdgeInsets.only(top: 14, bottom: 14),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              onPressed: () => _changeMonth(-1),
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Text(
                              '$year-${month.toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            IconButton(
                              onPressed: () => _changeMonth(1),
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            for (final day in [
                              l.text('weekdayMon'),
                              l.text('weekdayTue'),
                              l.text('weekdayWed'),
                              l.text('weekdayThu'),
                              l.text('weekdayFri'),
                              l.text('weekdaySat'),
                              l.text('weekdaySun'),
                            ])
                              Expanded(
                                child: Center(
                                  child: Text(
                                    day,
                                    style: const TextStyle(
                                      color: Colors.black54,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (var week = 0; week < 6; week++)
                          Row(
                            children: [
                              for (var weekday = 0; weekday < 7; weekday++)
                                Expanded(
                                  child: Builder(
                                    builder: (context) {
                                      final date =
                                          calendarDays[week * 7 + weekday];
                                      final key =
                                          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
                                      final checked = signedDays.contains(key);
                                      final inMonth = date.month == month;
                                      return SizedBox(
                                        height: 42,
                                        child: Center(
                                          child: Container(
                                            width: 32,
                                            height: 32,
                                            decoration: checked
                                                ? BoxDecoration(
                                                    color: Theme.of(
                                                      context,
                                                    ).colorScheme.primary,
                                                    shape: BoxShape.circle,
                                                  )
                                                : null,
                                            alignment: Alignment.center,
                                            child: Text(
                                              '${date.day}',
                                              style: TextStyle(
                                                color: checked
                                                    ? Colors.white
                                                    : inMonth
                                                    ? null
                                                    : Colors.black26,
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(l.text('points')),
                        subtitle: Text(l.text('totalEarnedPoints')),
                        trailing: Text('${info['integral'] ?? 0}'),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const PointsPage()),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        title: Text(l.text('balance')),
                        subtitle: Text(l.text('totalEarnedBalance')),
                        trailing: Text('¥${info['balance'] ?? 0}'),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const BalancePage(),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        title: Text(l.text('coupons')),
                        subtitle: Text(l.text('totalEarnedCoupons')),
                        trailing: Text('${info['couponCount'] ?? 0}'),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CouponWalletPage(),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        title: Text(l.text('totalSignIns')),
                        trailing: Text('${info['total'] ?? 0}'),
                      ),
                    ],
                  ),
                ),
                if ('${signInConfig['seriesSwitch'] ?? 0}' == '1' &&
                    series.isNotEmpty)
                  Card(
                    margin: const EdgeInsets.only(top: 14),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.text('consecutiveReward'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 10),
                          for (final raw in series)
                            if (raw is Map)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Text(
                                  _signInRewardText(
                                    l,
                                    Map<String, dynamic>.from(raw),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                if ('${signInConfig['body'] ?? ''}'.isNotEmpty)
                  Card(
                    margin: const EdgeInsets.only(top: 14),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.text('signInExplanation'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          _RichHtmlContent(content: signInConfig['body']),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

String _signInRewardText(LanguageController l, Map<String, dynamic> reward) {
  final parts = <String>[];
  if ('${reward['balanceSwitch'] ?? 0}' == '1' && reward['balance'] != null) {
    parts.add('${l.text('giftBalance')}: ¥${reward['balance']}');
  }
  if ('${reward['integralSwitch'] ?? 0}' == '1' && reward['integral'] != null) {
    parts.add('${l.text('giftPoints')}: ${reward['integral']}');
  }
  if ('${reward['couponSwitch'] ?? 0}' == '1' && reward['couponList'] is List) {
    final coupons = (reward['couponList'] as List)
        .whereType<Map>()
        .map(
          (coupon) =>
              '${coupon['name'] ?? l.text('coupons')} ×${coupon['num'] ?? 1}',
        )
        .join(', ');
    if (coupons.isNotEmpty) parts.add('${l.text('giftCoupons')}: $coupons');
  }
  return '${reward['days'] ?? 0} ${l.text('continuousDays')}: ${parts.join(' · ')}';
}

class QueueDetailPage extends StatefulWidget {
  const QueueDetailPage({super.key, required this.id});
  final String id;
  @override
  State<QueueDetailPage> createState() => _QueueDetailPageState();
}

class _QueueDetailPageState extends State<QueueDetailPage> {
  Map<String, dynamic> info = {};
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      info = await AppScope.of(context).app.queueDetail(widget.id);
    } catch (_) {
      info = {};
    }
    if (mounted) setState(() => loading = false);
  }

  String _state(LanguageController l) => switch ('${info['state'] ?? ''}') {
    '1' => l.text('queueTaken'),
    '2' => l.text('queueSkipped'),
    '3' => l.text('queueSeated'),
    _ => l.text('cancelled'),
  };

  String _hidePhone(String value) {
    if (value.length <= 4) return value;
    final hiddenStart = ((value.length - 4) / 2).floor();
    return '${value.substring(0, hiddenStart)}****${value.substring(hiddenStart + 4)}';
  }

  Future<void> _action() async {
    final l = AppScope.of(context).language;
    if ('${info['state']}' == '1') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(l.text('cancelQueueConfirm')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.text('continueQueue')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.text('cancelQueue')),
            ),
          ],
        ),
      );
      if (ok == true) {
        try {
          await AppScope.of(context).app.cancelQueue(widget.id);
          await _load();
        } catch (e) {
          if (mounted)
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    } else if ('${info['state']}' == '2') {
      if (mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => QueuePage(storeId: info['storeId']?.toString()),
          ),
        );
      }
    }
  }

  Widget _detailLine(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: const TextStyle(color: Colors.black54)),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final type = info['type'] is Map
        ? Map<String, dynamic>.from(info['type'])
        : <String, dynamic>{};
    final store = info['store'] is Map
        ? Map<String, dynamic>.from(info['store'])
        : <String, dynamic>{};
    final state = '${info['state'] ?? ''}';
    return Scaffold(
      appBar: AppBar(title: Text(l.text('queueDetails'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : info.isEmpty
          ? Center(child: Text(l.text('noOrders')))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.text('myQueueTab')),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${type['name'] ?? ''}-${info['serialNum'] ?? ''}',
                              style: const TextStyle(fontSize: 18),
                            ),
                            Text(
                              _state(l),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${info['serialNum'] ?? ''}',
                          style: TextStyle(
                            fontSize: 42,
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (state == '1')
                          Text(
                            '${l.text('waitingTables')}: ${info['waitingTable'] ?? 0} ${l.text('tableUnit')}',
                          ),
                        const Divider(height: 28),
                        if (state != '2')
                          _detailLine(
                            l.text('waitingPrefix'),
                            '${info['waitingTime'] ?? 0} ${l.text('waitingTime')}',
                          ),
                        if ('${info['contact'] ?? ''}'.isNotEmpty)
                          _detailLine(
                            l.text('phoneNumber'),
                            _hidePhone('${info['contact']}'),
                          ),
                        _detailLine(
                          l.text('queueTime'),
                          '${info['created_at'] ?? ''}',
                        ),
                        _detailLine(
                          l.text('queueChannel'),
                          '${info['scoreFormat'] ?? ''}',
                        ),
                        _detailLine(
                          l.text('queueStore'),
                          '${store['name'] ?? ''}',
                        ),
                      ],
                    ),
                  ),
                ),
                if (state == '1' || state == '2') ...[
                  if (state == '2')
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        l.text('queueSkippedTip'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  OutlinedButton(
                    onPressed: _action,
                    child: Text(
                      state == '1' ? l.text('cancelQueue') : l.text('requeue'),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class QueuePage extends StatefulWidget {
  const QueuePage({super.key, this.storeId});
  final String? storeId;
  @override
  State<QueuePage> createState() => _QueuePageState();
}

class _QueuePageState extends State<QueuePage> {
  bool loading = true;
  bool ordersLoadingMore = false;
  bool ordersHaveMore = true;
  int ordersPage = 1;
  int tab = 0;
  List<dynamic> tables = [];
  List<dynamic> orders = [];
  Map<String, dynamic> selectedStore = {};
  int people = 0;
  final phone = TextEditingController();
  List<dynamic> get matchingTables => tables
      .where(
        (v) =>
            people >= (int.tryParse('${v['minNum'] ?? 1}') ?? 1) &&
            people <= (int.tryParse('${v['maxNum'] ?? 99}') ?? 99),
      )
      .toList();
  dynamic get matchedTable =>
      matchingTables.isEmpty ? null : matchingTables.first;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = true;
        ordersLoadingMore = false;
        ordersHaveMore = true;
        ordersPage = 1;
        orders = [];
      });
    }
    try {
      final app = AppScope.of(context).app;
      final r = await Future.wait([
        app.queueTables(storeId: widget.storeId),
        app.pagedData(
          'queuingUp',
          query: {
            'page': 1,
            'size': 10,
            if (widget.storeId != null) 'storeId': widget.storeId!,
          },
          headers: widget.storeId == null
              ? const {}
              : {'storeId': widget.storeId!},
        ),
      ]);
      tables = _pageList(r[0]);
      orders = _pageList(r[1]);
      ordersHaveMore = orders.length >= 10;
      ordersPage = 2;
      selectedStore = widget.storeId == null
          ? app.store
          : await app.api.get('store/${widget.storeId}');
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _loadMoreQueueOrders() async {
    if (ordersLoadingMore || !ordersHaveMore) return;
    setState(() => ordersLoadingMore = true);
    try {
      final app = AppScope.of(context).app;
      final result = await app.pagedData(
        'queuingUp',
        query: {
          'page': ordersPage,
          'size': 10,
          if (widget.storeId != null) 'storeId': widget.storeId!,
        },
        headers: widget.storeId == null
            ? const {}
            : {'storeId': widget.storeId!},
      );
      final next = _pageList(result);
      orders = [...orders, ...next];
      ordersHaveMore = next.length >= 10;
      ordersPage++;
    } catch (_) {
      ordersHaveMore = false;
    }
    if (mounted) setState(() => ordersLoadingMore = false);
  }

  Future<void> _join() async {
    final l = AppScope.of(context).language;
    if (!AppScope.of(context).app.isLoggedIn) {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      return;
    }
    final t = matchingTables;
    if (t.isEmpty || phone.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('completeQueueInfo'))));
      return;
    }
    if (!RegExp(r'^\+?[0-9][0-9 ()-]{5,19}$').hasMatch(phone.text.trim())) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('invalidPhone'))));
      return;
    }
    try {
      final storeId = widget.storeId ?? AppScope.of(context).app.storeId;
      final result = await AppScope.of(context).app.createQueue({
        'storeId': storeId,
        'type_id': t.first['id'],
        'people': people,
        'contact': phone.text.trim(),
      }, storeId: storeId);
      tab = 1;
      await _load();
      final id = '${result['value'] ?? result['id'] ?? ''}';
      if (id.isNotEmpty && mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => QueueDetailPage(id: id)),
        );
        await _load();
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('networkError'))));
    }
  }

  Future<void> _cancel(String id) async {
    try {
      await AppScope.of(context).app.cancelQueue(id);
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final store = selectedStore;
    final queueSetting = store['queueingSetting'] is Map
        ? Map<String, dynamic>.from(store['queueingSetting'])
        : <String, dynamic>{};
    final queueEnabled =
        queueSetting.isEmpty || '${queueSetting['qSwitch'] ?? ''}' == '1';
    return Scaffold(
      appBar: AppBar(title: Text(l.text('queueNumber'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (store['name'] != null)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text('${store['name']}'),
                  ),
                Material(
                  color: Colors.white,
                  child: Row(
                    children: [
                      for (final entry in [
                        (0, l.text('queueNumber')),
                        (1, l.text('myQueueTab')),
                      ])
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => tab = entry.$1),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  height: 45,
                                  child: Center(
                                    child: Text(
                                      entry.$2,
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: tab == entry.$1
                                            ? Colors.black
                                            : Colors.black54,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  height: 2,
                                  width: 42,
                                  color: tab == entry.$1
                                      ? Theme.of(context).colorScheme.primary
                                      : Colors.transparent,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: tab == 0
                      ? ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            if (tables.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: Center(
                                        child: Text(
                                          l.text('tableType'),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Center(
                                        child: Text(
                                          l.text('waitingTables'),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Center(
                                        child: Text(
                                          l.text('estimatedWait'),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            for (final raw in tables)
                              Builder(
                                builder: (context) {
                                  final t = Map<String, dynamic>.from(raw);
                                  final wait = t['queuingUp'] is Map
                                      ? Map<String, dynamic>.from(
                                          t['queuingUp'],
                                        )
                                      : <String, dynamic>{};
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 4,
                                          child: Column(
                                            children: [
                                              if (t['serialNum'] != null)
                                                Text('${t['serialNum']}'),
                                              Text('${t['name'] ?? ''}'),
                                              Text(
                                                '(${t['minNum'] ?? 1}-${t['maxNum'] ?? ''} ${l.text('peopleSuffix')})',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.black54,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Center(
                                            child: Text(
                                              '${wait['count'] ?? 0} ${l.text('tableUnit')}',
                                              style: TextStyle(
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.primary,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Center(
                                            child:
                                                (int.tryParse(
                                                          '${wait['minutes'] ?? 0}',
                                                        ) ??
                                                        0) >
                                                    0
                                                ? Text(
                                                    '${wait['minutes']} ${l.text('waitingTime')}',
                                                  )
                                                : Text(l.text('noWait')),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            const Divider(),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(l.text('diningPeople')),
                              trailing: DropdownButton<int>(
                                value: people == 0 ? null : people,
                                hint: Text(l.text('choose')),
                                items: [
                                  for (var n = 1; n <= 30; n++)
                                    DropdownMenuItem(
                                      value: n,
                                      child: Text(
                                        '$n ${l.text('peopleSuffix')}',
                                      ),
                                    ),
                                ],
                                onChanged: (v) =>
                                    setState(() => people = v ?? 0),
                              ),
                            ),
                            if (matchedTable == null)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Text(l.text('choosePeopleByTable')),
                              )
                            else
                              Card(
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.check_circle_outline,
                                  ),
                                  title: Text('${matchedTable['name'] ?? ''}'),
                                  subtitle: Text(
                                    '${l.text('estimatedWait')}: ${matchedTable['queuingUp'] is Map ? matchedTable['queuingUp']['count'] ?? 0 : 0} ${l.text('tableUnit')} · ${matchedTable['queuingUp'] is Map ? matchedTable['queuingUp']['minutes'] ?? 0 : 0} ${l.text('waitingTime')}',
                                  ),
                                ),
                              ),
                            TextField(
                              controller: phone,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: l.text('phoneNumber'),
                                hintText: l.text('phonePlaceholder'),
                              ),
                            ),
                            if (!queueEnabled)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  l.text('queueClosed'),
                                  style: const TextStyle(color: Colors.red),
                                ),
                              ),
                          ],
                        )
                      : orders.isEmpty
                      ? Center(child: Text(l.text('noOrders')))
                      : NotificationListener<ScrollNotification>(
                          onNotification: (notification) {
                            if (notification.metrics.extentAfter < 180) {
                              _loadMoreQueueOrders();
                            }
                            return false;
                          },
                          child: ListView(
                            children: [
                              for (final raw in orders)
                                Builder(
                                  builder: (context) {
                                    final o = Map<String, dynamic>.from(raw);
                                    final type = o['type'] is Map
                                        ? o['type']['name']
                                        : '';
                                    return Card(
                                      child: ListTile(
                                        onTap: () async {
                                          final requeue =
                                              await Navigator.push<bool>(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      QueueDetailPage(
                                                        id: '${o['id']}',
                                                      ),
                                                ),
                                              );
                                          if (requeue == true && mounted)
                                            setState(() => tab = 0);
                                        },
                                        title: Text(
                                          '${o['serialNum'] ?? ''} · $type',
                                        ),
                                        subtitle: Text(
                                          '${o['people'] ?? ''} ${l.text('peopleSuffix')} · ${o['created_at'] ?? ''}',
                                        ),
                                        trailing: '${o['state']}' == '1'
                                            ? TextButton(
                                                onPressed: () =>
                                                    _cancel('${o['id']}'),
                                                child: Text(
                                                  l.text('cancelQueue'),
                                                ),
                                              )
                                            : Text('${o['stateFormat'] ?? ''}'),
                                      ),
                                    );
                                  },
                                ),
                              if (ordersHaveMore || ordersLoadingMore)
                                const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
      bottomNavigationBar: loading || tab != 0
          ? null
          : SafeArea(
              top: false,
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(15),
                child: SizedBox(
                  height: 46,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: queueEnabled ? _join : null,
                    child: Text(l.text('queueNow')),
                  ),
                ),
              ),
            ),
    );
  }
}

class ReservationPage extends StatefulWidget {
  const ReservationPage({super.key, this.storeId});
  final String? storeId;
  @override
  State<ReservationPage> createState() => _ReservationPageState();
}

class _ReservationPageState extends State<ReservationPage> {
  bool loading = true;
  bool ordersLoadingMore = false;
  bool ordersHaveMore = true;
  int ordersPage = 1;
  int tab = 0;
  Map<String, dynamic> setup = {};
  List<dynamic> orders = [];
  String? timeValue, areaId, typeId;
  int selectedDay = 0;
  int people = 2;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = true;
        ordersLoadingMore = false;
        ordersHaveMore = true;
        ordersPage = 1;
        orders = [];
      });
    }
    try {
      final app = AppScope.of(context).app;
      final results = await Future.wait([
        app.pagedData(
          'tableReserve',
          query: widget.storeId == null
              ? const {}
              : {'storeId': widget.storeId!},
          headers: widget.storeId == null
              ? const {}
              : {'storeId': widget.storeId!},
        ),
        app.pagedData('tableReserveOrder', query: {'page': 1, 'size': 10}),
      ]);
      setup = results[0];
      orders = _pageList(results[1]);
      ordersHaveMore = orders.length >= 10;
      ordersPage = 2;
      final areas = setup['area'] is List ? setup['area'] as List : <dynamic>[];
      final types = setup['typeList'] is List
          ? setup['typeList'] as List
          : <dynamic>[];
      final days = setup['timeDataArr'] is List
          ? setup['timeDataArr'] as List
          : <dynamic>[];
      areaId ??= areas.isNotEmpty ? '${areas.first['id']}' : null;
      if (setup['config'] is Map) {
        final cfg = Map<String, dynamic>.from(setup['config']);
        final minPeople = int.tryParse('${cfg['min'] ?? 1}') ?? 1;
        people = minPeople;
      }
      final eligibleTypes = types.where((type) {
        final min = int.tryParse('${type['min'] ?? type['minNum'] ?? 0}') ?? 0;
        final max =
            int.tryParse('${type['max'] ?? type['maxNum'] ?? 999}') ?? 999;
        return people >= min && people <= max;
      }).toList();
      typeId = eligibleTypes.isNotEmpty
          ? '${eligibleTypes.first['id']}'
          : types.isNotEmpty
          ? '${types.first['id']}'
          : null;
      if (days.isNotEmpty &&
          days.first is Map &&
          days.first['timeArr'] is List &&
          (days.first['timeArr'] as List).isNotEmpty) {
        timeValue = '${days.first['timeArr'][0]['value']}';
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _loadMoreReservationOrders() async {
    if (ordersLoadingMore || !ordersHaveMore) return;
    setState(() => ordersLoadingMore = true);
    try {
      final result = await AppScope.of(context).app.pagedData(
        'tableReserveOrder',
        query: {'page': ordersPage, 'size': 10},
      );
      final next = _pageList(result);
      orders = [...orders, ...next];
      ordersHaveMore = next.length >= 10;
      ordersPage++;
    } catch (_) {
      ordersHaveMore = false;
    }
    if (mounted) setState(() => ordersLoadingMore = false);
  }

  Future<void> _submit() async {
    final l = AppScope.of(context).language;
    if (loading) return;
    if (!AppScope.of(context).app.isLoggedIn) {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      return;
    }
    if (timeValue == null || areaId == null || typeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.text('completeReservationInfo'))),
      );
      return;
    }
    final areas = setup['area'] is List ? setup['area'] as List : <dynamic>[];
    final types = setup['typeList'] is List
        ? setup['typeList'] as List
        : <dynamic>[];
    final area = areas.firstWhere((v) => '${v['id']}' == areaId);
    final type = types.firstWhere((v) => '${v['id']}' == typeId);
    final selection = <String, Object?>{
      'storeId': widget.storeId ?? AppScope.of(context).app.storeId,
      'appointmentTime': timeValue!,
      'person': people,
      'typeId': typeId!,
      'areaId': areaId!,
      'areaName': '${area['name'] ?? ''}',
      'typeName': '${type['name'] ?? ''}',
      'deposit': double.tryParse('${type['earnest'] ?? 0}') ?? 0,
      'expiredMinutes':
          (setup['config'] is Map ? setup['config']['expired'] : null) ?? 0,
    };
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        settings: RouteSettings(
          name: _webSourceUrl(
            'reservationContact',
            storeId: '${selection['storeId']}',
            reservationSelection: selection,
          ),
        ),
        builder: (_) => ReservationContactPage(
          config: setup['config'] is Map
              ? Map<String, dynamic>.from(setup['config'])
              : <String, dynamic>{},
          selection: selection,
        ),
      ),
    );
    if (result == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final areas = setup['area'] is List ? setup['area'] as List : <dynamic>[];
    final types = setup['typeList'] is List
        ? setup['typeList'] as List
        : <dynamic>[];
    final days = setup['timeDataArr'] is List
        ? setup['timeDataArr'] as List
        : <dynamic>[];
    final selectedType = types.where((t) => '${t['id']}' == typeId).firstOrNull;
    final depositPerTable =
        double.tryParse('${selectedType?['earnest'] ?? 0}') ?? 0;
    final expiredMinutes = setup['config'] is Map
        ? setup['config']['expired'] ?? 0
        : 0;
    final app = AppScope.of(context).app;
    final active = Theme.of(context).colorScheme.primary;
    final selectedDayData = days.isNotEmpty && selectedDay < days.length
        ? days[selectedDay]
        : null;
    final timeOptions =
        selectedDayData is Map && selectedDayData['timeArr'] is List
        ? selectedDayData['timeArr'] as List
        : <dynamic>[];
    final selectedTime = timeOptions
        .where((t) => '${t['value']}' == timeValue)
        .firstOrNull;
    final selectedArea = areas.where((a) => '${a['id']}' == areaId).firstOrNull;
    final minPeople =
        int.tryParse('${(setup['config'] as Map?)?['min'] ?? 1}') ?? 1;
    final maxPeople =
        int.tryParse('${(setup['config'] as Map?)?['max'] ?? 20}') ?? 20;
    final summary = [
      if (selectedDayData is Map) '${selectedDayData['title'] ?? ''}',
      if (selectedDayData is Map) '${selectedDayData['week'] ?? ''}',
      if (selectedTime is Map) '${selectedTime['title'] ?? ''}',
      '$people${l.text('peopleSuffix')}',
      if (selectedType != null) '${selectedType['name'] ?? ''}',
      if (selectedArea != null) '${selectedArea['name'] ?? ''}',
    ].where((value) => value.trim().isNotEmpty).join(' · ');
    return Scaffold(
      appBar: AppBar(title: Text(l.text('reservation'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if ('${app.store['name'] ?? ''}'.isNotEmpty)
                  InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        settings: RouteSettings(
                          name: _webSourceUrl('selectStore'),
                        ),
                        builder: (_) => const StoreSelectPage(),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      child: Row(
                        children: [
                          Icon(Icons.location_on_outlined, color: active),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${app.store['name']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: Colors.black45,
                          ),
                        ],
                      ),
                    ),
                  ),
                Material(
                  color: Colors.white,
                  child: Row(
                    children: [
                      for (final entry in [
                        (0, l.text('tableReservationTab')),
                        (1, l.text('myReservationsTab')),
                      ])
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => tab = entry.$1),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  height: 45,
                                  child: Center(
                                    child: Text(
                                      entry.$2,
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: tab == entry.$1
                                            ? Colors.black
                                            : Colors.black54,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  height: 2,
                                  width: 42,
                                  color: tab == entry.$1
                                      ? active
                                      : Colors.transparent,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: tab == 1
                      ? _history(l, orders)
                      : ListView(
                          padding: const EdgeInsets.only(top: 17, bottom: 18),
                          children: [
                            _reservationOptionStrip([
                              for (var n = minPeople; n <= maxPeople; n++)
                                _reservationPill(
                                  active: active,
                                  selected: people == n,
                                  label: '$n ${l.text('peopleSuffix')}',
                                  onTap: () => setState(() {
                                    people = n;
                                    final eligible = types.where((t) {
                                      final min =
                                          int.tryParse(
                                            '${t['min'] ?? t['minNum'] ?? 0}',
                                          ) ??
                                          0;
                                      final max =
                                          int.tryParse(
                                            '${t['max'] ?? t['maxNum'] ?? 999}',
                                          ) ??
                                          999;
                                      return n >= min && n <= max;
                                    }).toList();
                                    if (eligible.isNotEmpty &&
                                        !eligible.any(
                                          (t) => '${t['id']}' == typeId,
                                        )) {
                                      typeId = '${eligible.first['id']}';
                                    }
                                  }),
                                ),
                            ]),
                            _reservationOptionStrip([
                              for (var i = 0; i < days.length; i++)
                                _reservationPill(
                                  active: active,
                                  selected: selectedDay == i,
                                  label: '${days[i]['title'] ?? ''}',
                                  detail: '${days[i]['week'] ?? ''}',
                                  onTap: () => setState(() {
                                    selectedDay = i;
                                    final available =
                                        days[i]['timeArr'] as List? ?? [];
                                    timeValue = available.isEmpty
                                        ? null
                                        : '${available.first['value']}';
                                  }),
                                ),
                            ]),
                            _reservationOptionStrip([
                              for (final t in timeOptions)
                                _reservationPill(
                                  active: active,
                                  selected: timeValue == '${t['value']}',
                                  label: '${t['title'] ?? ''}',
                                  onTap: () => setState(
                                    () => timeValue = '${t['value']}',
                                  ),
                                ),
                            ]),
                            _reservationOptionStrip([
                              for (final a in areas)
                                _reservationPill(
                                  active: active,
                                  selected: areaId == '${a['id']}',
                                  label: '${a['name'] ?? ''}',
                                  onTap: () =>
                                      setState(() => areaId = '${a['id']}'),
                                ),
                            ]),
                            _reservationOptionStrip([
                              for (final t in types)
                                Builder(
                                  builder: (context) {
                                    final min =
                                        int.tryParse(
                                          '${t['min'] ?? t['minNum'] ?? 0}',
                                        ) ??
                                        0;
                                    final max =
                                        int.tryParse(
                                          '${t['max'] ?? t['maxNum'] ?? 999}',
                                        ) ??
                                        999;
                                    final valid =
                                        people >= min && people <= max;
                                    return _reservationPill(
                                      active: active,
                                      selected: typeId == '${t['id']}',
                                      label: '${t['name'] ?? ''}',
                                      detail: valid
                                          ? null
                                          : people < min
                                          ? '$min ${l.text('peopleSuffix')}+'
                                          : '≤ $max ${l.text('peopleSuffix')}',
                                      enabled: valid,
                                      onTap: () =>
                                          setState(() => typeId = '${t['id']}'),
                                    );
                                  },
                                ),
                            ]),
                          ],
                        ),
                ),
              ],
            ),
      bottomNavigationBar: loading || tab != 0 || days.isEmpty || types.isEmpty
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (depositPerTable > 0)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: const [
                            BoxShadow(color: Color(0x16000000), blurRadius: 8),
                          ],
                        ),
                        child: Text(
                          '${l.text('depositPerTableAmount', args: {'amount': depositPerTable.toStringAsFixed(2)})} · ${l.text('depositNote', args: {'minutes': expiredMinutes})}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    Container(
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [active.withValues(alpha: .65), active],
                        ),
                        borderRadius: BorderRadius.circular(44),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                left: 15,
                                right: 8,
                              ),
                              child: Text(
                                summary,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: _submit,
                            borderRadius: BorderRadius.circular(44),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                              ),
                              child: Text(
                                l.text('reserveNow'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _history(LanguageController l, List<dynamic> values) {
    if (values.isEmpty) return Center(child: Text(l.text('noOrders')));
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 180) {
          _loadMoreReservationOrders();
        }
        return false;
      },
      child: ListView.builder(
        itemCount:
            values.length + (ordersHaveMore || ordersLoadingMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i >= values.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final row = Map<String, dynamic>.from(values[i]);
          final type = row['type'] is Map ? row['type']['name'] : '';
          return Card(
            child: ListTile(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ReservationDetailPage(orderSn: '${row['orderSn'] ?? ''}'),
                ),
              ),
              title: Text('${row['appointmentTime'] ?? row['orderSn'] ?? ''}'),
              subtitle: Text(
                '$type · ${row['person'] ?? ''} ${l.text('peopleSuffix')}',
              ),
              trailing: Text(_reservationStatus(l, row['state'])),
            ),
          );
        },
      ),
    );
  }
}

class ReservationContactPage extends StatefulWidget {
  const ReservationContactPage({
    super.key,
    required this.config,
    required this.selection,
  });
  final Map<String, dynamic> config;
  final Map<String, Object?> selection;
  @override
  State<ReservationContactPage> createState() => _ReservationContactPageState();
}

class _ReservationContactPageState extends State<ReservationContactPage> {
  final contact = TextEditingController();
  final mobile = TextEditingController();
  final notes = TextEditingController();
  int tableCount = 1;
  String sex = '1';
  bool loading = false;
  bool _didSeedContact = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didSeedContact) return;
    _didSeedContact = true;
    final user = AppScope.of(context).app.user;
    contact.text = '${user['nickname'] ?? user['realName'] ?? ''}';
    mobile.text = '${user['mobile'] ?? ''}';
  }

  @override
  void dispose() {
    contact.dispose();
    mobile.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final l = AppScope.of(context).language;
    if (loading) return;
    final phoneValue = mobile.text.trim();
    if (contact.text.trim().isEmpty || phoneValue.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.text('completeReservationInfo'))),
      );
      return;
    }
    if (!RegExp(r'^\+?[0-9][0-9 ()-]{5,19}$').hasMatch(phoneValue)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('invalidPhone'))));
      return;
    }
    if (tableCount < 1) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('minimumTables'))));
      return;
    }
    setState(() => loading = true);
    try {
      final api = AppScope.of(context).app.api;
      final payload = <String, Object?>{
        ...widget.selection,
        'num': tableCount,
        'contact': contact.text.trim(),
        'sex': sex == '1' ? '男' : '女',
        'mobile': mobile.text.trim(),
        'notes': notes.text.trim(),
      };
      final targetStoreId = '${payload['storeId'] ?? ''}';
      final requestHeaders = targetStoreId.isEmpty
          ? const <String, String>{}
          : {'storeId': targetStoreId};
      final checkout = await api.get(
        'tableReserve/checkout',
        query: payload,
        headers: requestHeaders,
      );
      final checkoutData = checkout['value'] is Map
          ? Map<String, dynamic>.from(checkout['value'])
          : checkout;
      final money = double.tryParse('${checkoutData['money'] ?? 0}') ?? 0;
      if (mounted) setState(() => checkedMoney = money);
      if (money > 0 && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('paymentUnavailable'))));
        return;
      }
      final result = await api.post(
        'tableReserveOrder',
        data: payload,
        headers: requestHeaders,
      );
      final resultData = result['value'] is Map
          ? Map<String, dynamic>.from(result['value'])
          : result;
      final orderSn = result['value'] is String
          ? result['value'].toString()
          : resultData['orderSn']?.toString() ?? '';
      if (orderSn.isEmpty) throw StateError(l.text('networkError'));
      if (mounted) {
        Navigator.pop(context, true);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReservationDetailPage(orderSn: orderSn),
          ),
        );
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('networkError'))));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  double? checkedMoney;

  Widget _line(LanguageController l, String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        SizedBox(
          width: 110,
          child: Text(title, style: const TextStyle(color: Colors.black54)),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final user = AppScope.of(context).app.user;
    final selection = widget.selection;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('reservation'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundImage: '${user['avatar'] ?? ''}'.isEmpty
                          ? null
                          : NetworkImage('${user['avatar']}'),
                      child: '${user['avatar'] ?? ''}'.isEmpty
                          ? const Icon(Icons.person_outline)
                          : null,
                    ),
                    title: Text('${user['nickname'] ?? l.text('customer')}'),
                    subtitle: Text(
                      '${AppScope.of(context).app.store['name'] ?? ''}',
                    ),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        TextField(
                          controller: contact,
                          decoration: InputDecoration(
                            labelText: l.text('contactName'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: mobile,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: l.text('phoneNumber'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Text(l.text('gender')),
                            const SizedBox(width: 12),
                            ChoiceChip(
                              label: Text(l.text('female')),
                              selected: sex == '0',
                              onSelected: (_) => setState(() => sex = '0'),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: Text(l.text('male')),
                              selected: sex == '1',
                              onSelected: (_) => setState(() => sex = '1'),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        Row(
                          children: [
                            Expanded(child: Text(l.text('tableCount'))),
                            for (var n = 1; n <= 8; n++)
                              Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: ChoiceChip(
                                  label: Text('$n'),
                                  selected: tableCount == n,
                                  onSelected: (_) =>
                                      setState(() => tableCount = n),
                                ),
                              ),
                          ],
                        ),
                        TextField(
                          controller: notes,
                          maxLength: 25,
                          decoration: InputDecoration(
                            labelText: l.text('remark'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _line(
                          l,
                          l.text('diningTime'),
                          '${selection['appointmentTime'] ?? ''}',
                        ),
                        _line(
                          l,
                          l.text('diningGuests'),
                          '${selection['person'] ?? ''} ${l.text('peopleSuffix')}',
                        ),
                        _line(
                          l,
                          l.text('diningArea'),
                          '${selection['areaName'] ?? ''}',
                        ),
                        _line(
                          l,
                          l.text('tableType'),
                          '${selection['typeName'] ?? ''}',
                        ),
                        if ((double.tryParse('${selection['deposit'] ?? 0}') ??
                                0) >
                            0)
                          _line(
                            l,
                            l.text('reserveAmount'),
                            checkedMoney == null
                                ? '¥${((double.tryParse('${selection['deposit'] ?? 0}') ?? 0) * tableCount).toStringAsFixed(2)}'
                                : '¥${checkedMoney!.toStringAsFixed(2)}',
                          ),
                        if ((double.tryParse('${selection['deposit'] ?? 0}') ??
                                0) >
                            0)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              l.text(
                                'depositUnrefundable',
                                args: {
                                  'minutes': selection['expiredMinutes'] ?? 0,
                                },
                              ),
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: loading ? null : _confirm,
                  child: Text(
                    loading ? l.text('loading') : l.text('reservationNow'),
                  ),
                ),
              ],
            ),
    );
  }
}

class ReservationDetailPage extends StatefulWidget {
  const ReservationDetailPage({super.key, required this.orderSn});
  final String orderSn;
  @override
  State<ReservationDetailPage> createState() => _ReservationDetailPageState();
}

class _ReservationDetailPageState extends State<ReservationDetailPage> {
  Map<String, dynamic> order = {};
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      order = await AppScope.of(context).app.reservationDetail(widget.orderSn);
    } catch (_) {
      order = {};
    }
    if (mounted) setState(() => loading = false);
  }

  Widget _line(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 126,
          child: Text(title, style: const TextStyle(color: Colors.black54)),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final area = order['area'] is Map
        ? Map<String, dynamic>.from(order['area'])
        : <String, dynamic>{};
    final type = order['type'] is Map
        ? Map<String, dynamic>.from(order['type'])
        : <String, dynamic>{};
    final store = order['store'] is Map
        ? Map<String, dynamic>.from(order['store'])
        : <String, dynamic>{};
    final state = '${order['state'] ?? ''}';
    return Scaffold(
      appBar: AppBar(title: Text(l.text('reservationDetails'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : order.isEmpty
          ? Center(child: Text(l.text('noOrders')))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _reservationStatus(l, order['state']),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (state == '2') ...[
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            for (var i = 0; i < 3; i++)
                              Expanded(
                                child: Container(
                                  height: 4,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i <= _reservationProgressIndex(state)
                                        ? Colors.white
                                        : Colors.white54,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final key in [
                              'reservationStep1',
                              'reservationStep2',
                              'reservationStep3',
                            ])
                              Flexible(
                                child: Text(
                                  l.text(key),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                Card(
                  margin: const EdgeInsets.only(top: 18),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (store['name'] != null)
                          Text(
                            '${store['name']}',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        const Divider(height: 24),
                        _line(
                          '${l.text('diningTime')} / ${l.text('diningGuests')}',
                          '${order['appointmentTime'] ?? ''}，${order['person'] ?? ''} ${l.text('peopleSuffix')}',
                        ),
                        _line(
                          '${l.text('diningArea')} / ${l.text('diningLocation')}',
                          '${area['name'] ?? ''} ${type['name'] ?? ''}',
                        ),
                        _line(
                          l.text('contactMethod'),
                          '${order['contact'] ?? ''} ${order['mobile'] ?? ''}',
                        ),
                        if ((double.tryParse('${order['money'] ?? 0}') ?? 0) >
                            0)
                          _line(
                            l.text('depositPerTable'),
                            '¥${order['money']}',
                          ),
                        _line(
                          l.text('orderTime'),
                          '${order['created_at'] ?? ''}',
                        ),
                        _line(
                          l.text('orderNumber'),
                          '${order['orderSn'] ?? widget.orderSn}',
                        ),
                        if ('${order['notes'] ?? ''}'.isNotEmpty)
                          _line(l.text('orderNote'), '${order['notes']}'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

int _reservationProgressIndex(String state) => switch (state) {
  '2' => 0,
  '3' => 1,
  '4' || '5' || '6' => 2,
  _ => -1,
};

class AddressBookPage extends StatefulWidget {
  const AddressBookPage({
    super.key,
    this.selectionMode = false,
    this.initialAddresses,
  });
  final bool selectionMode;
  final List<dynamic>? initialAddresses;

  @override
  State<AddressBookPage> createState() => _AddressBookPageState();
}

class _AddressBookPageState extends State<AddressBookPage> {
  List<dynamic> addresses = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    if (widget.initialAddresses != null) {
      addresses = widget.initialAddresses!;
      loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => loading = true);
    try {
      final result = !forceRefresh && widget.initialAddresses != null
          ? widget.initialAddresses!
          : await AppScope.of(context).app.addressBook();
      if (mounted) setState(() => addresses = result);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppScope.of(context).language.text('networkError')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _edit([Map<String, dynamic>? address]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AddressFormPage(address: address)),
    );
    if (saved == true) _load(forceRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('addressManagement'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : addresses.isEmpty
          ? Center(child: Text(l.text('noAddress')))
          : RefreshIndicator(
              onRefresh: () => _load(forceRefresh: true),
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: addresses.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = Map<String, dynamic>.from(addresses[index]);
                  return Card(
                    child: ListTile(
                      onTap: widget.selectionMode
                          ? () => Navigator.pop(context, item)
                          : () => _edit(item),
                      title: Text(
                        '${item['contact'] ?? ''}  ${item['mobile'] ?? ''}',
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${item['address'] ?? ''} ${item['description'] ?? ''}',
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if ('${item['disable'] ?? 0}' == '1')
                            Text(
                              l.text('addressOutOfRange'),
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                              ),
                            ),
                          if (item['label'] != null)
                            Chip(
                              label: Text(
                                _localizedAddressLabel(l, item['label']),
                              ),
                            ),
                          if (!widget.selectionMode)
                            const Icon(Icons.chevron_right),
                        ],
                      ),
                      enabled:
                          !widget.selectionMode ||
                          '${item['disable'] ?? 0}' != '1',
                    ),
                  );
                },
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: Text(l.text('addAddress')),
      ),
    );
  }
}

String _localizedAddressLabel(LanguageController language, dynamic raw) {
  final value = '$raw';
  return switch (value) {
    '公司' || 'Work' || 'Kantor' => language.text('company'),
    '家' || 'Home' || 'Rumah' => language.text('homeLabel'),
    '学校' || 'School' || 'Sekolah' => language.text('school'),
    _ => value,
  };
}

class _AddressLocationDialog extends StatefulWidget {
  const _AddressLocationDialog({
    required this.mapKey,
    required this.initialCoordinates,
  });

  final String mapKey;
  final String initialCoordinates;

  @override
  State<_AddressLocationDialog> createState() => _AddressLocationDialogState();
}

class _AddressLocationDialogState extends State<_AddressLocationDialog> {
  Map<String, dynamic>? selection;

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final maxHeight = MediaQuery.sizeOf(context).height * .58;
    return AlertDialog(
      title: Text(l.text('shippingAddress')),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: maxHeight.clamp(260.0, 520.0).toDouble(),
              child: addressLocationPicker(
                mapKey: widget.mapKey,
                initialCoordinates: widget.initialCoordinates,
                onLocationSelected: (value) {
                  if (mounted) setState(() => selection = value);
                },
              ),
            ),
            if (selection != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${selection!['address'] ?? ''} ${selection!['name'] ?? ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.text('cancel')),
        ),
        FilledButton(
          onPressed: selection == null
              ? null
              : () => Navigator.pop(context, selection),
          child: Text(l.text('confirm')),
        ),
      ],
    );
  }
}

class _AddressManualPickerDialog extends StatefulWidget {
  const _AddressManualPickerDialog({
    required this.address,
    required this.description,
    required this.latitude,
    required this.longitude,
  });

  final String address;
  final String description;
  final String latitude;
  final String longitude;

  @override
  State<_AddressManualPickerDialog> createState() =>
      _AddressManualPickerDialogState();
}

class _AddressManualPickerDialogState
    extends State<_AddressManualPickerDialog> {
  late final TextEditingController address;
  late final TextEditingController description;
  late final TextEditingController latitude;
  late final TextEditingController longitude;

  @override
  void initState() {
    super.initState();
    address = TextEditingController(text: widget.address);
    description = TextEditingController(text: widget.description);
    latitude = TextEditingController(text: widget.latitude);
    longitude = TextEditingController(text: widget.longitude);
  }

  @override
  void dispose() {
    address.dispose();
    description.dispose();
    latitude.dispose();
    longitude.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return AlertDialog(
      title: Text(l.text('shippingAddress')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: address,
              decoration: InputDecoration(labelText: l.text('shippingAddress')),
            ),
            TextField(
              controller: description,
              decoration: InputDecoration(labelText: l.text('detailedAddress')),
            ),
            TextField(
              controller: latitude,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(labelText: l.text('latitude')),
            ),
            TextField(
              controller: longitude,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(labelText: l.text('longitude')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.text('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            'address': address.text.trim(),
            'name': description.text.trim(),
            'lat': latitude.text.trim(),
            'lng': longitude.text.trim(),
          }),
          child: Text(l.text('confirm')),
        ),
      ],
    );
  }
}

class AddressFormPage extends StatefulWidget {
  const AddressFormPage({super.key, this.address});
  final Map<String, dynamic>? address;

  @override
  State<AddressFormPage> createState() => _AddressFormPageState();
}

class _AddressFormPageState extends State<AddressFormPage> {
  late final TextEditingController contact;
  late final TextEditingController mobile;
  late final TextEditingController address;
  late final TextEditingController description;
  late final TextEditingController lat;
  late final TextEditingController lng;
  String call = '先生';
  String label = '公司';
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.address ?? <String, dynamic>{};
    contact = TextEditingController(text: '${item['contact'] ?? ''}');
    mobile = TextEditingController(
      text:
          '${item['mobile'] ?? AppScope.of(context).app.user['mobile'] ?? ''}',
    );
    address = TextEditingController(text: '${item['address'] ?? ''}');
    description = TextEditingController(text: '${item['description'] ?? ''}');
    lat = TextEditingController(text: '${item['lat'] ?? ''}');
    lng = TextEditingController(text: '${item['lng'] ?? ''}');
    call = '${item['call'] ?? '先生'}';
    label = '${item['label'] ?? '公司'}';
  }

  @override
  void dispose() {
    contact.dispose();
    mobile.dispose();
    address.dispose();
    description.dispose();
    lat.dispose();
    lng.dispose();
    super.dispose();
  }

  Future<void> _chooseLocation() async {
    final app = AppScope.of(context).app;
    final l = AppScope.of(context).language;
    Map<String, dynamic>? selected;
    if (kIsWeb) {
      final basic = app.config['basicSetting'] is Map
          ? Map<String, dynamic>.from(app.config['basicSetting'])
          : <String, dynamic>{};
      final mapKey = '${basic['txKey'] ?? ''}'.trim();
      if (mapKey.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('mapUnavailable'))));
        return;
      }
      final initialLat = lat.text.trim().isNotEmpty
          ? lat.text.trim()
          : '${app.store['latitude'] ?? app.store['lat'] ?? '39.906930'}';
      final initialLng = lng.text.trim().isNotEmpty
          ? lng.text.trim()
          : '${app.store['longitude'] ?? app.store['lng'] ?? '116.397570'}';
      selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _AddressLocationDialog(
          mapKey: mapKey,
          initialCoordinates: '$initialLat,$initialLng',
        ),
      );
    } else {
      selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _AddressManualPickerDialog(
          address: address.text,
          description: description.text,
          latitude: lat.text,
          longitude: lng.text,
        ),
      );
    }
    final result = selected;
    if (result == null || !mounted) return;
    setState(() {
      address.text = '${result['address'] ?? ''}';
      description.text = '${result['name'] ?? ''}';
      lat.text = '${result['lat'] ?? ''}';
      lng.text = '${result['lng'] ?? ''}';
    });
  }

  Future<void> _save() async {
    final l = AppScope.of(context).language;
    if ([
      contact.text,
      mobile.text,
      address.text,
      description.text,
    ].any((v) => v.trim().isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('completeAddressInfo'))));
      return;
    }
    setState(() => saving = true);
    try {
      await AppScope.of(context).app.saveAddress({
        'id': widget.address?['id'] ?? '',
        'contact': contact.text.trim(),
        'call': call,
        'mobile': mobile.text.trim(),
        'address': address.text.trim(),
        'details': address.text.trim(),
        'description': description.text.trim(),
        'label': label,
        'lat': lat.text.trim(),
        'lng': lng.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('networkError'))));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _delete() async {
    final l = AppScope.of(context).language;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l.text('deleteAddressConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l.text('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.text('delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await AppScope.of(context).app.deleteAddress('${widget.address?['id']}');
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.text('networkError'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l.text(widget.address == null ? 'addAddress' : 'editAddress'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: contact,
            decoration: InputDecoration(labelText: l.text('contactName')),
          ),
          const SizedBox(height: 12),
          InputDecorator(
            decoration: InputDecoration(labelText: l.text('gender')),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(value: '先生', label: Text(l.text('male'))),
                ButtonSegment(value: '女士', label: Text(l.text('female'))),
              ],
              selected: {call},
              onSelectionChanged: (v) => setState(() => call = v.first),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: mobile,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: l.text('phoneNumber')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: address,
            decoration: InputDecoration(
              labelText: l.text('shippingAddress'),
              hintText: l.text('selectAddressTip'),
              suffixIcon: IconButton(
                tooltip: l.text('shippingAddress'),
                onPressed: _chooseLocation,
                icon: const Icon(Icons.location_on_outlined),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: description,
            decoration: InputDecoration(
              labelText: l.text('detailedAddress'),
              hintText: l.text('detailedAddressPlaceholder'),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(l.text('addressLabel')),
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [
              for (final value in ['公司', '家', '学校'])
                ButtonSegment(
                  value: value,
                  label: Text(
                    l.text(
                      value == '公司'
                          ? 'company'
                          : value == '家'
                          ? 'homeLabel'
                          : 'school',
                    ),
                  ),
                ),
            ],
            selected: {label},
            onSelectionChanged: (v) => setState(() => label = v.first),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              if (widget.address != null)
                Expanded(
                  child: OutlinedButton(
                    onPressed: _delete,
                    child: Text(l.text('delete')),
                  ),
                ),
              if (widget.address != null) const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: saving ? null : _save,
                  child: Text(l.text('save')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ApiSettingsPage extends StatefulWidget {
  const ApiSettingsPage({super.key});

  @override
  State<ApiSettingsPage> createState() => _ApiSettingsPageState();
}

class _ApiSettingsPageState extends State<ApiSettingsPage> {
  final baseUrl = TextEditingController();
  final tenantId = TextEditingController();
  bool saving = false;
  String? resultMessage;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    baseUrl.text =
        prefs.getString('apiBaseUrl') ?? AppScope.of(context).app.api.baseUrl;
    tenantId.text =
        prefs.getString('uniacid') ?? const String.fromEnvironment('UNIACID');
  }

  @override
  void dispose() {
    baseUrl.dispose();
    tenantId.dispose();
    super.dispose();
  }

  Future<void> _saveAndConnect() async {
    final l = AppScope.of(context).language;
    var root = baseUrl.text.trim().replaceAll(RegExp(r'/+$'), '');
    final parsed = Uri.tryParse(root);
    if (parsed == null ||
        !parsed.hasAuthority ||
        !{'http', 'https'}.contains(parsed.scheme)) {
      setState(() => resultMessage = l.text('apiAddressInvalid'));
      return;
    }
    if (root.toLowerCase().endsWith('/channelapi')) {
      root = root.substring(0, root.length - '/channelApi'.length);
    }
    final tenant = tenantId.text.trim();
    if (tenant.isEmpty) {
      setState(() => resultMessage = l.text('tenantRequired'));
      return;
    }
    setState(() {
      saving = true;
      resultMessage = null;
    });
    await AppScope.of(
      context,
    ).app.reconnectWithApiSettings(baseUrl: root, tenantId: tenant);
    if (!mounted) return;
    final app = AppScope.of(context).app;
    setState(() {
      saving = false;
      resultMessage = app.error == null
          ? l.text('apiConnected')
          : '${l.text('serviceUnavailable')}\n${app.error}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('apiSettings'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(l.text('apiSettingsDescription')),
          const SizedBox(height: 18),
          TextField(
            controller: baseUrl,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: l.text('apiBaseUrl'),
              floatingLabelBehavior: FloatingLabelBehavior.always,
              hintText: 'https://example.com',
              helperText: l.text('apiRootHint'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: tenantId,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l.text('tenantId'),
              floatingLabelBehavior: FloatingLabelBehavior.always,
              border: const OutlineInputBorder(),
            ),
          ),
          if (app.error != null) ...[
            const SizedBox(height: 16),
            Text(
              l.text('serviceUnavailable'),
              style: const TextStyle(color: Colors.deepOrange),
            ),
          ],
          if (resultMessage != null) ...[
            const SizedBox(height: 14),
            SelectableText(resultMessage!),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: saving ? null : _saveAndConnect,
            icon: saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.link),
            label: Text(saving ? l.text('loading') : l.text('saveAndConnect')),
          ),
        ],
      ),
    );
  }
}

class _LanguageSettingsButton extends StatelessWidget {
  const _LanguageSettingsButton({
    required this.language,
    required this.onPressed,
  });

  final LanguageController language;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 6,
    shadowColor: const Color(0x55000000),
    shape: const StadiumBorder(),
    child: InkWell(
      onTap: onPressed,
      customBorder: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.language_outlined,
              size: 20,
              color: Color(0xff007a53),
            ),
            const SizedBox(width: 7),
            Text(
              '${language.text('language')} / Bahasa Indonesia',
              style: const TextStyle(
                color: Color(0xff006747),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});
  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return AnimatedBuilder(
      animation: l,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(l.text('chooseLanguage'))),
        body: Column(
          children: AppLocale.values
              .map(
                (locale) => ListTile(
                  title: Text(l.text(locale.name)),
                  trailing: l.locale == locale
                      ? const Icon(Icons.check, color: Color(0xff007a53))
                      : null,
                  onTap: () => l.set(locale),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class SourceUnavailablePage extends StatelessWidget {
  const SourceUnavailablePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('sourceRouteUnavailable'))),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l.text('sourceRouteUnavailable'),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

Map<String, dynamic> _mealOptionPayload(dynamic raw, int quantity) {
  final item = raw is Map
      ? Map<String, dynamic>.from(raw)
      : <String, dynamic>{};
  final child = item['g'] is Map
      ? Map<String, dynamic>.from(item['g'])
      : <String, dynamic>{};
  final hasChildOptions =
      child['specSwitch'] == 1 ||
      child['attrSwitch'] == 1 ||
      child['materialSwitch'] == 1;
  return {
    'id': item['spuId'] ?? item['id'],
    'name': item['name'] ?? '',
    'num': quantity,
    'price': item['addPrice'] ?? item['price'] ?? 0,
    'logo': item['logo'] ?? '',
    'specMd5': child['specMd5'] ?? item['specMd5'] ?? '',
    'attrData':
        child['attrData'] ??
        (hasChildOptions
            ? {
                'spec': child['ggdata'] ?? '',
                'attr': child['attribute'] ?? '',
                'matal': child['jldata'] ?? '',
                'material': child['material'] ?? <dynamic>[],
              }
            : <String, dynamic>{}),
  };
}

Future<void> _openProductOptions(
  BuildContext context,
  Map<String, dynamic> product,
) async {
  final app = AppScope.of(context).app;
  final language = AppScope.of(context).language;
  try {
    final detail = await app.productDetail('${product['id']}');
    if (detail.isNotEmpty) product = detail;
  } catch (_) {}
  if (!context.mounted) return;
  final specs = product['specData'] is List
      ? product['specData'] as List
      : <dynamic>[];
  final attrs = product['attrData'] is List
      ? product['attrData'] as List
      : <dynamic>[];
  final addons = product['materialData'] is List
      ? product['materialData'] as List
      : <dynamic>[];
  final setMeal = product['setmealData'] is Map
      ? Map<String, dynamic>.from(product['setmealData'])
      : <String, dynamic>{};
  final fixedMealGroups = setMeal['fix'] is List
      ? setMeal['fix'] as List
      : <dynamic>[];
  final matchingMealGroups = setMeal['match'] is List
      ? setMeal['match'] as List
      : <dynamic>[];
  final selectedSpecs = <int, int>{};
  final selectedAttrs = <int, Set<int>>{};
  final addonCounts = <String, int>{};
  final mealCounts = <String, int>{};
  var quantity = 1;
  for (var i = 0; i < specs.length; i++) {
    final values = specs[i]['value'] as List? ?? const [];
    final checked = values.indexWhere(
      (value) => _selectionFlag(value['checkId']),
    );
    if (checked >= 0) selectedSpecs[i] = checked;
  }
  for (var i = 0; i < attrs.length; i++) {
    final values = attrs[i]['value'] as List? ?? const [];
    selectedAttrs[i] = {
      for (var j = 0; j < values.length; j++)
        if (_selectionFlag(values[j]['checkId'])) j,
    };
  }
  for (var i = 0; i < addons.length; i++) {
    final values = addons[i]['materialList'] as List? ?? const [];
    for (var j = 0; j < values.length; j++) {
      if (_selectionFlag(values[j]['checkId']) && values[j]['inventory'] != 0) {
        addonCounts['$i:$j'] = 1;
      }
    }
  }
  for (var i = 0; i < matchingMealGroups.length; i++) {
    final goods = matchingMealGroups[i]['goods'] as List? ?? const [];
    for (var j = 0; j < goods.length; j++) {
      final item = goods[j];
      final count = int.tryParse('${item['num'] ?? 0}') ?? 0;
      if (count > 0) mealCounts['$i:$j'] = count;
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setModal) {
        Map<String, dynamic>? sku;
        if (specs.isNotEmpty && selectedSpecs.length == specs.length) {
          final ids = [
            for (var i = 0; i < specs.length; i++)
              '${(specs[i]['value'] as List)[selectedSpecs[i]!]['id']}',
          ];
          for (final raw in product['skus'] as List? ?? const []) {
            final item = Map<String, dynamic>.from(raw);
            final names = item['specName'] as List? ?? const [];
            if (names.length == ids.length &&
                List.generate(
                  names.length,
                  (i) => '${names[i]['id']}',
                ).asMap().entries.every((e) => e.value == ids[e.key])) {
              sku = item;
              break;
            }
          }
        }
        final chosenAddons = <Map<String, dynamic>>[];
        for (var i = 0; i < addons.length; i++) {
          final group = addons[i];
          final values = group['materialList'] as List? ?? const [];
          for (var j = 0; j < values.length; j++) {
            final count = addonCounts['$i:$j'] ?? 0;
            if (count > 0) {
              chosenAddons.add({
                'id': values[j]['id'],
                'name': values[j]['name'],
                'price': values[j]['price'] ?? 0,
                'num': count,
                'category': group,
              });
            }
          }
        }
        var invalid = specs.isNotEmpty && sku == null;
        for (final group in addons) {
          if ((group['required'] == 1 || group['required'] == true) &&
              !chosenAddons.any(
                (item) => '${item['category']?['id']}' == '${group['id']}',
              )) {
            invalid = true;
          }
        }
        final requiredMealCount = matchingMealGroups.fold<int>(
          0,
          (total, group) =>
              total + (int.tryParse('${group['select'] ?? 0}') ?? 0),
        );
        final selectedMealCount = mealCounts.values.fold<int>(
          0,
          (total, count) => total + count,
        );
        if ('${product['type']}' == '2' &&
            selectedMealCount < requiredMealCount) {
          invalid = true;
        }
        final specNames = sku?['specName'] is List
            ? (sku!['specName'] as List)
                  .map((item) => '${item['name']}')
                  .join(',')
            : '';
        final attrNames = <String>[];
        for (var i = 0; i < attrs.length; i++) {
          final values = attrs[i]['value'] as List? ?? const [];
          for (final j in selectedAttrs[i] ?? <int>{}) {
            if (j < values.length) attrNames.add('${values[j]['name']}');
          }
        }
        final addonNames = chosenAddons
            .map(
              (item) =>
                  '${item['name']}${item['num'] > 1 ? '*${item['num']}' : ''}',
            )
            .join(',');
        final price =
            sku?['price'] ??
            product['singleSpec']?['price'] ??
            product['mixPrice'] ??
            product['price'] ??
            0;
        final displayPrice =
            (double.tryParse('$price') ?? 0) +
            mealCounts.entries.fold<double>(0, (total, entry) {
              final indexes = entry.key.split(':').map(int.parse).toList();
              final item = matchingMealGroups[indexes[0]]['goods'][indexes[1]];
              return total +
                  (double.tryParse(
                            '${item['addPrice'] ?? item['price'] ?? 0}',
                          ) ??
                          0) *
                      entry.value;
            }) +
            chosenAddons.fold<double>(
              0,
              (total, item) =>
                  total +
                  (double.tryParse('${item['price']}') ?? 0) *
                      (int.tryParse('${item['num']}') ?? 1),
            );
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .78,
            child: Column(
              children: [
                ListTile(
                  title: Text(product['name']?.toString() ?? ''),
                  trailing: IconButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (var i = 0; i < specs.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text('${specs[i]['name'] ?? ''}'),
                        ),
                        Wrap(
                          children: [
                            for (
                              var j = 0;
                              j <
                                  (specs[i]['value'] as List? ?? const [])
                                      .length;
                              j++
                            )
                              Builder(
                                builder: (_) {
                                  final value = (specs[i]['value'] as List)[j];
                                  final soldOut =
                                      value['b'] == 0 || value['b'] == false;
                                  return ChoiceChip(
                                    label: Text(
                                      '${value['name']} ¥${value['price'] ?? ''}',
                                    ),
                                    selected: selectedSpecs[i] == j,
                                    onSelected: soldOut
                                        ? null
                                        : (_) => setModal(
                                            () => selectedSpecs[i] = j,
                                          ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ],
                      for (var i = 0; i < attrs.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text('${attrs[i]['name'] ?? ''}'),
                        ),
                        Wrap(
                          children: [
                            for (
                              var j = 0;
                              j <
                                  (attrs[i]['value'] as List? ?? const [])
                                      .length;
                              j++
                            )
                              Builder(
                                builder: (_) {
                                  final value = (attrs[i]['value'] as List)[j];
                                  final selected = selectedAttrs[i] ??= <int>{};
                                  return FilterChip(
                                    label: Text('${value['name']}'),
                                    selected: selected.contains(j),
                                    onSelected: (_) => setModal(() {
                                      if (attrs[i]['state'] == 1) {
                                        selected.contains(j)
                                            ? selected.remove(j)
                                            : selected.add(j);
                                      } else {
                                        selectedAttrs[i] = {j};
                                      }
                                    }),
                                  );
                                },
                              ),
                          ],
                        ),
                      ],
                      if (fixedMealGroups.isNotEmpty ||
                          matchingMealGroups.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 16, bottom: 6),
                          child: Text(
                            language.text('packageOptions'),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        for (final group in fixedMealGroups) ...[
                          if ((group['goods'] as List? ?? const []).isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                '${group['name'] ?? ''}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          for (final item
                              in group['goods'] as List? ?? const [])
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading:
                                  item['logo']?.toString().isNotEmpty == true
                                  ? _networkImage(
                                      '${item['logo']}',
                                      width: 48,
                                      height: 48,
                                    )
                                  : const Icon(Icons.restaurant_menu),
                              title: Text('${item['name'] ?? ''}'),
                              subtitle: Text(
                                '${language.text('quantity')}: ${item['num'] ?? 1}',
                              ),
                              trailing:
                                  (item['isSpec'] == 1 ||
                                      item['isSpec'] == true)
                                  ? Text(
                                      language.text('productRequiredOptions'),
                                    )
                                  : null,
                            ),
                        ],
                        for (var i = 0; i < matchingMealGroups.length; i++) ...[
                          Builder(
                            builder: (context) {
                              final group = matchingMealGroups[i];
                              final goods = group['goods'] as List? ?? const [];
                              final groupSelected = mealCounts.entries
                                  .where((entry) => entry.key.startsWith('$i:'))
                                  .fold<int>(
                                    0,
                                    (sum, entry) => sum + entry.value,
                                  );
                              final groupLimit =
                                  int.tryParse('${group['select'] ?? 0}') ?? 0;
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 12,
                                      bottom: 4,
                                    ),
                                    child: Text(
                                      '${group['name'] ?? ''} · ${goods.length}${language.text('chooseFrom')}$groupLimit',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  for (var j = 0; j < goods.length; j++)
                                    Builder(
                                      builder: (context) {
                                        final item = goods[j];
                                        final key = '$i:$j';
                                        final count = mealCounts[key] ?? 0;
                                        final limitReached =
                                            groupSelected >= groupLimit;
                                        return ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading:
                                              item['logo']
                                                      ?.toString()
                                                      .isNotEmpty ==
                                                  true
                                              ? _networkImage(
                                                  '${item['logo']}',
                                                  width: 48,
                                                  height: 48,
                                                )
                                              : const Icon(
                                                  Icons.restaurant_menu,
                                                ),
                                          title: Text('${item['name'] ?? ''}'),
                                          subtitle: Text(
                                            '¥${item['addPrice'] ?? item['price'] ?? 0}',
                                          ),
                                          trailing: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                onPressed: count == 0
                                                    ? null
                                                    : () => setModal(() {
                                                        final next = count - 1;
                                                        if (next == 0) {
                                                          mealCounts.remove(
                                                            key,
                                                          );
                                                        } else {
                                                          mealCounts[key] =
                                                              next;
                                                        }
                                                      }),
                                                icon: const Icon(
                                                  Icons.remove_circle_outline,
                                                ),
                                              ),
                                              Text('$count'),
                                              IconButton(
                                                onPressed:
                                                    limitReached ||
                                                        groupLimit <= 0
                                                    ? null
                                                    : () => setModal(
                                                        () => mealCounts[key] =
                                                            count + 1,
                                                      ),
                                                icon: const Icon(
                                                  Icons.add_circle_outline,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ],
                      for (var i = 0; i < addons.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            '${addons[i]['name'] ?? ''}${(addons[i]['required'] == 1 || addons[i]['required'] == true) ? ' · ${language.text('required')}' : ''}',
                          ),
                        ),
                        for (
                          var j = 0;
                          j <
                              (addons[i]['materialList'] as List? ?? const [])
                                  .length;
                          j++
                        )
                          Builder(
                            builder: (_) {
                              final item =
                                  (addons[i]['materialList'] as List)[j];
                              final key = '$i:$j';
                              final count = addonCounts[key] ?? 0;
                              final inventory = int.tryParse(
                                '${item['inventory'] ?? ''}',
                              );
                              return ListTile(
                                title: Text(
                                  '${item['name']} ¥${item['price'] ?? 0}',
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      onPressed: count == 0
                                          ? null
                                          : () => setModal(() {
                                              addonCounts[key] = count - 1;
                                            }),
                                      icon: const Icon(Icons.remove),
                                    ),
                                    Text('$count'),
                                    IconButton(
                                      onPressed:
                                          inventory != null &&
                                              count >= inventory
                                          ? null
                                          : () => setModal(() {
                                              addonCounts[key] = count + 1;
                                            }),
                                      icon: const Icon(Icons.add),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Text('¥${displayPrice.toStringAsFixed(2)}'),
                      IconButton(
                        onPressed: quantity <= 1
                            ? null
                            : () => setModal(() => quantity--),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text('$quantity'),
                      IconButton(
                        onPressed: () => setModal(() => quantity++),
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: invalid
                            ? null
                            : () async {
                                final selection = Map<String, dynamic>.from(
                                  product,
                                );
                                selection['specInfo'] = sku;
                                selection['specMd5'] =
                                    sku?['specMd5'] ??
                                    product['singleSpec']?['specMd5'] ??
                                    '';
                                selection['ggdata'] = specNames;
                                selection['attribute'] = attrNames.join(',');
                                selection['jldata'] = addonNames;
                                selection['material'] = chosenAddons
                                    .map(
                                      (item) => {
                                        'id': item['id'],
                                        'name': item['name'],
                                        'num': item['num'],
                                      },
                                    )
                                    .toList();
                                if ('${product['type']}' == '2')
                                  selection['setMealData'] = {
                                    'setMealData': [
                                      for (final group in fixedMealGroups)
                                        for (final item
                                            in group['goods'] as List? ??
                                                const [])
                                          _mealOptionPayload(
                                            item,
                                            int.tryParse(
                                                  '${item['num'] ?? 1}',
                                                ) ??
                                                1,
                                          ),
                                      for (
                                        var i = 0;
                                        i < matchingMealGroups.length;
                                        i++
                                      )
                                        for (
                                          var j = 0;
                                          j <
                                              (matchingMealGroups[i]['goods']
                                                          as List? ??
                                                      const [])
                                                  .length;
                                          j++
                                        )
                                          if ((mealCounts['$i:$j'] ?? 0) > 0)
                                            _mealOptionPayload(
                                              matchingMealGroups[i]['goods'][j],
                                              mealCounts['$i:$j']!,
                                            ),
                                    ],
                                    'tcdata': [
                                      for (final group in fixedMealGroups)
                                        for (final item
                                            in group['goods'] as List? ??
                                                const [])
                                          '${item['name']}${(int.tryParse('${item['num'] ?? 1}') ?? 1) > 1 ? '*${item['num']}' : ''}',
                                      for (
                                        var i = 0;
                                        i < matchingMealGroups.length;
                                        i++
                                      )
                                        for (
                                          var j = 0;
                                          j <
                                              (matchingMealGroups[i]['goods']
                                                          as List? ??
                                                      const [])
                                                  .length;
                                          j++
                                        )
                                          if ((mealCounts['$i:$j'] ?? 0) > 0)
                                            '${matchingMealGroups[i]['goods'][j]['name']}${mealCounts['$i:$j']! > 1 ? '*${mealCounts['$i:$j']}' : ''}',
                                    ].join(','),
                                  };
                                try {
                                  await app.add(selection, quantity: quantity);
                                  if (context.mounted) {
                                    Navigator.pop(sheetContext);
                                  }
                                } catch (error) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('$error')),
                                    );
                                  }
                                }
                              },
                        child: Text(language.text('addToCart')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class SourceImageCarousel extends StatefulWidget {
  const SourceImageCarousel({
    super.key,
    required this.images,
    required this.height,
    required this.topRadius,
    required this.bottomRadius,
    required this.interval,
    required this.duration,
    required this.builder,
  });

  final List<Map> images;
  final double height;
  final double topRadius;
  final double bottomRadius;
  final int interval;
  final int duration;
  final Widget Function(Map item) builder;

  @override
  State<SourceImageCarousel> createState() => _SourceImageCarouselState();
}

class _SourceImageCarouselState extends State<SourceImageCarousel> {
  final controller = PageController();
  Timer? timer;
  int page = 0;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant SourceImageCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.images.length != widget.images.length ||
        oldWidget.interval != widget.interval) {
      _startTimer();
    }
  }

  void _startTimer() {
    timer?.cancel();
    if (widget.images.length < 2) return;
    timer = Timer.periodic(
      Duration(seconds: widget.interval.clamp(1, 60).toInt()),
      (_) {
        if (!controller.hasClients) return;
        controller.nextPage(
          duration: Duration(
            milliseconds: widget.duration.clamp(100, 3000).toInt(),
          ),
          curve: Curves.easeInOut,
        );
      },
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(widget.topRadius.clamp(0, 120).toDouble()),
      bottom: Radius.circular(widget.bottomRadius.clamp(0, 120).toDouble()),
    ),
    child: SizedBox(
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: controller,
            itemBuilder: (context, index) =>
                widget.builder(widget.images[index % widget.images.length]),
            onPageChanged: (value) => setState(() => page = value),
          ),
          if (widget.images.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 8,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var index = 0; index < widget.images.length; index++)
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: page % widget.images.length == index
                            ? Colors.white
                            : const Color(0xffcccccc),
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _DashedDividerPainter extends CustomPainter {
  const _DashedDividerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height.clamp(1, 8);
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(x + 6, size.height / 2),
        paint,
      );
      x += 12;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedDividerPainter oldDelegate) =>
      oldDelegate.color != color;
}

Widget _networkImage(
  String url, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
}) => url.isEmpty
    ? Container(
        width: width,
        height: height,
        color: const Color(0xfff0f0f0),
        alignment: Alignment.center,
        child: const Icon(Icons.restaurant, color: Colors.black26),
      )
    : Image.network(
        url,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => Container(
          width: width,
          height: height,
          color: const Color(0xfff0f0f0),
          alignment: Alignment.center,
          child: const Icon(Icons.restaurant, color: Colors.black26),
        ),
      );

Widget _couponQrImage(String source, double size) {
  final value = source.trim();
  if (value.startsWith('http://') || value.startsWith('https://')) {
    return Image.network(
      value,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => SizedBox.square(
        dimension: size,
        child: const Icon(Icons.broken_image_outlined, size: 44),
      ),
    );
  }
  final encoded = value.startsWith('data:') && value.contains(',')
      ? value.substring(value.indexOf(',') + 1)
      : value;
  try {
    return Image.memory(
      base64Decode(encoded),
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => SizedBox.square(
        dimension: size,
        child: const Icon(Icons.broken_image_outlined, size: 44),
      ),
    );
  } catch (_) {
    return SizedBox.square(
      dimension: size,
      child: const Icon(Icons.broken_image_outlined, size: 44),
    );
  }
}

bool _selectionFlag(dynamic value) =>
    value == true || value == 1 || '$value' == '1';

class ContactUsPage extends StatelessWidget {
  const ContactUsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final basic = app.config['basicSetting'] is Map
        ? Map<String, dynamic>.from(app.config['basicSetting'])
        : <String, dynamic>{};
    final relation = basic['relation'] is List
        ? (basic['relation'] as List).map((value) => '$value').toSet()
        : <String>{};
    final qr = '${basic['qrCode'] ?? ''}';
    final wechat = '${basic['wechaID'] ?? ''}';
    final phone = '${basic['phone'] ?? ''}';
    final connect = '${basic['connect'] ?? ''}';
    final showContact =
        relation.contains('1') ||
        qr.isNotEmpty ||
        wechat.isNotEmpty ||
        phone.isNotEmpty;
    final showService = relation.contains('2');
    return Scaffold(
      appBar: AppBar(title: Text(l.text('contactUs'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (showContact)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(
                      l.text('contactUs'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (qr.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      GestureDetector(
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (dialogContext) => Dialog(
                            child: InteractiveViewer(
                              child: _networkImage(qr, width: 320, height: 320),
                            ),
                          ),
                        ),
                        child: _networkImage(qr, width: 240, height: 240),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l.text('scanQrHint'),
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                    if (wechat.isNotEmpty)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(wechat),
                        trailing: TextButton(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: wechat),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l.text('copyWechat'))),
                              );
                            }
                          },
                          child: Text(l.text('copyWechat')),
                        ),
                      ),
                    if (phone.isNotEmpty)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(phone),
                        trailing: TextButton(
                          onPressed: () => openExternalUrl('tel:$phone'),
                          child: Text(l.text('callNow')),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (showService)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: FilledButton(
                onPressed: connect.isEmpty
                    ? null
                    : () => openExternalUrl(connect),
                child: Text(l.text('onlineService')),
              ),
            ),
        ],
      ),
    );
  }
}

class ExternalWebPage extends StatelessWidget {
  const ExternalWebPage({super.key, required this.url, this.title});
  final String url;
  final String? title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        title?.isNotEmpty == true ? title! : Uri.tryParse(url)?.host ?? '',
      ),
    ),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.open_in_browser, size: 48),
          const SizedBox(height: 12),
          Text(AppScope.of(context).language.text('opensInBrowser')),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: SelectableText(url, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => openExternalUrl(url),
            icon: const Icon(Icons.open_in_new),
            label: Text(AppScope.of(context).language.text('openLink')),
          ),
        ],
      ),
    ),
  );
}

class HelpCenterPage extends StatefulWidget {
  const HelpCenterPage({super.key});

  @override
  State<HelpCenterPage> createState() => _HelpCenterPageState();
}

class _HelpCenterPageState extends State<HelpCenterPage> {
  bool loading = true;
  List<dynamic> articles = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await AppScope.of(context).app.pagedData('helpers');
      articles = _pageList(response);
    } catch (_) {
      articles = [];
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('helpCenter'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : articles.isEmpty
          ? Center(child: Text(l.text('noMore')))
          : ListView.separated(
              itemCount: articles.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final article = Map<String, dynamic>.from(articles[index]);
                return ListTile(
                  tileColor: Colors.white,
                  title: Text('${article['name'] ?? article['title'] ?? ''}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(
                        '${article['name'] ?? article['title'] ?? ''}',
                      ),
                      content: SingleChildScrollView(
                        child: _RichHtmlContent(content: article['body']),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text(l.text('confirm')),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class InfoContentPage extends StatelessWidget {
  const InfoContentPage({
    super.key,
    required this.contentKey,
    this.title,
    this.content,
  });
  final String contentKey;
  final String? title;
  final Object? content;

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final app = AppScope.of(context).app;
    final basic = app.config['basicSetting'] is Map
        ? Map<String, dynamic>.from(app.config['basicSetting'])
        : <String, dynamic>{};
    final resolvedTitle =
        title ??
        (contentKey == 'aboutUs'
            ? l.text('aboutUs')
            : (basic['agreementTitle']?.toString().isNotEmpty ?? false)
            ? basic['agreementTitle'].toString()
            : l.text('userAgreement'));
    return Scaffold(
      appBar: AppBar(title: Text(resolvedTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _RichHtmlContent(content: content ?? basic[contentKey]),
      ),
    );
  }
}

class _RichHtmlContent extends StatelessWidget {
  const _RichHtmlContent({required this.content});

  final Object? content;

  @override
  Widget build(BuildContext context) {
    final source = content?.toString() ?? '';
    if (source.trim().isEmpty) return const SizedBox.shrink();
    final baseStyle =
        Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.55) ??
        const TextStyle(fontSize: 14, height: 1.55);
    final styleStack = <TextStyle>[baseStyle];
    final styleTagStack = <String>[];
    final blocks = <Widget>[];
    final spans = <InlineSpan>[];
    var alignment = TextAlign.start;

    void flush({double spacing = 8}) {
      if (spans.isEmpty) return;
      blocks.add(
        Align(
          alignment: alignment == TextAlign.center
              ? Alignment.center
              : alignment == TextAlign.right
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: SelectableText.rich(
            TextSpan(children: List<InlineSpan>.from(spans)),
            textAlign: alignment,
          ),
        ),
      );
      spans.clear();
      if (spacing > 0) blocks.add(SizedBox(height: spacing));
    }

    for (final match in RegExp(r'<[^>]*>|[^<]+').allMatches(source)) {
      final token = match.group(0) ?? '';
      if (!token.startsWith('<')) {
        final text = _decodeHtmlEntities(token);
        if (text.isNotEmpty) {
          spans.add(TextSpan(text: text, style: styleStack.last));
        }
        continue;
      }
      final tag = token.toLowerCase();
      if (tag.startsWith('<img')) {
        flush(spacing: 4);
        final src = RegExp(
          r'''\bsrc\s*=\s*["']([^"']+)["']''',
          caseSensitive: false,
        ).firstMatch(token)?.group(1);
        final imageUrl = _decodeHtmlEntities(src ?? '');
        if (imageUrl.isNotEmpty) {
          blocks.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Image.network(
                imageUrl,
                width: double.infinity,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          );
        }
        continue;
      }
      if (tag.startsWith('<br')) {
        spans.add(const TextSpan(text: '\n'));
        continue;
      }
      final closing = tag.startsWith('</');
      final name = RegExp(r'</?\s*([a-z0-9]+)').firstMatch(tag)?.group(1) ?? '';
      final blockTag = {
        'p',
        'div',
        'section',
        'article',
        'li',
        'h1',
        'h2',
        'h3',
      }.contains(name);
      if (blockTag && closing) flush();
      if (blockTag) {
        final align = RegExp(
          r'text-align\s*:\s*(center|right|left)',
        ).firstMatch(token.toLowerCase())?.group(1);
        if (align != null) {
          alignment = switch (align) {
            'center' => TextAlign.center,
            'right' => TextAlign.right,
            _ => TextAlign.left,
          };
        }
        if (closing) alignment = TextAlign.start;
      }
      if (closing) {
        final styleIndex = styleTagStack.lastIndexOf(name);
        if (styleIndex >= 0) {
          while (styleTagStack.length > styleIndex) {
            styleTagStack.removeLast();
            styleStack.removeLast();
          }
        }
        continue;
      }
      var style = styleStack.last;
      if (name == 'b' || name == 'strong') {
        style = style.copyWith(fontWeight: FontWeight.bold);
      } else if (name == 'i' || name == 'em') {
        style = style.copyWith(fontStyle: FontStyle.italic);
      } else if (name == 'u') {
        style = style.copyWith(decoration: TextDecoration.underline);
      } else if (name == 'h1' || name == 'h2' || name == 'h3') {
        style = style.copyWith(
          fontSize: name == 'h1'
              ? 24
              : name == 'h2'
              ? 20
              : 17,
          fontWeight: FontWeight.bold,
        );
      }
      final colorValue = RegExp(
        r'color\s*:\s*(#[0-9a-f]{3,8})',
        caseSensitive: false,
      ).firstMatch(token)?.group(1);
      final color = _parseColor(colorValue);
      if (color != null) style = style.copyWith(color: color);
      final fontSize = RegExp(
        r'font-size\s*:\s*([0-9.]+)\s*(px|pt)?',
        caseSensitive: false,
      ).firstMatch(token);
      final size = double.tryParse(fontSize?.group(1) ?? '');
      if (size != null) {
        style = style.copyWith(
          fontSize: fontSize?.group(2)?.toLowerCase() == 'pt'
              ? size * 1.333
              : size,
        );
      }
      if (style != styleStack.last) {
        styleStack.add(style);
        styleTagStack.add(name);
      }
    }
    flush(spacing: 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocks,
    );
  }
}

String _decodeHtmlEntities(String value) => value
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAllMapped(RegExp(r'&#(x[0-9a-f]+|[0-9]+);', caseSensitive: false), (
      match,
    ) {
      final entity = match.group(1) ?? '';
      final radix = entity.toLowerCase().startsWith('x') ? 16 : 10;
      final digits = radix == 16 ? entity.substring(1) : entity;
      final code = int.tryParse(digits, radix: radix);
      return code == null ? match.group(0)! : String.fromCharCode(code);
    });

class GiftCardPage extends StatelessWidget {
  const GiftCardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('giftCard'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const GiftCardRedeemPage()),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.card_giftcard_outlined),
                      const SizedBox(width: 12),
                      Expanded(child: Text(l.text('redeemGiftCard'))),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.card_giftcard_outlined,
                    size: 74,
                    color: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 10),
                  Text(l.text('noGiftCards')),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Row(
              children: [
                _giftHistoryButton(context, l.text('pastGiftCards'), 'past'),
                _giftHistoryButton(context, l.text('cardHistory'), 'received'),
                _giftHistoryButton(context, l.text('giftHistory'), 'gifted'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _giftHistoryButton(BuildContext context, String title, String kind) =>
      Expanded(
        child: TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => GiftCardHistoryPage(kind: kind, title: title),
            ),
          ),
          child: Text(title, textAlign: TextAlign.center),
        ),
      );
}

class GiftCardRedeemPage extends StatefulWidget {
  const GiftCardRedeemPage({super.key});

  @override
  State<GiftCardRedeemPage> createState() => _GiftCardRedeemPageState();
}

class _GiftCardRedeemPageState extends State<GiftCardRedeemPage> {
  final code = TextEditingController();

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('redeemGiftCard'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          controller: code,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: l.text('enterGiftCode'),
            filled: true,
            fillColor: Colors.white,
            suffixIcon: IconButton(
              onPressed: code.clear,
              icon: const Icon(Icons.clear),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: code.text.trim().isEmpty
                    ? const Color(0xff999999)
                    : Theme.of(context).colorScheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: code.text.trim().isEmpty
                  ? null
                  : () => ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(l.text('giftCardRedeemUnavailable')),
                      ),
                    ),
              child: Text(l.text('confirmRedemption')),
            ),
          ),
        ),
      ),
    );
  }
}

class GiftCardHistoryPage extends StatelessWidget {
  const GiftCardHistoryPage({
    super.key,
    required this.kind,
    required this.title,
  });
  final String kind;
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.card_giftcard_outlined,
            size: 72,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 10),
          Text(AppScope.of(context).language.text('noGiftCards')),
        ],
      ),
    ),
  );
}

class InvitationPage extends StatefulWidget {
  const InvitationPage({super.key, this.partyAid});
  final String? partyAid;

  @override
  State<InvitationPage> createState() => _InvitationPageState();
}

class _InvitationPageState extends State<InvitationPage> {
  bool loading = true;
  bool working = false;
  Map<String, dynamic> data = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = AppScope.of(context).app;
    try {
      data = !app.isLoggedIn
          ? {}
          : widget.partyAid == null
          ? await app.invitationActivity()
          : await app.invitedMember(widget.partyAid!);
    } catch (_) {
      data = {};
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _share() async {
    final app = AppScope.of(context).app;
    final userId = '${app.user['id'] ?? ''}';
    final base = customerWebUrl.isNotEmpty
        ? customerWebUrl
        : Uri.base.toString();
    final uri = Uri.parse(base).replace(
      queryParameters: {...Uri.parse(base).queryParameters, 'partyAid': userId},
    );
    await SharePlus.instance.share(ShareParams(uri: uri, text: ''));
  }

  Future<void> _join() async {
    setState(() => working = true);
    try {
      await AppScope.of(context).app.joinInvitation(widget.partyAid!);
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
    if (mounted) setState(() => working = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final activity = data['activity'] is Map
        ? Map<String, dynamic>.from(data['activity'])
        : <String, dynamic>{};
    final owner = widget.partyAid == null;
    final partyA = data['partyA'] is Map
        ? Map<String, dynamic>.from(data['partyA'])
        : <String, dynamic>{};
    final partyB = data['partyB'] is Map
        ? Map<String, dynamic>.from(data['partyB'])
        : <String, dynamic>{};
    final ended = '${activity['subState'] ?? ''}' == '0';
    return Scaffold(
      appBar: AppBar(
        title: Text(l.text('inviteRewards')),
        actions: [
          if (owner && activity.isNotEmpty)
            IconButton(
              tooltip: l.text('invitationRules'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => InvitationRulesPage(activity: activity),
                ),
              ),
              icon: const Icon(Icons.info_outline),
            ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : activity.isEmpty
          ? Center(
              child:
                  widget.partyAid != null &&
                      !AppScope.of(context).app.isLoggedIn
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l.text('loginToClaim')),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () async {
                            final result = await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LoginPage(),
                              ),
                            );
                            if (result == true) _load();
                          },
                          child: Text(l.text('login')),
                        ),
                      ],
                    )
                  : Text(l.text('activityEnded')),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (owner && activity['partyAPage'] is Map)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: _networkImage(
                      '${activity['partyAPage']['image'] ?? ''}',
                      height: 220,
                    ),
                  ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${activity['title'] ?? activity['name'] ?? l.text('inviteRewards')}',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${activity['startTime'] ?? ''} — ${activity['endTime'] ?? ''}',
                          style: const TextStyle(color: Colors.black54),
                        ),
                        if (owner) ...[
                          const Divider(height: 28),
                          Row(
                            children: [
                              _inviteMetric(
                                l.text('assistCount'),
                                partyA['partyBCount'] ?? 0,
                              ),
                              _inviteMetric(
                                l.text('couponCount'),
                                partyA['couponCount'] ?? 0,
                              ),
                              _inviteMetric(
                                l.text('points'),
                                partyA['integral'] ?? 0,
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (owner)
                  FilledButton.icon(
                    onPressed: ended ? null : _share,
                    icon: const Icon(Icons.share),
                    label: Text(
                      ended ? l.text('activityEnded') : l.text('inviteNow'),
                    ),
                  )
                else if (partyB.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(l.text('invitationAlreadyJoined')),
                    ),
                  )
                else
                  FilledButton(
                    onPressed: ended || working ? null : _join,
                    child: Text(
                      working ? l.text('loading') : l.text('claimReward'),
                    ),
                  ),
                if (owner)
                  OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => InvitationPosterPage(
                          id: '${activity['id'] ?? ''}',
                          distribution: false,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.image_outlined),
                    label: Text(l.text('sharePoster')),
                  ),
                if (owner)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.text('myRewards')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => InvitationRecordsPage(
                          activityId: '${activity['id']}',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _inviteMetric(String title, Object value) => Expanded(
    child: Column(
      children: [
        Text(
          '$value',
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(title, style: const TextStyle(color: Colors.black54)),
      ],
    ),
  );
}

class InvitationRulesPage extends StatelessWidget {
  const InvitationRulesPage({super.key, required this.activity});
  final Map<String, dynamic> activity;

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final partyA = activity['partyA'] is Map
        ? Map<String, dynamic>.from(activity['partyA'])
        : <String, dynamic>{};
    final partyB = activity['partyB'] is Map
        ? Map<String, dynamic>.from(activity['partyB'])
        : <String, dynamic>{};
    final type = '${partyA['type'] ?? ''}';
    return Scaffold(
      appBar: AppBar(title: Text(l.text('invitationRules'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.text('activityInfo'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${activity['title'] ?? activity['name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${activity['startTime'] ?? ''} — ${activity['endTime'] ?? ''}',
                  ),
                  const SizedBox(height: 6),
                  Text(l.text('activityAudience')),
                  const SizedBox(height: 6),
                  Text(
                    '${l.text('activityType')}: ${l.text(switch (type) {
                      '1' => 'singleReward',
                      '2' => 'recurringReward',
                      '3' => 'tieredReward',
                      _ => 'activityType',
                    })}',
                  ),
                ],
              ),
            ),
          ),
          if (partyA['giveData'] != null)
            _invitationRuleCard(
              context,
              l,
              l.text('inviterReward'),
              partyA['giveData'],
              includeThreshold: true,
            ),
          if (partyB['partyB'] is Map &&
              ('${partyB['partyB']['switch'] ?? ''}' == '1' ||
                  partyB['partyB']['switch'] == true))
            _invitationRuleCard(
              context,
              l,
              l.text('registrationRewardDetail'),
              partyB['partyB'],
            ),
          if (partyB['firstPay'] is Map &&
              ('${partyB['firstPay']['switch'] ?? ''}' == '1' ||
                  partyB['firstPay']['switch'] == true))
            _invitationRuleCard(
              context,
              l,
              l.text('firstPurchaseReward'),
              partyB['firstPay'],
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.text('activityDescription'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _RichHtmlContent(
                    content: activity['contents'] ?? activity['content'],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _invitationRuleCard(
  BuildContext context,
  LanguageController language,
  String title,
  dynamic source, {
  bool includeThreshold = false,
}) {
  final entries = source is List
      ? source
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
      : source is Map
      ? [Map<String, dynamic>.from(source)]
      : <Map<String, dynamic>>[];
  if (entries.isEmpty) return const SizedBox.shrink();
  return Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(language.text('immediateReward')),
          for (final entry in entries) ...[
            const SizedBox(height: 8),
            if (includeThreshold && entry['person'] != null)
              Text(
                language.text(
                  'inviteThreshold',
                  args: {'count': entry['person'] as Object},
                ),
              ),
            if ('${entry['integralSwitch'] ?? ''}' == '1' ||
                entry['integralSwitch'] == true)
              Text(
                language.text(
                  'rewardPoints',
                  args: {'count': entry['integral'] ?? 0},
                ),
              ),
            if (entry['couponSwitch'] == true ||
                '${entry['couponSwitch'] ?? ''}' == '1')
              Text(
                language.text(
                  'rewardCoupons',
                  args: {
                    'count':
                        (entry['couponData'] is List
                                ? (entry['couponData'] as List)
                                : const [])
                            .fold<int>(
                              0,
                              (total, row) =>
                                  total +
                                  (int.tryParse(
                                        '${row is Map ? row['num'] : 0}',
                                      ) ??
                                      0),
                            ),
                  },
                ),
              ),
            if (entry['couponSwitch'] == true ||
                '${entry['couponSwitch'] ?? ''}' == '1')
              for (final couponRow
                  in (entry['couponData'] is List
                      ? entry['couponData'] as List
                      : const <dynamic>[]))
                if (couponRow is Map)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${(couponRow['coupon'] is Map ? couponRow['coupon']['name'] : null) ?? ''}',
                    ),
                    trailing: Text('×${couponRow['num'] ?? 0}'),
                  ),
          ],
        ],
      ),
    ),
  );
}

class InvitationRecordsPage extends StatefulWidget {
  const InvitationRecordsPage({super.key, required this.activityId});
  final String activityId;

  @override
  State<InvitationRecordsPage> createState() => _InvitationRecordsPageState();
}

class _InvitationRecordsPageState extends State<InvitationRecordsPage> {
  int tab = 0;
  bool loading = true;
  Map<String, dynamic> data = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      data = await AppScope.of(
        context,
      ).app.invitationRecords(widget.activityId, owner: tab == 0);
    } catch (_) {
      data = {};
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final partyA = data['partyA'] is Map
        ? Map<String, dynamic>.from(data['partyA'])
        : <String, dynamic>{};
    final partyB = data['partyB'] is Map
        ? Map<String, dynamic>.from(data['partyB'])
        : <String, dynamic>{};
    final invitees = partyA['partyBList'] is List
        ? partyA['partyBList'] as List
        : <dynamic>[];
    final user = partyB['partyAUser'] is Map
        ? Map<String, dynamic>.from(partyB['partyAUser'])
        : <String, dynamic>{};
    return Scaffold(
      appBar: AppBar(title: Text(l.text('myRewards'))),
      body: Column(
        children: [
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, label: Text(l.text('inviteRewards'))),
              ButtonSegment(value: 1, label: Text(l.text('assistedRewards'))),
            ],
            selected: {tab},
            onSelectionChanged: (value) {
              setState(() => tab = value.first);
              _load();
            },
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : tab == 0
                ? invitees.isEmpty
                      ? Center(child: Text(l.text('noRewards')))
                      : ListView(
                          children: [
                            ListTile(
                              title: Text(
                                '${l.text('registeredInvitees')}: ${partyA['partyBCount'] ?? invitees.length}',
                              ),
                              subtitle: Text(
                                '${l.text('points')}: ${partyA['integral'] ?? 0} · ${l.text('coupons')}: ${partyA['couponCount'] ?? 0}',
                              ),
                            ),
                            for (final raw in invitees)
                              if (raw is Map)
                                ListTile(
                                  title: Text(
                                    '${raw['user'] is Map ? raw['user']['mobile'] ?? '' : ''}',
                                  ),
                                  subtitle: Text('${raw['created_at'] ?? ''}'),
                                ),
                          ],
                        )
                : partyB.isEmpty
                ? Center(child: Text(l.text('noRewards')))
                : ListView(
                    children: [
                      ListTile(
                        title: Text(
                          '${l.text('invitedBy')}: ${user['mobile'] ?? ''}',
                        ),
                        subtitle: Text(
                          '${l.text('registrationReward')}: ${partyB['partyBstate'] ?? 0} · ${l.text('firstOrderReward')}: ${partyB['firstPayState'] ?? 0}',
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class InvitationPosterPage extends StatefulWidget {
  const InvitationPosterPage({
    super.key,
    required this.id,
    required this.distribution,
  });
  final String id;
  final bool distribution;

  @override
  State<InvitationPosterPage> createState() => _InvitationPosterPageState();
}

class _InvitationPosterPageState extends State<InvitationPosterPage> {
  bool loading = true;
  Object? error;
  String image = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final app = AppScope.of(context).app;
      final response = widget.distribution
          ? await app.api.get('partner/share')
          : await app.api.get('oldWithNew/shear/${widget.id}');
      final value =
          response['value'] ??
          response['data'] ??
          response['image'] ??
          response['url'] ??
          '';
      image = value is String ? value : '';
    } catch (e) {
      error = e;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('sharePoster'))),
      body: Center(
        child: loading
            ? const CircularProgressIndicator()
            : error != null
            ? Text('$error')
            : image.isEmpty
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.all(12),
                child: image.startsWith('data:image')
                    ? Image.memory(
                        base64Decode(image.substring(image.indexOf(',') + 1)),
                        fit: BoxFit.contain,
                      )
                    : Image.network(image, fit: BoxFit.contain),
              ),
      ),
    );
  }
}

class DistributionHomePage extends StatefulWidget {
  const DistributionHomePage({super.key});

  @override
  State<DistributionHomePage> createState() => _DistributionHomePageState();
}

class _DistributionHomePageState extends State<DistributionHomePage> {
  bool loading = true;
  Map<String, dynamic> partner = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      partner = await AppScope.of(context).app.partnerAccount();
    } catch (_) {
      partner = {};
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _sharePartnerLink() async {
    final app = AppScope.of(context).app;
    final base = customerWebUrl.isNotEmpty
        ? customerWebUrl
        : Uri.base.toString();
    final parsed = Uri.parse(base);
    final uri = parsed.replace(
      queryParameters: {
        ...parsed.queryParameters,
        'partnerId': '${app.user['id'] ?? ''}',
      },
    );
    await SharePlus.instance.share(ShareParams(uri: uri));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final account = partner['account'] is Map
        ? Map<String, dynamic>.from(partner['account'])
        : <String, dynamic>{};
    final user = partner['user'] is Map
        ? Map<String, dynamic>.from(partner['user'])
        : AppScope.of(context).app.user;
    final isPartner = partner['id'] != null || partner['user'] is Map;
    final distributor = AppScope.of(context).app.config['distributor'] is Map
        ? Map<String, dynamic>.from(
            AppScope.of(context).app.config['distributor'],
          )
        : <String, dynamic>{};
    final withdrawal = distributor['withdrawal'] is Map
        ? Map<String, dynamic>.from(distributor['withdrawal'])
        : <String, dynamic>{};
    return Scaffold(
      appBar: AppBar(
        title: Text(l.text('distributionCenter')),
        actions: [
          if (partner['state']?.toString() == '1')
            IconButton(
              tooltip: l.text('sharePoster'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      const InvitationPosterPage(id: '', distribution: true),
                ),
              ),
              icon: const Icon(Icons.image_outlined),
            ),
          if (partner['state']?.toString() == '1')
            IconButton(
              tooltip: l.text('share'),
              onPressed: _sharePartnerLink,
              icon: const Icon(Icons.share),
            ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : !isPartner
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l.text('distributionUnavailable'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () async {
                        final submitted = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PartnerApplyPage(
                              config:
                                  AppScope.of(context).app.config['distributor']
                                      is Map
                                  ? Map<String, dynamic>.from(
                                      AppScope.of(
                                        context,
                                      ).app.config['distributor'],
                                    )
                                  : <String, dynamic>{},
                            ),
                          ),
                        );
                        if (submitted == true) _load();
                      },
                      child: Text(l.text('applyForPartner')),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              children: [
                Container(
                  color: Theme.of(context).colorScheme.primary,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${user['nickname'] ?? user['mobile'] ?? ''}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (partner['state']?.toString() != '1') ...[
                        const SizedBox(height: 6),
                        Text(
                          '${partner['stateFormat'] ?? l.text('partnerPending')}',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          _partnerMetric(
                            l.text('cumulativeCommission'),
                            account['earnings'] ?? 0,
                          ),
                          _partnerMetric(
                            l.text('teamMembers'),
                            partner['downline_count'] ?? 0,
                          ),
                          _partnerMetric(
                            l.text('partnerOrders'),
                            partner['order_count'] ?? 0,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Card(
                  margin: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(l.text('withdrawableCommission')),
                        trailing: Text(
                          '¥${account['canWithdrawalAmount'] ?? 0}',
                        ),
                      ),
                      if (withdrawal['rule'] == 1 || withdrawal['rule'] == '1')
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ApplyWithdrawalPage(
                                    config: withdrawal,
                                    available:
                                        double.tryParse(
                                          '${account['canWithdrawalAmount'] ?? 0}',
                                        ) ??
                                        0,
                                  ),
                                ),
                              ),
                              child: Text(l.text('applyWithdrawal')),
                            ),
                          ),
                        ),
                      ListTile(
                        title: Text(l.text('pendingCommission')),
                        trailing: Text('¥${account['freezeAmount'] ?? 0}'),
                      ),
                      ListTile(
                        title: Text(l.text('withdrawingCommission')),
                        trailing: Text('¥${account['withdrawalAmount'] ?? 0}'),
                      ),
                      ListTile(
                        title: Text(l.text('withdrawnCommission')),
                        trailing: Text(
                          '¥${account['withdrawalCompleteAmount'] ?? 0}',
                        ),
                      ),
                    ],
                  ),
                ),
                _partnerNav(
                  context,
                  l.text('commissionDetails'),
                  Icons.account_balance_wallet_outlined,
                  const CommissionPage(),
                ),
                _partnerNav(
                  context,
                  l.text('partnerOrders'),
                  Icons.receipt_long_outlined,
                  const PartnerOrdersPage(),
                ),
                _partnerNav(
                  context,
                  l.text('myTeam'),
                  Icons.groups_outlined,
                  const PartnerTeamPage(),
                ),
                _partnerNav(
                  context,
                  l.text('withdrawalRecords'),
                  Icons.history,
                  const WithdrawalRecordsPage(),
                ),
              ],
            ),
    );
  }

  Widget _partnerMetric(String label, Object value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$value',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    ),
  );
}

Widget _partnerNav(
  BuildContext context,
  String title,
  IconData icon,
  Widget page,
) => Card(
  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
  child: ListTile(
    leading: Icon(icon),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right),
    onTap: () =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
  ),
);

class CommissionPage extends StatefulWidget {
  const CommissionPage({super.key});

  @override
  State<CommissionPage> createState() => _CommissionPageState();
}

class _CommissionPageState extends State<CommissionPage> {
  bool loading = true;
  Map<String, dynamic> partner = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      partner = await AppScope.of(context).app.partnerAccount();
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final account = partner['account'] is Map
        ? Map<String, dynamic>.from(partner['account'])
        : <String, dynamic>{};
    return Scaffold(
      appBar: AppBar(title: Text(l.text('commissionDetails'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Container(
                  color: Theme.of(context).colorScheme.primary,
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    children: [
                      Text(
                        l.text('cumulativeCommission'),
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '¥${account['earnings'] ?? 0}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                for (final pair in <(String, String)>[
                  (l.text('withdrawableCommission'), 'canWithdrawalAmount'),
                  (l.text('pendingCommission'), 'freezeAmount'),
                  (l.text('withdrawingCommission'), 'withdrawalAmount'),
                  (l.text('withdrawnCommission'), 'withdrawalCompleteAmount'),
                ])
                  ListTile(
                    tileColor: Colors.white,
                    title: Text(pair.$1),
                    trailing: Text('¥${account[pair.$2] ?? 0}'),
                  ),
              ],
            ),
    );
  }
}

class PartnerOrdersPage extends StatefulWidget {
  const PartnerOrdersPage({super.key});

  @override
  State<PartnerOrdersPage> createState() => _PartnerOrdersPageState();
}

class _PartnerOrdersPageState extends State<PartnerOrdersPage> {
  int tab = 0;
  bool loading = true;
  List<dynamic> orders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final state = ['', 'start', 'bill', 'refund'][tab];
    try {
      orders = _pageList(
        await AppScope.of(context).app.partnerOrders(state: state),
      );
    } catch (_) {
      orders = [];
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final labels = [
      l.text('all'),
      l.text('inProgress'),
      l.text('completed'),
      l.text('refunded'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.text('partnerOrders'))),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: labels
                  .asMap()
                  .entries
                  .map(
                    (entry) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(entry.value),
                        selected: tab == entry.key,
                        onSelected: (_) {
                          setState(() => tab = entry.key);
                          _load();
                        },
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : orders.isEmpty
                ? Center(child: Text(l.text('noOrders')))
                : ListView.builder(
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      final row = Map<String, dynamic>.from(orders[index]);
                      final user = row['user'] is Map
                          ? Map<String, dynamic>.from(row['user'])
                          : <String, dynamic>{};
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text('${row['level'] ?? 1}'),
                          ),
                          title: Text(
                            '${user['nickname'] ?? user['mobile'] ?? ''}',
                          ),
                          subtitle: Text(
                            '${row['orderSn'] ?? ''}\n${row['created_at'] ?? ''}',
                          ),
                          isThreeLine: true,
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('¥${row['money'] ?? 0}'),
                              Text(
                                '${row['stateFormat'] ?? ''}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class PartnerTeamPage extends StatefulWidget {
  const PartnerTeamPage({super.key});

  @override
  State<PartnerTeamPage> createState() => _PartnerTeamPageState();
}

class _PartnerTeamPageState extends State<PartnerTeamPage> {
  int level = 1;
  bool loading = true;
  List<dynamic> members = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      members = _pageList(
        await AppScope.of(context).app.partnerDownline(level: level),
      );
    } catch (_) {
      members = [];
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('myTeam'))),
      body: Column(
        children: [
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 1, label: Text(l.text('firstLevel'))),
              ButtonSegment(value: 2, label: Text(l.text('secondLevel'))),
            ],
            selected: {level},
            onSelectionChanged: (selection) {
              setState(() => level = selection.first);
              _load();
            },
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : members.isEmpty
                ? Center(child: Text(l.text('noMore')))
                : ListView.builder(
                    itemCount: members.length,
                    itemBuilder: (context, index) {
                      final member = Map<String, dynamic>.from(members[index]);
                      return ListTile(
                        tileColor: Colors.white,
                        leading: CircleAvatar(
                          backgroundImage: '${member['avatar'] ?? ''}'.isEmpty
                              ? null
                              : NetworkImage('${member['avatar']}'),
                          child: '${member['avatar'] ?? ''}'.isEmpty
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        title: Text('${member['nickname'] ?? ''}'),
                        subtitle: Text(
                          '${member['mobile'] ?? ''} · ${member['created_at'] ?? ''}',
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${l.text('partnerOrders')}: ${member['partner_order_count'] ?? 0}',
                            ),
                            Text('¥${member['partnerOrder_sum'] ?? 0}'),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class WithdrawalRecordsPage extends StatefulWidget {
  const WithdrawalRecordsPage({super.key});

  @override
  State<WithdrawalRecordsPage> createState() => _WithdrawalRecordsPageState();
}

class _WithdrawalRecordsPageState extends State<WithdrawalRecordsPage> {
  String state = '';
  bool loading = true;
  List<dynamic> records = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      records = _pageList(
        await AppScope.of(context).app.withdrawalRecords(state: state),
      );
    } catch (_) {
      records = [];
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    const keys = ['', 'review', 'pass', 'reject', 'cancel'];
    final labels = [
      l.text('all'),
      l.text('withdrawalPending'),
      l.text('withdrawalApproved'),
      l.text('withdrawalRejected'),
      l.text('cancelled'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.text('withdrawalRecords'))),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(
                keys.length,
                (index) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(labels[index]),
                    selected: state == keys[index],
                    onSelected: (_) {
                      setState(() => state = keys[index]);
                      _load();
                    },
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : records.isEmpty
                ? Center(child: Text(l.text('noMore')))
                : ListView.builder(
                    itemCount: records.length,
                    itemBuilder: (context, index) {
                      final row = Map<String, dynamic>.from(records[index]);
                      final type = '${row['withdrawalType'] ?? ''}';
                      final typeName = switch (type) {
                        'wx' => l.text('withdrawalWechat'),
                        'ali' => l.text('withdrawalAlipay'),
                        'bank' => l.text('withdrawalBank'),
                        'balance' => l.text('balance'),
                        _ => type,
                      };
                      return ListTile(
                        tileColor: Colors.white,
                        title: Text(typeName),
                        subtitle: Text('${row['created_at'] ?? ''}'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '-¥${row['withdrawalMoney'] ?? row['money'] ?? 0}',
                            ),
                            Text(
                              '${row['stateFormat'] ?? ''}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class PartnerApplyPage extends StatefulWidget {
  const PartnerApplyPage({super.key, required this.config});
  final Map<String, dynamic> config;

  @override
  State<PartnerApplyPage> createState() => _PartnerApplyPageState();
}

class _PartnerApplyPageState extends State<PartnerApplyPage> {
  final name = TextEditingController();
  final mobile = TextEditingController();
  final other = TextEditingController();
  bool agreed = false;
  bool submitting = false;

  @override
  void dispose() {
    name.dispose();
    mobile.dispose();
    other.dispose();
    super.dispose();
  }

  bool _required(int field) {
    final raw = widget.config['check'];
    if (raw is! List) return field != 2;
    return raw.any((item) => '$item' == '$field');
  }

  Future<void> _submit() async {
    final l = AppScope.of(context).language;
    if ((_required(0) && name.text.trim().isEmpty) ||
        (_required(1) && mobile.text.trim().isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('completeRequiredFields'))));
      return;
    }
    if (!agreed) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('acceptPartnerAgreement'))));
      return;
    }
    setState(() => submitting = true);
    try {
      await AppScope.of(context).app.applyForPartner({
        'name': name.text.trim(),
        'tel': mobile.text.trim(),
        'other': other.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
    if (mounted) setState(() => submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('applyForPartner'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_required(0))
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: l.text('fullName')),
            ),
          if (_required(1))
            TextField(
              controller: mobile,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: l.text('phone')),
            ),
          if (_required(2))
            TextField(
              controller: other,
              decoration: InputDecoration(
                labelText: l.text('otherInformation'),
              ),
              maxLines: 3,
            ),
          const SizedBox(height: 16),
          if ('${widget.config['dealContent'] ?? ''}'.isNotEmpty)
            _RichHtmlContent(content: widget.config['dealContent']),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: agreed,
            onChanged: (value) => setState(() => agreed = value ?? false),
            title: Text(
              '${l.text('agreeWith')} ${widget.config['dealTitle'] ?? l.text('partnerAgreement')}',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: submitting ? null : _submit,
            child: Text(
              submitting ? l.text('loading') : l.text('submitApplication'),
            ),
          ),
        ],
      ),
    );
  }
}

class DrinkStoragePage extends StatefulWidget {
  const DrinkStoragePage({super.key});

  @override
  State<DrinkStoragePage> createState() => _DrinkStoragePageState();
}

class _DrinkStoragePageState extends State<DrinkStoragePage> {
  static const states = ['', 'start', 'over', 'expired'];
  int tab = 0;
  bool loading = true;
  List<dynamic> orders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final response = await AppScope.of(
        context,
      ).app.pagedData('drinks/order', query: {'state': states[tab]});
      orders = _pageList(response);
    } catch (_) {
      orders = [];
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final labels = [
      l.text('all'),
      l.text('storageActive'),
      l.text('storageTakenOut'),
      l.text('expired'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.text('myDrinkStorage'))),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: labels
                  .asMap()
                  .entries
                  .map(
                    (entry) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(entry.value),
                        selected: tab == entry.key,
                        onSelected: (_) {
                          setState(() => tab = entry.key);
                          _load();
                        },
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : orders.isEmpty
                ? Center(child: Text(l.text('noMore')))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      final row = Map<String, dynamic>.from(orders[index]);
                      final drink = row['drink'] is Map
                          ? Map<String, dynamic>.from(row['drink'])
                          : <String, dynamic>{};
                      final store = row['store'] is Map
                          ? Map<String, dynamic>.from(row['store'])
                          : <String, dynamic>{};
                      final unit = drink['unit']?.toString() ?? '';
                      final name = drink['name']?.toString() ?? '';
                      return Card(
                        child: InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  DrinkStorageDetailPage(id: '${row['id']}'),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        name,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${row['stateFormat'] ?? ''}',
                                      style: TextStyle(
                                        color: '${row['state']}' == '1'
                                            ? Theme.of(
                                                context,
                                              ).colorScheme.primary
                                            : Colors.black54,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  '${l.text('storageStore')}: ${store['name'] ?? ''}',
                                ),
                                Text(
                                  '${l.text('storageQuantity')}: ${row['num'] ?? 0} $unit $name',
                                ),
                                Text(
                                  '${l.text('storageRemaining')}: ${row['residue'] ?? 0} $unit $name',
                                ),
                                Text(
                                  '${l.text('storageTime')}: ${row['created_at'] ?? ''}',
                                ),
                                Text(
                                  '${l.text('expiryTime')}: ${row['expiredTimeFormat'] ?? '-'}',
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => DrinkStorageDetailPage(
                                          id: '${row['id']}',
                                        ),
                                      ),
                                    ),
                                    icon: const Icon(Icons.chevron_right),
                                    label: Text(l.text('viewDetails')),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class DrinkStorageDetailPage extends StatefulWidget {
  const DrinkStorageDetailPage({super.key, required this.id});
  final String id;

  @override
  State<DrinkStorageDetailPage> createState() => _DrinkStorageDetailPageState();
}

class _DrinkStorageDetailPageState extends State<DrinkStorageDetailPage> {
  bool loading = true;
  Map<String, dynamic> order = {};
  List<dynamic> logs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final app = AppScope.of(context).app;
      final result = await Future.wait([
        app.drinkOrder(widget.id),
        app.drinkLogs(widget.id),
      ]);
      order = result[0];
      logs = _pageList(result[1]);
    } catch (_) {
      order = {};
      logs = [];
    }
    if (mounted) setState(() => loading = false);
  }

  Widget _detailLine(String label, Object? value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(label, style: const TextStyle(color: Colors.black54)),
        ),
        Expanded(child: Text('${value ?? '-'}')),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final drink = order['drink'] is Map
        ? Map<String, dynamic>.from(order['drink'])
        : <String, dynamic>{};
    final store = order['store'] is Map
        ? Map<String, dynamic>.from(order['store'])
        : <String, dynamic>{};
    final admin = order['admin'] is Map
        ? Map<String, dynamic>.from(order['admin'])
        : <String, dynamic>{};
    final name = drink['name']?.toString() ?? '';
    final unit = drink['unit']?.toString() ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(l.text('storageDetails'))),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : order.isEmpty
          ? Center(child: Text(l.text('noMore')))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.text('storageDetails'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _detailLine(l.text('storageStore'), store['name']),
                        _detailLine(
                          l.text('storageQuantity'),
                          '${order['num'] ?? 0} $unit $name',
                        ),
                        _detailLine(l.text('storageTime'), order['created_at']),
                        _detailLine(
                          l.text('storageRemaining'),
                          '${order['residue'] ?? 0} $unit $name',
                        ),
                        _detailLine(
                          l.text('expiryTime'),
                          order['expiredTimeFormat'],
                        ),
                        _detailLine(l.text('contact'), order['contacts']),
                        _detailLine(l.text('phone'), order['mobile']),
                        _detailLine(l.text('orderNumber'), order['orderSn']),
                        _detailLine(l.text('orderRemark'), order['notes']),
                        _detailLine(l.text('operator'), admin['nickname']),
                      ],
                    ),
                  ),
                ),
                if (logs.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.text('storageHistory'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (final raw in logs)
                            if (raw is Map)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.circle, size: 12),
                                title: Text(
                                  '${raw['typeFormat'] ?? ''} · ${raw['num'] ?? 0} $unit $name',
                                ),
                                subtitle: Text(
                                  '${raw['created_at'] ?? ''}  ·  ${l.text('storageRemaining')}: ${raw['residue'] ?? 0} $unit $name',
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class ApplyWithdrawalPage extends StatefulWidget {
  const ApplyWithdrawalPage({
    super.key,
    required this.config,
    required this.available,
  });
  final Map<String, dynamic> config;
  final double available;

  @override
  State<ApplyWithdrawalPage> createState() => _ApplyWithdrawalPageState();
}

class _ApplyWithdrawalPageState extends State<ApplyWithdrawalPage> {
  final amount = TextEditingController();
  final mobile = TextEditingController();
  final realName = TextEditingController();
  final accountNo = TextEditingController();
  final bank = TextEditingController();
  final branch = TextEditingController();
  bool submitting = false;
  String method = '';

  List<String> get configuredMethods {
    final raw = widget.config['way'];
    final values = raw is List ? raw.map((e) => '$e').toList() : <String>[];
    return values
        .where((value) => const ['1', '2', '3', '4'].contains(value))
        .toList();
  }

  bool get hasWechatOpenId {
    final openid = AppScope.of(context).app.user['openid']?.toString().trim();
    return openid != null && openid.isNotEmpty && openid != 'null';
  }

  List<String> get methods => configuredMethods
      .where((value) => value != '1' || hasWechatOpenId)
      .toList();

  @override
  void initState() {
    super.initState();
    method = methods.isNotEmpty ? methods.first : '';
  }

  @override
  void dispose() {
    amount.dispose();
    mobile.dispose();
    realName.dispose();
    accountNo.dispose();
    bank.dispose();
    branch.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l = AppScope.of(context).language;
    if (method == '1' && !hasWechatOpenId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.text('withdrawalWechatUnavailable'))),
      );
      return;
    }
    if (!methods.contains(method)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.text('withdrawalMethodUnavailable'))),
      );
      return;
    }
    final value = double.tryParse(amount.text.trim());
    final minimum = double.tryParse('${widget.config['money'] ?? 0}') ?? 0;
    if (method.isEmpty ||
        value == null ||
        value < minimum ||
        value > widget.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.text('invalidWithdrawalAmount'))),
      );
      return;
    }
    if (method != '4' &&
        (mobile.text.trim().isEmpty || realName.text.trim().isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('completeRequiredFields'))));
      return;
    }
    if (method == '2' && accountNo.text.trim().isEmpty ||
        method == '3' &&
            (bank.text.trim().isEmpty ||
                branch.text.trim().isEmpty ||
                accountNo.text.trim().isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.text('completeRequiredFields'))));
      return;
    }
    final kind = switch (method) {
      '1' => 'wx',
      '2' => 'ali',
      '3' => 'bank',
      _ => 'balance',
    };
    final app = AppScope.of(context).app;
    final details = switch (kind) {
      'wx' => <String, Object?>{
        'qrCode': '',
        'userId': app.user['openid'] ?? '',
        'realname': realName.text.trim(),
        'mobile': mobile.text.trim(),
      },
      'ali' => <String, Object?>{
        'qrCode': '',
        'userId': accountNo.text.trim(),
        'realname': realName.text.trim(),
        'mobile': mobile.text.trim(),
      },
      'bank' => <String, Object?>{
        'idCard': accountNo.text.trim(),
        'subBankName': branch.text.trim(),
        'bankName': bank.text.trim(),
        'realname': realName.text.trim(),
        'mobile': mobile.text.trim(),
      },
      _ => <String, Object?>{'money': value},
    };
    setState(() => submitting = true);
    try {
      await app.submitWithdrawal(
        amount: value,
        withdrawalConfig: {'default': kind, kind: details},
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
    if (mounted) setState(() => submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppScope.of(context).language;
    final rate = double.tryParse('${widget.config['rate'] ?? 0}') ?? 0;
    final minFee = double.tryParse('${widget.config['min'] ?? 0}') ?? 0;
    final maxFee =
        double.tryParse('${widget.config['max'] ?? 0}') ?? double.infinity;
    final rawFee = (double.tryParse(amount.text) ?? 0) * rate / 100;
    final fee = rawFee == 0
        ? 0
        : rawFee < minFee
        ? minFee
        : rawFee > maxFee
        ? maxFee
        : rawFee;
    return Scaffold(
      appBar: AppBar(title: Text(l.text('applyWithdrawal'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (methods.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: methods.contains(method) ? method : null,
              decoration: InputDecoration(
                labelText: l.text('withdrawalMethod'),
              ),
              items: methods
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(switch (value) {
                        '1' => l.text('withdrawalWechat'),
                        '2' => l.text('withdrawalAlipay'),
                        '3' => l.text('withdrawalBank'),
                        _ => l.text('balance'),
                      }),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => method = value ?? ''),
            ),
          if (configuredMethods.contains('1') && !hasWechatOpenId)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l.text('withdrawalWechatUnavailable'),
                style: TextStyle(color: Colors.orange[800]),
              ),
            ),
          if (methods.isEmpty && configuredMethods.isEmpty)
            Text(l.text('withdrawalMethodUnavailable')),
          if (method != '4') ...[
            if (method == '1' || method == '2' || method == '3')
              TextField(
                controller: mobile,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: l.text('phone')),
              ),
            if (method != '3')
              TextField(
                controller: realName,
                decoration: InputDecoration(labelText: l.text('fullName')),
              ),
            if (method == '2')
              TextField(
                controller: accountNo,
                decoration: InputDecoration(
                  labelText: l.text('withdrawalAlipayAccount'),
                ),
              ),
            if (method == '3') ...[
              TextField(
                controller: realName,
                decoration: InputDecoration(labelText: l.text('fullName')),
              ),
              TextField(
                controller: bank,
                decoration: InputDecoration(labelText: l.text('bankName')),
              ),
              TextField(
                controller: branch,
                decoration: InputDecoration(labelText: l.text('bankBranch')),
              ),
              TextField(
                controller: accountNo,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l.text('bankCardNumber'),
                ),
              ),
            ],
          ],
          const SizedBox(height: 20),
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l.text('withdrawalAmount'),
              prefixText: '¥ ',
              helperText:
                  '${l.text('withdrawableCommission')}: ¥${widget.available} · ${l.text('minimumWithdrawal')}: ¥${widget.config['money'] ?? 0}',
              suffix: TextButton(
                onPressed: () {
                  amount.text = widget.available.toStringAsFixed(2);
                  setState(() {});
                },
                child: Text(l.text('withdrawAll')),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${l.text('withdrawalFee')}: ¥${fee.toStringAsFixed(2)}  ·  ${l.text('estimatedArrival')}: ¥${((double.tryParse(amount.text) ?? 0) - fee).toStringAsFixed(2)}',
          ),
          if ('${widget.config['body'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              l.text('withdrawalInstructions'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _RichHtmlContent(content: widget.config['body']),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: submitting ? null : _submit,
            child: Text(
              submitting ? l.text('loading') : l.text('applyWithdrawal'),
            ),
          ),
        ],
      ),
    );
  }
}
