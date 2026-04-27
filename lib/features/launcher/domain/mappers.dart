import 'package:simple_phone_launcher_app/features/launcher/data/models/app_info_model.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';

extension AppInfoModelMapper on AppInfoModel {
  AppEntity toDomain() => AppEntity(
        name: name,
        packageName: packageName,
        icon: icon,
      );
}
