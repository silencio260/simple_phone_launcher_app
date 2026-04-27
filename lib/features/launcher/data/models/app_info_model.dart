import 'dart:typed_data';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/app_entity.dart';

class AppInfoModel extends AppEntity {
  const AppInfoModel({
    required super.name,
    required super.packageName,
    super.icon,
  });

  factory AppInfoModel.fromInstalledApp({
    required String name,
    required String packageName,
    Uint8List? icon,
  }) =>
      AppInfoModel(name: name, packageName: packageName, icon: icon);
}
