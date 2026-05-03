import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/base_usecase.dart';
import '../repositories/launcher_settings_base_repo.dart';

class GetDockAppsUseCase implements BaseUseCase<List<String>, NoParams> {
  final LauncherSettingsBaseRepo repo;
  GetDockAppsUseCase({required this.repo});

  @override
  Future<Either<Failure, List<String>>> call(NoParams params) =>
      repo.getDockApps();
}
