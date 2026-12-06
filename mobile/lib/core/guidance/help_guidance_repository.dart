import '../models/user_role.dart';
import 'help_faq_data_buyer.dart';
import 'help_faq_data_seller.dart';
import 'help_faq_model.dart';

/// Centralized, deterministic repository of predefined FAQs (zero AI calls).
class HelpGuidanceRepository {
  HelpGuidanceRepository._();

  static const List<HelpFAQModel> allFaqs = [
    ...sellerHelpFaqs,
    ...buyerHelpFaqs,
  ];

  static List<HelpFAQModel> faqsForRole(UserRole role) {
    final isSeller = role == UserRole.seller;
    return allFaqs.where((f) {
      if (f.roleScope == HelpRoleScope.both) return true;
      return isSeller
          ? f.roleScope == HelpRoleScope.seller
          : f.roleScope == HelpRoleScope.buyer;
    }).toList();
  }

  static HelpFAQModel? findById(String id) {
    for (final faq in allFaqs) {
      if (faq.id == id) return faq;
    }
    return null;
  }

  static List<HelpFAQModel> relatedFor(HelpFAQModel faq) {
    return faq.relatedIds
        .map(findById)
        .whereType<HelpFAQModel>()
        .toList();
  }
}
