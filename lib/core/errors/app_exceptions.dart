import 'package:flutter/foundation.dart';

abstract class AppException implements Exception {
  final String message;
  final String? code;
  final dynamic originalError;
  final StackTrace? stackTrace;

  const AppException(
    this.message, {
    this.code,
    this.originalError,
    this.stackTrace,
  });

  @override
  String toString() => '${runtimeType}: $message${code != null ? ' (Code: $code)' : ''}';
}

// Network Exceptions
class NetworkException extends AppException {
  const NetworkException(super.message, {super.code, super.originalError, super.stackTrace});
}

class NoConnectionException extends NetworkException {
  const NoConnectionException() : super('No internet connection available', code: 'NO_CONNECTION');
}

class TimeoutException extends NetworkException {
  const TimeoutException([super.message = 'Request timed out']) : super(code: 'TIMEOUT');
}

class ServerException extends NetworkException {
  final int? statusCode;
  const ServerException(super.message, {this.statusCode, super.code, super.originalError, super.stackTrace});
}

class UnauthorizedException extends ServerException {
  const UnauthorizedException([super.message = 'Unauthorized']) : super(statusCode: 401, code: 'UNAUTHORIZED');
}

class ForbiddenException extends ServerException {
  const ForbiddenException([super.message = 'Access forbidden']) : super(statusCode: 403, code: 'FORBIDDEN');
}

class NotFoundException extends ServerException {
  const NotFoundException([super.message = 'Resource not found']) : super(statusCode: 404, code: 'NOT_FOUND');
}

class ConflictException extends ServerException {
  const ConflictException([super.message = 'Resource conflict']) : super(statusCode: 409, code: 'CONFLICT');
}

class RateLimitException extends ServerException {
  final Duration? retryAfter;
  const RateLimitException([super.message = 'Too many requests'], {this.retryAfter})
      : super(statusCode: 429, code: 'RATE_LIMITED');
}

// Database Exceptions
class DatabaseException extends AppException {
  const DatabaseException(super.message, {super.code, super.originalError, super.stackTrace});
}

class RecordNotFoundException extends DatabaseException {
  const RecordNotFoundException([super.message = 'Record not found']) : super(code: 'RECORD_NOT_FOUND');
}

class DuplicateRecordException extends DatabaseException {
  const DuplicateRecordException([super.message = 'Record already exists']) : super(code: 'DUPLICATE_RECORD');
}

class ConstraintViolationException extends DatabaseException {
  const ConstraintViolationException(super.message, {super.code, super.originalError, super.stackTrace});
}

class MigrationException extends DatabaseException {
  const MigrationException(super.message, {super.code, super.originalError, super.stackTrace});
}

// Sync Exceptions
class SyncException extends AppException {
  const SyncException(super.message, {super.code, super.originalError, super.stackTrace});
}

class ConflictResolutionException extends SyncException {
  final Map<String, dynamic> localData;
  final Map<String, dynamic> remoteData;
  const ConflictResolutionException(
    super.message, {
    required this.localData,
    required this.remoteData,
    super.code,
    super.originalError,
    super.stackTrace,
  });
}

class SyncQueueFullException extends SyncException {
  const SyncQueueFullException() : super('Sync queue is full', code: 'SYNC_QUEUE_FULL');
}

// Auth Exceptions
class AuthException extends AppException {
  const AuthException(super.message, {super.code, super.originalError, super.stackTrace});
}

class InvalidCredentialsException extends AuthException {
  const InvalidCredentialsException() : super('Invalid credentials', code: 'INVALID_CREDENTIALS');
}

class SessionExpiredException extends AuthException {
  const SessionExpiredException() : super('Session expired, please login again', code: 'SESSION_EXPIRED');
}

class PinRequiredException extends AuthException {
  const PinRequiredException() : super('PIN required for offline access', code: 'PIN_REQUIRED');
}

class InvalidPinException extends AuthException {
  const InvalidPinException() : super('Invalid PIN', code: 'INVALID_PIN');
}

class BiometricNotAvailableException extends AuthException {
  const BiometricNotAvailableException() : super('Biometric authentication not available', code: 'BIOMETRIC_UNAVAILABLE');
}

class BiometricFailedException extends AuthException {
  const BiometricFailedException() : super('Biometric authentication failed', code: 'BIOMETRIC_FAILED');
}

// Hardware Exceptions
class HardwareException extends AppException {
  const HardwareException(super.message, {super.code, super.originalError, super.stackTrace});
}

class PrinterNotFoundException extends HardwareException {
  const PrinterNotFoundException() : super('Printer not found', code: 'PRINTER_NOT_FOUND');
}

class PrinterConnectionException extends HardwareException {
  const PrinterConnectionException(super.message, {super.code, super.originalError, super.stackTrace});
}

class PrinterPaperOutException extends HardwareException {
  const PrinterPaperOutException() : super('Printer out of paper', code: 'PRINTER_PAPER_OUT');
}

class ScannerNotFoundException extends HardwareException {
  const ScannerNotFoundException() : super('Scanner not found', code: 'SCANNER_NOT_FOUND');
}

class CashDrawerException extends HardwareException {
  const CashDrawerException(super.message, {super.code, super.originalError, super.stackTrace});
}

// Validation Exceptions
class ValidationException extends AppException {
  final Map<String, String> fieldErrors;
  const ValidationException(
    super.message, {
    required this.fieldErrors,
    super.code,
    super.originalError,
    super.stackTrace,
  });
}

class InsufficientStockException extends ValidationException {
  final int available;
  final int requested;
  const InsufficientStockException({
    required this.available,
    required this.requested,
  }) : super(
    'Insufficient stock: $available available, $requested requested',
    fieldErrors: {'quantity': 'Insufficient stock'},
    code: 'INSUFFICIENT_STOCK',
  );
}

class InvalidQuantityException extends ValidationException {
  const InvalidQuantityException() : super(
    'Invalid quantity',
    fieldErrors: {'quantity': 'Must be greater than 0'},
    code: 'INVALID_QUANTITY',
  );
}

// Business Logic Exceptions
class BusinessLogicException extends AppException {
  const BusinessLogicException(super.message, {super.code, super.originalError, super.stackTrace});
}

class ShiftNotOpenException extends BusinessLogicException {
  const ShiftNotOpenException() : super('No active shift. Please open a shift first.', code: 'SHIFT_NOT_OPEN');
}

class ShiftAlreadyOpenException extends BusinessLogicException {
  const ShiftAlreadyOpenException() : super('A shift is already open', code: 'SHIFT_ALREADY_OPEN');
}

class InsufficientPermissionsException extends BusinessLogicException {
  const InsufficientPermissionsException([super.message = 'Insufficient permissions'])
      : super(code: 'INSUFFICIENT_PERMISSIONS');
}

class CartEmptyException extends BusinessLogicException {
  const CartEmptyException() : super('Cart is empty', code: 'CART_EMPTY');
}

class PaymentAmountMismatchException extends BusinessLogicException {
  final double expected;
  final double received;
  const PaymentAmountMismatchException({required this.expected, required this.received})
      : super(
    'Payment amount mismatch: expected $expected, received $received',
    code: 'PAYMENT_MISMATCH',
  );
}

class RefundNotAllowedException extends BusinessLogicException {
  const RefundNotAllowedException([super.message = 'Refund not allowed for this order'])
      : super(code: 'REFUND_NOT_ALLOWED');
}

// Result wrapper for functional error handling
sealed class Result<T> {
  const Result();

  T get value => switch (this) {
    Success(value: final v) => v,
    Failure() => throw StateError('Cannot get value from Failure'),
  };

  AppException get error => switch (this) {
    Failure(error: final e) => e,
    Success() => throw StateError('Cannot get error from Success'),
  };

  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure<T>;

  R fold<R>({
    required R Function(T value) onSuccess,
    required R Function(AppException error) onFailure,
  }) => switch (this) {
    Success(value: final v) => onSuccess(v),
    Failure(error: final e) => onFailure(e),
  };
}

class Success<T> extends Result<T> {
  final T value;
  const Success(this.value);
}

class Failure<T> extends Result<T> {
  final AppException error;
  const Failure(this.error);
}

// Extension for easy Result creation
extension ResultX<T> on T {
  Result<T> get success => Success(this);
}

extension FutureResultX<T> on Future<T> {
  Future<Result<T>> toResult() async {
    try {
      final value = await this;
      return Success(value);
    } on AppException catch (e) {
      return Failure(e);
    } catch (e, st) {
      return Failure(AppException(
        e.toString(),
        originalError: e,
        stackTrace: st,
      ));
    }
  }
}