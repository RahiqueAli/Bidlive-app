import 'dart:async';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import '../../core/errors/failures.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/bid_entity.dart';
import '../../domain/entities/transaction_entity.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/user_repository.dart';
import 'api_mappers.dart';

class UserRepositoryImpl implements UserRepository {
  UserRepositoryImpl();

  final ApiClient _api = ApiClient.instance;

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
      final res = await _api.dio.get('/auth/me');
      return Right(userFromApi(res.data as Map<String, dynamic>));
    } on DioException catch (_) {
      return const Left(ServerFailure('Failed to load user'));
    }
  }

  @override
  Stream<List<NotificationEntity>> getUserNotifications(String userId) async* {
    try {
      final res = await _api.dio.get('/notifications');
      final list = (res.data as List)
          .map((e) => notificationFromApi(e as Map<String, dynamic>))
          .toList();
      yield list;
    } catch (_) {
      yield [];
    }
  }

  @override
  Future<Either<Failure, void>> markNotificationRead(String notificationId) async {
    try {
      await _api.dio.patch('/notifications/$notificationId/read');
      return const Right(null);
    } catch (_) {
      return const Left(ServerFailure('Failed to mark notification read'));
    }
  }

  @override
  Future<Either<Failure, void>> markAllNotificationsRead(String userId) async {
    try {
      await _api.dio.post('/notifications/read-all');
      return const Right(null);
    } catch (_) {
      return const Left(ServerFailure('Failed to mark all notifications read'));
    }
  }

  @override
  Stream<List<TransactionEntity>> getUserTransactions(String userId) async* {
    try {
      final res = await _api.dio.get('/transactions');
      final list = (res.data as List)
          .map((e) => transactionFromApi(e as Map<String, dynamic>))
          .toList();
      yield list;
    } catch (_) {
      yield [];
    }
  }

  @override
  Future<Either<Failure, void>> topUpWallet(double amount) async {
    try {
      await _api.dio.post('/wallet/top-up', data: {'amount': amount});
      return const Right(null);
    } on DioException catch (e) {
      final msg = (e.response?.data is Map && e.response?.data['error'] != null)
          ? e.response!.data['error'].toString()
          : 'Wallet top-up failed';
      return Left(PaymentFailure(msg));
    }
  }

  @override
  Future<Either<Failure, void>> withdrawFromWallet(double amount) async {
    try {
      await _api.dio.post('/wallet/withdraw', data: {'amount': amount});
      return const Right(null);
    } on DioException catch (e) {
      final msg = (e.response?.data is Map && e.response?.data['error'] != null)
          ? e.response!.data['error'].toString()
          : 'Wallet withdrawal failed';
      return Left(PaymentFailure(msg));
    }
  }

  @override
  Future<Either<Failure, void>> updateFcmToken(String userId, String token) async {
    try {
      await _api.dio.patch('/auth/me', data: {'fcm_token': token});
      return const Right(null);
    } catch (_) {
      return const Left(ServerFailure('Failed to update FCM token'));
    }
  }

  @override
  Stream<UserEntity?> getUserStream(String userId) async* {
    try {
      final res = await _api.dio.get('/auth/me');
      yield userFromApi(res.data as Map<String, dynamic>);
    } catch (_) {
      yield null;
    }
  }

  @override
  Stream<List<UserEntity>> getAllUsers() async* {
    try {
      final res = await _api.dio.get('/admin/users');
      final list = (res.data as List)
          .map((e) => userFromApi(e as Map<String, dynamic>))
          .toList();
      yield list;
    } catch (_) {
      yield [];
    }
  }

  @override
  Future<Either<Failure, void>> updateUserRole(String uid, UserRole role) async {
    try {
      await _api.dio.patch(
        '/admin/users/$uid/role',
        data: {'role': _roleToString(role)},
      );
      return const Right(null);
    } catch (_) {
      return const Left(ServerFailure('Failed to update user role'));
    }
  }

  @override
  Future<Either<Failure, void>> adjustUserBalance(
    String uid,
    double newBalance,
    double amountChange,
    String type,
  ) async {
    try {
      await _api.dio.patch(
        '/admin/users/$uid/balance',
        data: {'wallet_balance': newBalance},
      );
      return const Right(null);
    } catch (_) {
      return const Left(ServerFailure('Failed to adjust user balance'));
    }
  }
}
