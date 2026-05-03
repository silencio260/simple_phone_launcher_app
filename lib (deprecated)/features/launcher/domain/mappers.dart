import '../data/models/app_info_model.dart';
import 'entities/app_entity.dart';

extension AppInfoModelMapper on AppInfoModel {
  AppEntity toDomain() =>
      AppEntity(name: name, packageName: packageName, icon: icon);
}
