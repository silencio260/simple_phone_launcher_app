import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/base_usecase.dart';
import '../repositories/launcher_base_repo.dart';

class LaunchAppUseCase extends BaseUseCase<void, String> {
  final LauncherBaseRepo repo;

  LaunchAppUseCase({required this.repo});

  @override
  Future<Either<Failure, void>> call(String packageName) {
    return repo.launchApp(packageName);
  }
}
