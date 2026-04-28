import 'package:dartz/dartz.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/launcher_settings.dart';

abstract class LauncherSettingsBaseRepo {
  Future<Either<Failure, LauncherSettings>> getSettings();
  Future<Either<Failure, void>> saveSettings(LauncherSettings settings);
  Future<Either<Failure, List<String>>> getDockApps();
  Future<Either<Failure, void>> saveDockApps(List<String> packageNames);
}
