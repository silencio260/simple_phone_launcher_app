import 'package:dartz/dartz.dart';
import 'package:simple_phone_launcher_app/core/error/failure.dart';
import 'package:simple_phone_launcher_app/core/usecase/base_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/repositories/launcher_base_repo.dart';

class LaunchAppUseCase extends BaseUseCase<void, String> {
  final LauncherBaseRepo repo;

  LaunchAppUseCase({required this.repo});

  @override
  Future<Either<Failure, void>> call(String packageName) {
    return repo.launchApp(packageName);
  }
}
