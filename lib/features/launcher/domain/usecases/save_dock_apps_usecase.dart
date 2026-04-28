import 'package:dartz/dartz.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/core/usecase/base_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_settings_base_repo.dart';

class SaveDockAppsUseCase implements BaseUseCase<void, List<String>> {
  final LauncherSettingsBaseRepo repo;
  SaveDockAppsUseCase({required this.repo});

  @override
  Future<Either<Failure, void>> call(List<String> params) =>
      repo.saveDockApps(params);
}
