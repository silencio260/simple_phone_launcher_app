import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/base_usecase.dart';
import '../entities/launcher_settings.dart';
import '../repositories/launcher_settings_base_repo.dart';

class SaveSettingsUseCase implements BaseUseCase<void, LauncherSettings> {
  final LauncherSettingsBaseRepo repo;
  SaveSettingsUseCase({required this.repo});

  @override
  Future<Either<Failure, void>> call(LauncherSettings params) =>
      repo.saveSettings(params);
}
