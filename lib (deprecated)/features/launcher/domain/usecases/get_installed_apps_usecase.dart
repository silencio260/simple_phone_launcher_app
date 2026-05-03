import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/base_usecase.dart';
import '../entities/app_entity.dart';
import '../repositories/launcher_base_repo.dart';

class GetInstalledAppsUseCase extends BaseUseCase<List<AppEntity>, NoParams> {
  final LauncherBaseRepo repo;

  GetInstalledAppsUseCase({required this.repo});

  @override
  Future<Either<Failure, List<AppEntity>>> call(NoParams params) {
    return repo.getInstalledApps();
  }
}
