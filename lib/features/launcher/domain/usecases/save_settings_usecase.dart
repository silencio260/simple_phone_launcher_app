import 'package:dartz/dartz.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/core/usecase/base_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/launcher_settings.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_settings_base_repo.dart';

class SaveSettingsUseCase implements BaseUseCase<void, LauncherSettings> {
  final LauncherSettingsBaseRepo repo;
  SaveSettingsUseCase({required this.repo});

  @override
  Future<Either<Failure, void>> call(LauncherSettings params) =>
      repo.saveSettings(params);
}
