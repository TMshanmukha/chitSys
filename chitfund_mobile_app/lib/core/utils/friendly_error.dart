import 'package:dio/dio.dart';

/// Direct port of frontend/src/utils/friendlyError.js.
class FriendlyError {
  FriendlyError._();

  static String getMessage(
    Object? error, [
    String defaultFallback = 'An unexpected issue occurred. Please try again.',
  ]) {
    if (error == null) return defaultFallback;
    if (error is String) {
      return _cleanMessageString(error, defaultFallback);
    }

    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return 'The connection timed out while waiting for a response. Please check your network and try again.';
      }
      if (error.type == DioExceptionType.connectionError ||
          (error.error?.toString().toLowerCase().contains('socketexception') ?? false) ||
          error.message?.toLowerCase().contains('network error') == true ||
          error.message?.toLowerCase().contains('failed host lookup') == true ||
          error.message?.toLowerCase().contains('you are offline') == true) {
        if (error.message != null && error.message!.toLowerCase().contains('you are offline')) {
          return error.message!;
        }
        return 'Unable to reach the server. Please verify your internet connection or check if the server is online.';
      }

      final respData = error.response?.data;
      if (respData is Map) {
        final serverMsg = respData['message'] ?? respData['error'];
        if (serverMsg is String && serverMsg.trim().isNotEmpty) {
          return _cleanMessageString(serverMsg, defaultFallback);
        }
      }

      final status = error.response?.statusCode;
      if (status == 400) {
        return 'The entered details are incomplete or invalid. Please check the form and try again.';
      }
      if (status == 401) {
        return 'Incorrect username or password, or your session has expired. Please sign in again.';
      }
      if (status == 403) {
        return 'You do not have administrative permission to perform this action.';
      }
      if (status == 404) {
        return 'The requested record or chit fund information was not found.';
      }
      if (status == 409) {
        return 'This record or entry already exists in the system. Please verify details.';
      }
      if (status == 413) {
        return 'The selected photo or upload is too large. Please pick a smaller image or retake it.';
      }
      if (status == 429) {
        return 'Too many attempts in a short period. Please wait a moment before trying again.';
      }
      if (status != null && status >= 500) {
        return 'The server encountered a temporary issue. Please refresh or try again shortly.';
      }
    }

    return _cleanMessageString(error.toString(), defaultFallback);
  }

  static String _cleanMessageString(String msg, String defaultFallback) {
    var trimmed = msg.trim();
    if (trimmed.startsWith('Exception: ')) {
      trimmed = trimmed.substring(11).trim();
    }
    final lower = trimmed.toLowerCase();

    if (lower.contains('er_dup_entry') || lower.contains('duplicate entry')) {
      if (lower.contains('username')) {
        return 'This username is already taken. Please select a different username.';
      }
      if (lower.contains('phone') || lower.contains('mobile')) {
        return 'This phone number is already registered with another member or account.';
      }
      return 'A record with these details already exists. Please use unique information.';
    }

    if (lower.contains('econnrefused') ||
        lower.contains('protocol_connection_lost') ||
        lower.contains('connection lost')) {
      return 'Database or backend connection was interrupted. Please try again in a moment.';
    }

    if (lower.contains('network error') ||
        lower.contains('failed host lookup') ||
        lower.contains('socketexception')) {
      return 'Unable to reach the server. Please verify your internet connection or check if the server is online.';
    }

    if (lower.contains('foreign key constraint fails') || lower.contains('referenced row')) {
      return 'Cannot complete this action because this record is actively linked to other entries.';
    }

    if (lower.contains('jwt expired') || lower.contains('tokenexpired')) {
      return 'Your security session has expired. Please log in again to continue.';
    }
    if (lower.contains('jwt malformed') || lower.contains('invalid signature')) {
      return 'Your security token is invalid. Please log in again.';
    }

    if (lower.contains('request failed with status code 500')) {
      return 'The server experienced an internal error processing your request. Please try again.';
    }
    if (lower.contains('request failed with status code 401')) {
      return 'Authentication required or incorrect credentials. Please verify and try again.';
    }
    if (lower.contains('request failed with status code 403')) {
      return 'Access denied. You lack permission to execute this operation.';
    }

    if (lower.contains('typeerror') || lower.contains('referenceerror') || lower.contains('syntaxerror')) {
      return defaultFallback;
    }

    return trimmed.isNotEmpty ? trimmed : defaultFallback;
  }
}
