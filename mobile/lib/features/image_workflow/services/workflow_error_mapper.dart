import 'dart:async';
import 'dart:io';

/// User-friendly error wrapper so raw exceptions, Python tracebacks, or HTTP
/// dumps are never shown to the artisan.
class FriendlyWorkflowException implements Exception {
  final String messageEn;
  final String messageHi;

  const FriendlyWorkflowException({
    required this.messageEn,
    required this.messageHi,
  });

  String message(bool isHi) => isHi ? messageHi : messageEn;

  @override
  String toString() => messageEn;
}

class WorkflowErrorMapper {
  static String format(Object error, {bool isHi = false}) {
    if (error is FriendlyWorkflowException) {
      return error.message(isHi);
    }
    if (error is TimeoutException) {
      return isHi
          ? 'फोटो तैयार करने में थोड़ा समय लग रहा है। कृपया दोबारा कोशिश करें।'
          : 'Photo processing took too long. Please try again.';
    }
    if (error is SocketException) {
      return isHi
          ? 'इंटरनेट या सर्वर से कनेक्शन नहीं हो पा रहा है। कृपया नेटवर्क जांचें।'
          : 'Cannot reach the server. Please check your connection and try again.';
    }
    return isHi
        ? 'फोटो तैयार करते समय थोड़ी समस्या आई है। कृपया दोबारा कोशिश करें। आपकी original फोटो सुरक्षित है।'
        : 'There was a problem preparing your photo. Please try again. Your original photo is safe.';
  }
}
