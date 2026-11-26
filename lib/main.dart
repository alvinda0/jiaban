import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:upgrader/upgrader.dart';

import 'core/network/dio_client.dart';
import 'core/constants/app_routes.dart';
import 'core/utils/navigation_service.dart';
import 'core/services/cache_service.dart';
import 'core/providers/language_provider.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/product_repository.dart';
import 'data/repositories/order_repository.dart';
import 'data/repositories/promotion_repository.dart';
import 'data/repositories/category_repository.dart';
import 'data/repositories/tax_repository.dart';
import 'data/repositories/stock_product_repository.dart';
import 'data/repositories/qr_code_repository.dart';
import 'data/repositories/voucher_repository.dart';
import 'data/repositories/sales_repository.dart';
import 'presentation/bloc/auth/auth_bloc.dart';
import 'presentation/bloc/auth/auth_event.dart';
import 'presentation/bloc/auth/auth_state.dart';
import 'presentation/bloc/user/user_bloc.dart';
import 'presentation/bloc/product/product_bloc.dart';
import 'presentation/bloc/order/order_bloc.dart';
import 'presentation/bloc/promotion/promotion_bloc.dart';
import 'presentation/bloc/category/category_bloc.dart';
import 'presentation/bloc/tax/tax_bloc.dart';
import 'presentation/bloc/stock_product/stock_product_bloc.dart';
import 'presentation/pages/login/login_page.dart';
import 'presentation/pages/order/create_order_page.dart';
import 'presentation/pages/products/products_page.dart';
import 'presentation/pages/order/orders_page.dart';
import 'presentation/pages/tables/tables_page.dart';
import 'presentation/pages/vouchers/vouchers_page.dart';
import 'presentation/pages/categories/categories_page.dart';
import 'presentation/pages/stock_product/stock_product_page.dart';
import 'presentation/pages/taxes/taxes_page.dart';
import 'presentation/pages/printer/printer_page.dart';
import 'presentation/pages/pin/pin_page.dart';
import 'presentation/pages/placeholder_page.dart';
import 'presentation/pages/sales/sales_report_page.dart';

// Auto-print service disabled
// import 'services/auto_print_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize CacheService
  final cacheService = CacheService();
  await cacheService.initialize();

  // Enable wakelock to keep screen on
  await WakelockPlus.enable();

  // Clear problematic image cache on startup
  _clearImageCacheOnStartup();

  runApp(MyApp(cacheService: cacheService));
}

/// Clear cached network images to prevent file operation errors
Future<void> _clearImageCacheOnStartup() async {
  try {
    // This helps recover from corrupted cache state
    imageCache.clearLiveImages();
    debugPrint('✅ Image cache cleared on startup');
  } catch (e) {
    debugPrint('⚠️ Error clearing image cache: $e');
  }
}

class MyApp extends StatefulWidget {
  final CacheService cacheService;

  const MyApp({super.key, required this.cacheService});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  // Auto-print service disabled
  // final _autoPrintService = AutoPrintService();

  @override
  void dispose() {
    // _autoPrintService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dioClient = DioClient();
    final authRepository = AuthRepository(dioClient);
    final productRepository = ProductRepository(dioClient);
    final orderRepository = OrderRepository(dioClient);
    final promotionRepository = PromotionRepository(dioClient);
    final categoryRepository = CategoryRepository(dioClient);
    final taxRepository = TaxRepository(dioClient);
    final stockProductRepository = StockProductRepository(dioClient);
    final qrCodeRepository = QrCodeRepository(dioClient.dio);
    final voucherRepository = VoucherRepository(dioClient.dio);
    final salesRepository = SalesRepository();

    // Auto-print service disabled - no longer polling /v2/orders/printer
    // _autoPrintService.initialize(orderRepository);
    // _autoPrintService.start();

    return MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => LanguageProvider())],
      child: MultiRepositoryProvider(
        providers: [
          RepositoryProvider<DioClient>.value(value: dioClient),
          RepositoryProvider<CacheService>.value(value: widget.cacheService),
          RepositoryProvider<AuthRepository>.value(value: authRepository),
          RepositoryProvider<ProductRepository>.value(value: productRepository),
          RepositoryProvider<OrderRepository>.value(value: orderRepository),
          RepositoryProvider<PromotionRepository>.value(
            value: promotionRepository,
          ),
          RepositoryProvider<CategoryRepository>.value(
            value: categoryRepository,
          ),
          RepositoryProvider<TaxRepository>.value(value: taxRepository),
          RepositoryProvider<StockProductRepository>.value(
            value: stockProductRepository,
          ),
          RepositoryProvider<QrCodeRepository>.value(value: qrCodeRepository),
          RepositoryProvider<VoucherRepository>.value(value: voucherRepository),
          RepositoryProvider<SalesRepository>.value(value: salesRepository),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (context) =>
                  AuthBloc(authRepository)..add(CheckAuthStatus()),
            ),
            BlocProvider(create: (context) => UserBloc(authRepository)),
            BlocProvider(
              create: (context) =>
                  ProductBloc(productRepository, widget.cacheService),
            ),
            BlocProvider(create: (context) => OrderBloc(orderRepository)),
            BlocProvider(
              create: (context) => PromotionBloc(promotionRepository),
            ),
            BlocProvider(create: (context) => CategoryBloc(categoryRepository)),
            BlocProvider(create: (context) => TaxBloc(taxRepository)),
            BlocProvider(
              create: (context) => StockProductBloc(stockProductRepository),
            ),
          ],
          child: MaterialApp(
            title: 'POS System',
            debugShowCheckedModeBanner: false,
            navigatorKey: NavigationService.navigatorKey,
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
              useMaterial3: true,
            ),
            home: UpgradeAlert(
              child: BlocBuilder<AuthBloc, AuthState>(
                builder: (context, state) {
                  if (state is AuthAuthenticated) {
                    return const CreateOrderPage();
                  }
                  return const LoginPage();
                },
              ),
            ),
            routes: {
              AppRoutes.createOrder: (context) => const CreateOrderPage(),
              AppRoutes.products: (context) => const ProductsPage(),
              AppRoutes.orders: (context) => const OrdersPage(),
              AppRoutes.tables: (context) => const TablesPage(),
              AppRoutes.promos: (context) => const VouchersPage(),
              AppRoutes.stockProducts: (context) => const StockProductPage(),
              AppRoutes.categories: (context) => const CategoriesPage(),
              AppRoutes.taxes: (context) => const TaxesPage(),
              AppRoutes.printer: (context) => const PrinterPage(),
              AppRoutes.pin: (context) => const PinPage(),
              AppRoutes.salesReport: (context) => const SalesReportPage(),
            },
            onGenerateRoute: (settings) {
              final title = AppRoutes.getTitle(settings.name ?? '/');
              return MaterialPageRoute(
                builder: (context) =>
                    PlaceholderPage(title: title, route: settings.name ?? '/'),
                settings: settings,
              );
            },
          ),
        ),
      ),
    );
  }
}
