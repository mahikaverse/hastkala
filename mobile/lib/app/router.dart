import 'package:flutter/material.dart';

import '../core/models/user_role.dart';
import '../core/widgets/app_scaffold.dart';
import '../features/artisan/presentation/artisan_home_screen.dart';
import '../features/artisan/presentation/artisan_profile_screen.dart';
import '../features/artisan/presentation/manage_products_screen.dart';
import '../features/artisan_store/presentation/screens/artisan_dashboard_screen.dart';
import '../features/artisan_store/presentation/screens/artisan_store_screen.dart';
import '../features/artisan_store/presentation/screens/my_products_screen.dart';
import '../features/artisan_store/presentation/screens/schemes_events_screen.dart';
import '../features/artisan_store/presentation/screens/artisan_profile_new_screen.dart';
import '../features/artisan_store/presentation/screens/edit_profile_screen.dart';
import '../features/artisan_store/presentation/screens/voice_add_product_screen.dart';
import '../features/artisan_store/presentation/screens/seller_product_detail_screen.dart';
import '../features/artisan_store/presentation/screens/share_everywhere_screen.dart';
import '../features/artisan_store/presentation/screens/seller_edit_product_screen.dart';
import '../features/artisan_store/presentation/screens/marketplace_hub_screen.dart';
import '../features/artisan_store/presentation/screens/marketplace_listing_screen.dart';
import '../features/artisan_store/presentation/screens/product_selection_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/signup_screen.dart';
import '../features/buyer/presentation/buyer_home_screen.dart';
import '../features/cart/presentation/cart_screen.dart';
import '../features/catalog/presentation/ai_pricing_screen.dart';
import '../features/catalog/presentation/ai_image_studio_screen.dart';
import '../features/catalog/presentation/ai_product_background_studio_screen.dart';
import '../features/catalog/presentation/ai_product_studio_screen.dart';
import '../features/product_studio/presentation/product_studio_workspace_screen.dart';
import '../features/image_workflow/presentation/image_workflow_screen.dart';
import '../features/products/screens/custom_camera_screen.dart';
import '../features/catalog/presentation/catalog_screen.dart';
import '../features/catalog/presentation/market_linkage_screen.dart';
import '../features/catalog/presentation/publish_product_screen.dart';
import '../features/checkout/presentation/checkout_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/marketplace/presentation/screens/explore_artisans_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/orders/presentation/artisan_orders_screen.dart';
import '../features/orders/presentation/order_tracking_screen.dart';
import '../features/products/presentation/product_details_screen.dart';
import '../features/products/presentation/product_listing_screen.dart';
import '../features/products/screens/artisan_add_product_screen.dart';
import '../features/products/screens/voice_step1_details_screen.dart';
import '../features/products/screens/voice_step2_quantity_screen.dart';
import '../features/products/screens/voice_step3_story_screen.dart';
import '../features/products/screens/review_details_screen.dart';
import '../features/products/screens/catalog_preview_screen.dart';
import '../features/products/screens/set_price_screen.dart';
import '../features/products/screens/ai_price_assistant_screen.dart';
import '../features/products/screens/ready_to_publish_screen.dart';
import '../features/products/screens/publish_success_screen.dart';
import '../features/products/models/product_draft.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/role_selection/presentation/role_selection_screen.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../features/b2b/screens/b2b_shell_screen.dart';
import '../features/circular_exchange/presentation/screens/bulk_buyer_marketplace_screen.dart';
import '../features/circular_exchange/presentation/screens/bulk_cart_screen.dart';
import '../features/circular_exchange/presentation/screens/bulk_negotiations_screen.dart';
import '../features/circular_exchange/presentation/screens/bulk_sourcing_requests_screen.dart';
import '../features/circular_exchange/presentation/screens/circular_exchange_home_screen.dart';
import '../features/circular_exchange/presentation/screens/circular_impact_screen.dart';
import '../features/circular_exchange/presentation/screens/exchange_requests_screen.dart';
import '../features/circular_exchange/presentation/screens/material_inventory_screen.dart';
import '../features/circular_exchange/presentation/screens/material_pools_screen.dart';
import '../features/circular_exchange/presentation/screens/my_exchanges_screen.dart';
import '../features/circular_exchange/presentation/screens/nearby_materials_screen.dart';
import '../features/circular_exchange/presentation/screens/report_material_screen.dart';

abstract final class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String onboarding = '/onboarding';
  static const String roleSelection = '/role-selection';
  static const String signup = '/signup';
  static const String sellerAuth = '/seller-auth';
  static const String buyerAuth = '/buyer-auth';
  static const String home = '/home';
  static const String buyerHome = '/buyer-home';
  static const String artisanHome = '/artisan-home';
  static const String productListing = '/product-listing';
  static const String productDetails = '/product-details';
  static const String cart = '/cart';
  static const String checkout = '/checkout';
  static const String orderTracking = '/order-tracking';
  static const String profile = '/profile';
  static const String artisanProfile = '/artisan-profile';
  static const String artisanAddProduct = '/artisan-add-product';
  static const String aiImageStudio = '/ai-image-studio';
  static const String productBackgroundStudio = '/product-background-studio';
  static const String customCamera = '/custom-camera';
  static const String aiProductStudio = '/ai-product-studio';
  static const String productStudioWorkspace = '/product-studio-workspace';
  static const String imageWorkflow = '/image-workflow';
  static const String smartCatalog = '/smart-catalog';
  static const String aiPricing = '/ai-pricing';
  static const String marketLinkage = '/market-linkage';
  static const String manageProducts = '/manage-products';
  static const String artisanOrders = '/artisan-orders';
  static const String publishProduct = '/publish-product';
  static const String voiceAddProduct = '/voice-add-product';

  // New marketplace routes
  static const String artisanDashboard = '/artisan-dashboard';
  static const String artisanStore = '/artisan-store';
  static const String exploreArtisans = '/explore-artisans';
  static const String voiceStep1Details = '/voice-step-1';
  static const String voiceStep2Quantity = '/voice-step-2';
  static const String voiceStep3Story = '/voice-step-3';

  // New seller experience routes
  static const String myProducts = '/my-products';
  static const String schemesEvents = '/schemes-events';
  static const String artisanProfileNew = '/artisan-profile-new';
  static const String editProfile = '/edit-profile';
  static const String sellerProductDetail = '/seller-product-detail';
  static const String editProduct = '/edit-product';
  static const String shareEverywhere = '/share-everywhere';
  static const String marketplaceHub = '/marketplace-hub';
  static const String marketplaceProductSelection = '/marketplace-product-selection';
  static const String marketplaceListing = '/marketplace-listing';
  static const String tellAboutProduct = '/tell-about-product';
  static const String reviewDetails = '/review-details';
  static const String catalogPreview = '/catalog-preview';
  static const String setPrice = '/set-price';
  static const String aiPriceAssistant = '/ai-price-assistant';
  static const String readyToPublish = '/ready-to-publish';
  static const String publishSuccess = '/publish-success';

  // B2B routes
  static const String b2bHome = '/b2b-home';

  // Circular Exchange routes
  static const String circularExchangeHome = '/circular-exchange';
  static const String circularExchangeReport = '/circular-exchange/report';
  static const String circularExchangeInventory = '/circular-exchange/inventory';
  static const String circularExchangePools = '/circular-exchange/pools';
  static const String circularExchangeNearby = '/circular-exchange/nearby';
  static const String circularExchangeRequests = '/circular-exchange/requests';
  static const String circularExchangeExchanges = '/circular-exchange/exchanges';
  static const String circularExchangeImpact = '/circular-exchange/impact';
  static const String circularExchangeBulkBuyer = '/circular-exchange/buyer';
  static const String circularExchangeBulkCart = '/circular-exchange/buyer/cart';
  static const String circularExchangeBulkRequests = '/circular-exchange/buyer/requests';
  static const String circularExchangeNegotiations = '/circular-exchange/buyer/negotiations';
}

class AppRouter {
  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.splash:
        return _buildRoute(const SplashScreen(), settings: settings);
      case AppRoutes.onboarding:
        return _buildRoute(const OnboardingScreen(), settings: settings);
      case AppRoutes.login:
        return _buildRoute(const LoginScreen(), settings: settings);
      case AppRoutes.roleSelection:
        return _buildRoute(const RoleSelectionScreen(), settings: settings);
      case AppRoutes.signup:
        final role = settings.arguments as UserRole?;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => SignupScreen(role: role ?? UserRole.seller),
        );
      case AppRoutes.sellerAuth:
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => const RoleSelectionScreen(),
        );
      case AppRoutes.buyerAuth:
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => const RoleSelectionScreen(),
        );
      case AppRoutes.home:
        return _buildRoute(const HomeScreen(), settings: settings);
      case AppRoutes.buyerHome:
        return _buildRoute(const BuyerHomeScreen(), settings: settings);
      case AppRoutes.artisanHome:
        return _buildRoute(const ArtisanHomeScreen(), settings: settings);
      case AppRoutes.productListing:
        return _buildRoute(const ProductListingScreen(), settings: settings);
      case AppRoutes.productDetails:
        final product = settings.arguments as dynamic;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => ProductDetailsScreen(product: product),
        );
      case AppRoutes.cart:
        return _buildRoute(const CartScreen(), settings: settings);
      case AppRoutes.checkout:
        return _buildRoute(const CheckoutScreen(), settings: settings);
      case AppRoutes.orderTracking:
        return _buildRoute(const OrderTrackingScreen(), settings: settings);
      case AppRoutes.profile:
        return _buildRoute(const ProfileScreen(), settings: settings);
      case AppRoutes.artisanProfile:
        return _buildRoute(const ArtisanProfileScreen(), settings: settings);
      case AppRoutes.artisanAddProduct:
        return _buildRoute(const ArtisanAddProductScreen(), settings: settings);
      case AppRoutes.aiImageStudio:
        final imagePath = settings.arguments as String?;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => AIImageStudioScreen(imagePath: imagePath),
        );
      case AppRoutes.productBackgroundStudio:
        final args = settings.arguments;
        String initialPath = '';
        List<String>? additionalImages;
        String? transparentBase64;
        String? productCategory;
        String? recommendedBackgroundId;
        bool autoHarmonize = false;
        if (args is String) {
          initialPath = args;
        } else if (args is Map<String, dynamic>) {
          initialPath = (args['initialImagePath'] ?? args['imagePath'] ?? '') as String;
          additionalImages = args['initialAdditionalImages'] as List<String>?;
          transparentBase64 = (args['initialTransparentBase64'] ?? args['transparentBase64']) as String?;
          productCategory = (args['productCategory'] ?? args['category']) as String?;
          recommendedBackgroundId = args['recommendedBackgroundId'] as String?;
          autoHarmonize = args['autoHarmonize'] == true;
        }
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => AIProductBackgroundStudioScreen(
            initialImagePath: initialPath,
            initialAdditionalImages: additionalImages,
            initialTransparentBase64: transparentBase64,
            productCategory: productCategory,
            recommendedBackgroundId: recommendedBackgroundId,
            autoHarmonize: autoHarmonize,
          ),
        );
      case AppRoutes.customCamera:
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => const CustomCameraScreen(),
        );
      case AppRoutes.aiProductStudio:
        return _buildRoute(const AIProductStudioScreen(), settings: settings);
      case AppRoutes.productStudioWorkspace:
        final projectId = settings.arguments as String?;
        return _buildRoute(ProductStudioWorkspaceScreen(initialProjectId: projectId), settings: settings);
      case AppRoutes.imageWorkflow:
        final wfId = settings.arguments as String?;
        return _buildRoute(ImageWorkflowScreen(initialProjectId: wfId), settings: settings);
      case AppRoutes.smartCatalog:
        return _buildRoute(const CatalogScreen(), settings: settings);
      case AppRoutes.aiPricing:
        return _buildRoute(const AIPricingScreen(), settings: settings);
      case AppRoutes.marketLinkage:
        return _buildRoute(const MarketLinkageScreen(), settings: settings);
      case AppRoutes.manageProducts:
        return _buildRoute(const MyProductsScreen(), settings: settings);
      case AppRoutes.artisanOrders:
        return _buildRoute(const ArtisanOrdersScreen(), settings: settings);
      case AppRoutes.publishProduct:
        return _buildRoute(const PublishProductScreen(), settings: settings);

      // New marketplace routes
      case AppRoutes.artisanDashboard:
        return _buildRoute(const ArtisanDashboardScreen(), settings: settings);
      case AppRoutes.artisanStore:
        final slug = settings.arguments as String;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => ArtisanStoreScreen(storeSlug: slug),
        );
      case AppRoutes.exploreArtisans:
        return _buildRoute(const ExploreArtisansScreen(), settings: settings);
      case AppRoutes.voiceAddProduct:
        return _buildRoute(const VoiceAddProductScreen(), settings: settings);
      case AppRoutes.myProducts:
        return _buildRoute(const MyProductsScreen(), settings: settings);
      case AppRoutes.schemesEvents:
        final initialTab = settings.arguments as int? ?? 0;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => SchemesEventsScreen(initialTab: initialTab),
        );
      case AppRoutes.artisanProfileNew:
        return _buildRoute(const ArtisanProfileNewScreen(), settings: settings);
      case AppRoutes.editProfile:
        return _buildRoute(const EditProfileScreen(), settings: settings);
      case AppRoutes.sellerProductDetail:
        final args = settings.arguments as Map<String, dynamic>?;
        final productId = args?['productId'] as String? ?? '';
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => SellerProductDetailScreen(productId: productId),
        );
      case AppRoutes.editProduct:
        final args = settings.arguments as Map<String, dynamic>?;
        final productId = args?['productId'] as String? ?? '';
        final newImagePath = args?['newImagePath'] as String?;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => SellerEditProductScreen(productId: productId, newImagePath: newImagePath),
        );
      case AppRoutes.shareEverywhere:
        final productId = settings.arguments as String;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => ShareEverywhereScreen(productId: productId),
        );
      case AppRoutes.marketplaceHub:
        return _buildRoute(const MarketplaceHubScreen(), settings: settings);
      case AppRoutes.marketplaceProductSelection:
        final args = settings.arguments as Map<String, dynamic>?;
        final marketplaceId = args?['marketplaceId'] as String? ?? 'other';
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => ProductSelectionScreen(marketplaceId: marketplaceId),
        );
      case AppRoutes.marketplaceListing:
        final args = settings.arguments as Map<String, dynamic>?;
        final marketplaceId = args?['marketplaceId'] as String? ?? 'other';
        final selectedProductIds = (args?['selectedProductIds'] as List<dynamic>?)?.cast<String>() ?? [];
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => MarketplaceListingScreen(
            marketplaceId: marketplaceId,
            selectedProductIds: selectedProductIds,
          ),
        );
      case AppRoutes.voiceStep1Details:
      case AppRoutes.tellAboutProduct:
        final draft = settings.arguments as ProductDraft;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => VoiceStep1DetailsScreen(draft: draft),
        );
      case AppRoutes.voiceStep2Quantity:
        final draft = settings.arguments as ProductDraft;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => VoiceStep2QuantityScreen(draft: draft),
        );
      case AppRoutes.voiceStep3Story:
        final draft = settings.arguments as ProductDraft;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => VoiceStep3StoryScreen(draft: draft),
        );
      case AppRoutes.reviewDetails:
        final draft = settings.arguments as ProductDraft;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => ReviewDetailsScreen(draft: draft),
        );
      case AppRoutes.catalogPreview:
        final draft = settings.arguments as ProductDraft;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => CatalogPreviewScreen(draft: draft),
        );
      case AppRoutes.setPrice:
        final draft = settings.arguments as ProductDraft;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => SetPriceScreen(draft: draft),
        );
      case AppRoutes.aiPriceAssistant:
        final draft = settings.arguments as ProductDraft;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => AIPriceAssistantScreen(draft: draft),
        );
      case AppRoutes.readyToPublish:
        final draft = settings.arguments as ProductDraft;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => ReadyToPublishScreen(draft: draft),
        );
      case AppRoutes.publishSuccess:
        final draft = settings.arguments as ProductDraft;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => PublishSuccessScreen(draft: draft),
        );

      // B2B routes
      case AppRoutes.b2bHome:
        return _buildRoute(const B2BShellScreen(), settings: settings);

      // Circular Exchange routes
      case AppRoutes.circularExchangeHome:
        return _buildRoute(const CircularExchangeHomeScreen(), settings: settings);
      case AppRoutes.circularExchangeReport:
        return _buildRoute(const ReportMaterialScreen(), settings: settings);
      case AppRoutes.circularExchangeInventory:
        return _buildRoute(const MaterialInventoryScreen(), settings: settings);
      case AppRoutes.circularExchangePools:
        return _buildRoute(const MaterialPoolsScreen(), settings: settings);
      case AppRoutes.circularExchangeNearby:
        return _buildRoute(const NearbyMaterialsScreen(), settings: settings);
      case AppRoutes.circularExchangeRequests:
        return _buildRoute(const ExchangeRequestsScreen(), settings: settings);
      case AppRoutes.circularExchangeExchanges:
        return _buildRoute(const MyExchangesScreen(), settings: settings);
      case AppRoutes.circularExchangeImpact:
        return _buildRoute(const CircularImpactScreen(), settings: settings);
      case AppRoutes.circularExchangeBulkBuyer:
        return _buildRoute(const BulkBuyerMarketplaceScreen(), settings: settings);
      case AppRoutes.circularExchangeBulkCart:
        return _buildRoute(const BulkCartScreen(), settings: settings);
      case AppRoutes.circularExchangeBulkRequests:
        return _buildRoute(const BulkSourcingRequestsScreen(), settings: settings);
      case AppRoutes.circularExchangeNegotiations:
        return _buildRoute(const BulkNegotiationsScreen(), settings: settings);

      default:
        return _buildRoute(_NotFoundScreen(routeName: settings.name ?? 'unknown'), settings: settings);
    }
  }

  static PageRouteBuilder _buildRoute(Widget page, {required RouteSettings settings}) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    );
  }
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({required this.routeName});
  final String routeName;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: HastKalaAppBar(title: 'Not Found', showBackButton: true),
      body: Center(child: Text('Page not found: $routeName')),
    );
  }
}
