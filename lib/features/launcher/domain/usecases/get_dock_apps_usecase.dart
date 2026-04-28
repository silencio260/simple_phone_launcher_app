import 'package:dartz/dartz.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/core/usecase/base_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_settings_base_repo.dart';

class GetDockAppsUseCase implements BaseUseCase<List<String>, NoParams> {
  final LauncherSettingsBaseRepo repo;
  GetDockAppsUseCase({required this.repo});

  @override
  Future<Either<Failure, List<String>>> call(NoParams params) =>
      repo.getDockApps();
}
