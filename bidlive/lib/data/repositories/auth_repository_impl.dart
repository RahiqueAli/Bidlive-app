import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/local_market.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../core/errors/failures.dart';
import '../../core/services/api_client.dart';
import '../../core/services/ws_service.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import 'api_mappers.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this.prefs);
  final SharedPreferences prefs;
  static const _demoKey = 'local_demo_active_v1';

  final ApiClient _api = ApiClient.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);
  final StreamController<UserEntity?> _authController =
      StreamController<UserEntity?>.broadcast();
  UserEntity? _cachedUser;
  bool _initialized = false;

  @override
  Stream<UserEntity?> get authStateChanges async* {
    if (!_initialized) {
      _initialized = true;
      _cachedUser = await getCurrentUser();
    }
    yield _cachedUser;
    yield* _authController.stream;
  }

  void _setUser(UserEntity? user) {
    _cachedUser = user;
    _authController.add(user);
    if (user != null && user.uid != LocalMarket.uid) {
      WsService.instance.connect();
    } else {
      WsService.instance.disconnect();
    }
  }

  String _dioError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['error'] != null) {
      return data['error'].toString();
    }
    final status = e.response?.statusCode;
    final detail = e.message ?? e.type.name;
    return status != null ? '$fallback (HTTP $status)' : '$fallback ($detail)';
  }

  @override
  Future<Either<Failure, UserEntity>> signInWithEmail(
    String email,
    String password,
  ) async {
    try {
      final res = await _api.dio.post(
        '/auth/login',
        data: {'email': email.trim(), 'password': password},
      );
      final data = res.data as Map<String, dynamic>;
      await prefs.remove(_demoKey);
      await _api.saveToken(data['token'] as String);
      final user = userFromApi(data['user'] as Map<String, dynamic>);
      _setUser(user);
      return Right(user);
    } on DioException catch (e) {
      return Left(AuthFailure(_dioError(e, 'Invalid email or password')));
    } catch (_) {
      return const Left(AuthFailure('Sign in failed. Please try again.'));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> registerWithEmail(
    String email,
    String password,
    String name,
  ) async {
    try {
      final res = await _api.dio.post(
        '/auth/register',
        data: {
          'name': name.trim(),
          'email': email.trim(),
          'password': password,
        },
      );
      final data = res.data as Map<String, dynamic>;
      await prefs.remove(_demoKey);
      await _api.saveToken(data['token'] as String);
      final user = userFromApi(data['user'] as Map<String, dynamic>);
      _setUser(user);
      return Right(user);
    } on DioException catch (e) {
      return Left(AuthFailure(_dioError(e, 'Registration failed')));
    } catch (_) {
      return const Left(AuthFailure('Registration failed. Please try again.'));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> signInWithGoogle() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) {
        return const Left(AuthFailure('Google Sign-In cancelled.'));
      }
      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;
      if (idToken == null && accessToken == null) {
        return const Left(AuthFailure('Could not retrieve Google token.'));
      }

      final res = await _api.dio.post(
        '/auth/google',
        data: {
          if (idToken != null) 'idToken': idToken,
          if (accessToken != null) 'accessToken': accessToken,
        },
      );
      final data = res.data as Map<String, dynamic>;
      await prefs.remove(_demoKey);
      await _api.saveToken(data['token'] as String);
      final user = userFromApi(data['user'] as Map<String, dynamic>);
      _setUser(user);
      return Right(user);
    } on DioException catch (e) {
      return Left(AuthFailure(_dioError(e, 'Google Sign-In failed on server')));
    } catch (e) {
      return Left(AuthFailure('Google Sign-In failed: $e'));
    }
  }

  Future<Either<Failure, UserEntity>> signInAsDemo() async {
    try {
      final user = userFromApi(LocalMarket.profile(prefs));
      await _api.clearToken();
      await prefs.setBool(_demoKey, true);
      _setUser(user);
      return Right(user);
    } catch (_) {
      return const Left(
          AuthFailure('Instant demo login failed. Please try again.'));
    }
  }

  @override
  Future<Either<Failure, void>> signOut() async {
    await prefs.remove(_demoKey);
    try {
      if (_cachedUser?.uid != LocalMarket.uid) await _googleSignIn.signOut();
    } catch (_) {}
    await _api.clearToken();
    _setUser(null);
    return const Right(null);
  }

  @override
  Future<Either<Failure, void>> sendPasswordResetEmail(String email) async {
    return const Left(
      AuthFailure(
          'Password reset emails are not yet enabled on the Render backend.'),
    );
  }

  @override
  Future<Either<Failure, UserEntity>> updateProfile({
    String? name,
    String? phone,
    String? avatarUrl,
  }) async {
    try {
      if (_cachedUser?.uid == LocalMarket.uid) {
        return const Left(
            ServerFailure('Use a real account to edit your profile.'));
      }
      final res = await _api.dio.patch(
        '/auth/me',
        data: {
          if (name != null) 'name': name,
          if (avatarUrl != null) 'avatar_url': avatarUrl,
        },
      );
      final user = userFromApi(res.data as Map<String, dynamic>);
      _setUser(user);
      return Right(user);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to update profile')));
    } catch (_) {
      return const Left(ServerFailure('Failed to update profile'));
    }
  }

  @override
  Future<UserEntity?> getCurrentUser() async {
    try {
      if (prefs.getBool(_demoKey) == true) {
        return userFromApi(LocalMarket.profile(prefs));
      }
      final token = await _api.getToken();
      if (token == null || token.isEmpty) return null;
      final res = await _api.dio.get('/auth/me');
      final user = userFromApi(res.data as Map<String, dynamic>);
      if (user.uid == 'demo-user-bidlive' || user.email == 'demo@bidlive.app') {
        await _api.clearToken();
        return null;
      }
      _cachedUser = user;
      WsService.instance.connect();
      return user;
    } catch (_) {
      return null;
    }
  }
}
