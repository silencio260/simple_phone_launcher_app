import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/core/usecase/base_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/entities/launcher_settings.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/get_settings_usecase.dart';
import 'package:simple_phone_launcher_app/features/launcher/domain/usecases/save_settings_usecase.dart';
import 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  final GetSettingsUseCase getSettingsUseCase;
  final SaveSettingsUseCase saveSettingsUseCase;

  SettingsCubit({
    required this.getSettingsUseCase,
    required this.saveSettingsUseCase,
  }) : super(const SettingsState(settings: LauncherSettings()));

  Future<void> loadSettings() async {
    emit(state.copyWith(isLoading: true));
    final result = await getSettingsUseCase(const NoParams());
    result.fold(
      (_) => emit(state.copyWith(isLoading: false)),
      (settings) => emit(SettingsState(settings: settings)),
    );
  }

  Future<void> setDrawerMode(DrawerMode mode) async {
    final updated = state.settings.copyWith(drawerMode: mode);
    emit(state.copyWith(settings: updated));
    await saveSettingsUseCase(updated);
  }

  Future<void> setHomePageCount(int count) async {
    final updated = state.settings.copyWith(homePageCount: count);
    emit(state.copyWith(settings: updated));
    await saveSettingsUseCase(updated);
  }

  Future<void> setIosMode(bool value) async {
    final updated = state.settings.copyWith(iosMode: value);
    emit(state.copyWith(settings: updated));
    await saveSettingsUseCase(updated);
  }

  Future<void> setBackgroundStyle(BackgroundStyle style) async {
    final updated = state.settings.copyWith(backgroundStyle: style);
    emit(state.copyWith(settings: updated));
    await saveSettingsUseCase(updated);
  }
}
