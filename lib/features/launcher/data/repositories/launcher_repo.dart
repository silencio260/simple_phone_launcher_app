import 'package:dartz/dartz.dart';
import 'package:flutter/services.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/datasources/local/launcher_local_data_source.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/mappers.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_base_repo.dart';

class LauncherRepo implements LauncherBaseRepo {
  final LauncherBaseLocalDataSource localDataSource;

  LauncherRepo({required this.localDataSource});

  @override
  Future<Either<Failure, List<AppEntity>>> getInstalledApps() async {
    try {
      final models = await localDataSource.getInstalledApps();
      return Right(models.map((m) => m.toDomain()).toList());
    } catch (e) {
      return Left(PlatformFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> launchApp(String packageName) async {
    try {
      await localDataSource.launchApp(packageName);
      return const Right(null);
    } on PlatformException catch (e) {
      return Left(PlatformFailure(e.message ?? 'Could not launch app'));
    } catch (e) {
      return Left(UnexpectedFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<String>>> getFavoriteApps() async {
    try {
      final favorites = await localDataSource.getFavoriteApps();
      return Right(favorites);
    } catch (e) {
      return Left(UnexpectedFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<String>>> toggleFavoriteApp(
      String packageName) async {
    try {
      final updated = await localDataSource.toggleFavoriteApp(packageName);
      return Right(updated);
    } catch (e) {
      return Left(UnexpectedFailure(e.toString()));
    }
  }
}
