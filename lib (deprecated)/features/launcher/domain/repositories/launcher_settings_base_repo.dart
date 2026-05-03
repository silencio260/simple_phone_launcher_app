import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../entities/launcher_settings.dart';

abstract class LauncherSettingsBaseRepo {
  Future<Either<Failure, LauncherSettings>> getSettings();
  Future<Either<Failure, void>> saveSettings(LauncherSettings settings);
  Future<Either<Failure, List<String>>> getDockApps();
  Future<Either<Failure, void>> saveDockApps(List<String> packageNames);
}
