import 'package:dartz/dartz.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';

abstract class LauncherBaseRepo {
  Future<Either<Failure, List<AppEntity>>> getInstalledApps();
  Future<Either<Failure, void>> launchApp(String packageName);
  Future<Either<Failure, List<String>>> getFavoriteApps();
  Future<Either<Failure, List<String>>> toggleFavoriteApp(String packageName);
}
