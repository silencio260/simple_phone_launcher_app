import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/base_usecase.dart';
import '../entities/launcher_settings.dart';
import '../repositories/launcher_settings_base_repo.dart';

class GetSettingsUseCase implements BaseUseCase<LauncherSettings, NoParams> {
  final LauncherSettingsBaseRepo repo;
  GetSettingsUseCase({required this.repo});

  @override
  Future<Either<Failure, LauncherSettings>> call(NoParams params) =>
      repo.getSettings();
}
