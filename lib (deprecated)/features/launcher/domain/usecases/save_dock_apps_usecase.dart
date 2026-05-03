import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/base_usecase.dart';
import '../repositories/launcher_settings_base_repo.dart';

class SaveDockAppsUseCase implements BaseUseCase<void, List<String>> {
  final LauncherSettingsBaseRepo repo;
  SaveDockAppsUseCase({required this.repo});

  @override
  Future<Either<Failure, void>> call(List<String> params) =>
      repo.saveDockApps(params);
}
