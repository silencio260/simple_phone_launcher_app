import 'package:dartz/dartz.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/features/launcher/data/datasources/local/settings_local_data_source.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/launcher_settings.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_settings_base_repo.dart';

class LauncherSettingsRepo implements LauncherSettingsBaseRepo {
  final SettingsBaseLocalDataSource localDataSource;

  LauncherSettingsRepo({required this.localDataSource});

  @override
  Future<Either<Failure, LauncherSettings>> getSettings() async {
    try {
      final settings = await localDataSource.getSettings();
      return Right(settings);
    } catch (e) {
      return Left(UnexpectedFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> saveSettings(LauncherSettings settings) async {
    try {
      await localDataSource.saveSettings(settings);
      return const Right(null);
    } catch (e) {
      return Left(UnexpectedFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<String>>> getDockApps() async {
    try {
      final apps = await localDataSource.getDockApps();
      return Right(apps);
    } catch (e) {
      return Left(UnexpectedFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> saveDockApps(List<String> packageNames) async {
    try {
      await localDataSource.saveDockApps(packageNames);
      return const Right(null);
    } catch (e) {
      return Left(UnexpectedFailure(e.toString()));
    }
  }
}
