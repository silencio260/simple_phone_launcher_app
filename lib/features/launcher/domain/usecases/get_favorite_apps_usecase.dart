import 'package:dartz/dartz.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/core/usecase/base_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_base_repo.dart';

class GetFavoriteAppsUseCase extends BaseUseCase<List<String>, NoParams> {
  final LauncherBaseRepo repo;

  GetFavoriteAppsUseCase({required this.repo});

  @override
  Future<Either<Failure, List<String>>> call(NoParams params) {
    return repo.getFavoriteApps();
  }
}
