import 'dart:async';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import '../../core/errors/failures.dart';
import '../../domain/entities/bid_entity.dart';
import '../../domain/entities/transaction_entity.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/user_repository.dart';
import 'api_mappers.dart';

class UserRepositoryImpl implements UserRepository {
  UserRepositoryImpl(this._dio);
  final Dio _dio;

  String _roleToString(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return 'admin';
      case UserRole.seller:
        return 'seller';
      case UserRole.bidder:
        return 'user';
    }
  }

  @override
  Future<Either<Failure, UserEntity>> getUserById(String uid) async {
    try {
      final res = await _dio.get('/auth/me');
      return Right(userFromApi(res.data as Map<String, dynamic>));
    } on DioException catch (_) {
      return const Left(ServerFailure('Failed to load user'));
    }
  }

  @override
  Stream<List<NotificationEntity>> getUserNotifications(String userId) async* {
    try {
      final res = await _dio.get('/notifications');
      final list = (res.data as List)
          .map((e) => notificationFromApi(e as Map<String, dynamic>))
          .toList();
      yield list;
    } catch (_) {
      yield [];
    }
  }

  @override
  Future<Either<Failure, void>> markNotificationRead(
      String notificationId) async {
    try {
      await _dio.patch('/notifications/$notificationId/read');
      return const Right(null);
    } catch (_) {
      return const Left(ServerFailure('Failed to mark notification read'));
    }
  }

  @override
  Future<Either<Failure, void>> markAllNotificationsRead(String userId) async {
    try {
      await _dio.post('/notifications/read-all');
      return const Right(null);
    } catch (_) {
      return const Left(ServerFailure('Failed to mark all notifications read'));
    }
  }

  @override
  Stream<List<TransactionEntity>> getUserTransactions(String userId) async* {
    final res = await _dio.get('/transactions');
    yield (res.data as List)
        .where((e) =>
            const {'Verified top-up', 'Wallet purchase'}.contains(e['type']))
        .map((e) => transactionFromApi(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Either<Failure, void>> updateFcmToken(
      String userId, String token) async {
    try {
      await _dio.patch('/auth/me', data: {'fcm_token': token});
      return const Right(null);
    } catch (_) {
      return const Left(ServerFailure('Failed to update FCM token'));
    }
  }

  @override
  Stream<UserEntity?> getUserStream(String userId) async* {
    try {
      final res = await _dio.get('/auth/me');
      yield userFromApi(res.data as Map<String, dynamic>);
    } catch (_) {
      yield null;
    }
  }

  @override
  Stream<List<UserEntity>> getAllUsers() async* {
    try {
      final res = await _dio.get('/admin/users');
      final list = (res.data as List)
          .map((e) => userFromApi(e as Map<String, dynamic>))
          .toList();
      yield list;
    } catch (_) {
      yield [];
    }
  }

  @override
  Future<Either<Failure, void>> updateUserRole(
      String uid, UserRole role) async {
    try {
      await _dio.patch(
        '/admin/users/$uid/role',
        data: {'role': _roleToString(role)},
      );
      return const Right(null);
    } catch (_) {
      return const Left(ServerFailure('Failed to update user role'));
    }
  }

  Future<({Uri url, String id})> createCheckout(
      String currency, int amountMinor) async {
    final result = await _dio.post<Map>('/wallet/checkout', data: {
      'currency': currency,
      'amount_minor': amountMinor,
    });
    final url = Uri.parse(result.data!['url'] as String);
    if (url.scheme != 'https' ||
        url.host != 'checkout.stripe.com' ||
        url.userInfo.isNotEmpty ||
        url.port != 443) {
      throw const FormatException('Invalid checkout destination');
    }
    return (url: url, id: result.data!['session_id'] as String);
  }

  Future<bool> checkoutCredited(String id) async {
    final result =
        await _dio.get<Map>('/wallet/checkout/${Uri.encodeComponent(id)}');
    return result.data?['credited'] == true;
  }
}
