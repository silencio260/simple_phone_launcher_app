import 'package:dartz/dartz.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/core/usecase/base_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/launcher_settings.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_settings_base_repo.dart';

class GetSettingsUseCase implements BaseUseCase<LauncherSettings, NoParams> {
  final LauncherSettingsBaseRepo repo;
  GetSettingsUseCase({required this.repo});

  @override
  Future<Either<Failure, LauncherSettings>> call(NoParams params) =>
      repo.getSettings();
}
