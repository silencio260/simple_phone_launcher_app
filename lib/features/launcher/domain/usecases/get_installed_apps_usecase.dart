import 'package:dartz/dartz.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/core/usecase/base_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_base_repo.dart';

class GetInstalledAppsUseCase extends BaseUseCase<List<AppEntity>, NoParams> {
  final LauncherBaseRepo repo;

  GetInstalledAppsUseCase({required this.repo});

  @override
  Future<Either<Failure, List<AppEntity>>> call(NoParams params) {
    return repo.getInstalledApps();
  }
}
