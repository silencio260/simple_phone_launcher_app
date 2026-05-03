import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/base_usecase.dart';
import '../repositories/launcher_base_repo.dart';

class GetFavoriteAppsUseCase extends BaseUseCase<List<String>, NoParams> {
  final LauncherBaseRepo repo;

  GetFavoriteAppsUseCase({required this.repo});

  @override
  Future<Either<Failure, List<String>>> call(NoParams params) {
    return repo.getFavoriteApps();
  }
}
