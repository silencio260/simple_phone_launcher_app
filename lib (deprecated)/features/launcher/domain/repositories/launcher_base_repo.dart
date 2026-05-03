import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../entities/app_entity.dart';

abstract class LauncherBaseRepo {
  Future<Either<Failure, List<AppEntity>>> getInstalledApps();
  Future<Either<Failure, void>> launchApp(String packageName);
  Future<Either<Failure, List<String>>> getFavoriteApps();
  Future<Either<Failure, List<String>>> toggleFavoriteApp(String packageName);
}
