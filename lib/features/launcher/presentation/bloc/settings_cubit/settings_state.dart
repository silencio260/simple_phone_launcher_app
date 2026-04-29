import 'package:equatable/equatable.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/launcher_settings.dart';

class SettingsState extends Equatable {
  final LauncherSettings settings;
  final bool isLoading;

  const SettingsState({
    required this.settings,
    this.isLoading = false,
  });

  SettingsState copyWith({LauncherSettings? settings, bool? isLoading}) =>
      SettingsState(
        settings: settings ?? this.settings,
        isLoading: isLoading ?? this.isLoading,
      );

  @override
  List<Object?> get props => [settings.drawerMode, settings.homePageCount, settings.iosMode, settings.backgroundStyle, isLoading];
}
