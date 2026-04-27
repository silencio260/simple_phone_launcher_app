import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simple_phone_launcher_app/core/utils/app_colors.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/bloc/launcher_bloc/launcher_bloc.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/l10n/launcher_strings.dart';
import 'package:simple_phone_launcher_app/features/launcher/presentation/widgets/app_list_item.dart';

class AppDrawerScreen extends StatefulWidget {
  final ScrollController scrollController;

  const AppDrawerScreen({super.key, required this.scrollController});

  @override
  State<AppDrawerScreen> createState() => _AppDrawerScreenState();
}

class _AppDrawerScreenState extends State<AppDrawerScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.drawerBackground,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.secondary.withAlpha(80),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchController,
              autofocus: false,
              style: const TextStyle(color: AppColors.primary, fontSize: 16),
              decoration: InputDecoration(
                hintText: LauncherStrings.searchHint,
                prefixIcon: const Icon(Icons.search, color: AppColors.secondary),
                suffixIcon: ValueListenableBuilder(
                  valueListenable: _searchController,
                  builder: (_, value, __) => value.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, color: AppColors.secondary),
                          onPressed: () {
                            _searchController.clear();
                            context
                                .read<LauncherBloc>()
                                .add(const LauncherSearchApps(''));
                          },
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              onChanged: (query) {
                context.read<LauncherBloc>().add(LauncherSearchApps(query));
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: BlocBuilder<LauncherBloc, LauncherState>(
              builder: (context, state) {
                if (state is LauncherLoading) {
                  return const Center(
                    child: Text(
                      LauncherStrings.loadingApps,
                      style: TextStyle(color: AppColors.secondary),
                    ),
                  );
                }

                if (state is LauncherFailure) {
                  return Center(
                    child: Text(
                      state.message,
                      style: const TextStyle(color: AppColors.secondary),
                    ),
                  );
                }

                if (state is LauncherLoaded) {
                  final apps = state.filteredApps;

                  if (apps.isEmpty) {
                    return const Center(
                      child: Text(
                        LauncherStrings.noResults,
                        style: TextStyle(color: AppColors.secondary),
                      ),
                    );
                  }

                  return ListView.builder(
                    controller: widget.scrollController,
                    itemCount: apps.length,
                    itemBuilder: (context, index) => AppListItem(
                      app: apps[index],
                      isFavorite: state.favoritePackageNames
                          .contains(apps[index].packageName),
                    ),
                  );
                }

                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
    );
  }
}
