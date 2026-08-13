import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/items_provider.dart';
import '../../utils/app_theme.dart';
import '../../utils/constants.dart';
import '../../widgets/item_card.dart';
import '../../widgets/loading_widget.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
        children: [
          // Search bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search for items',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          Provider.of<ItemsProvider>(context, listen: false)
                              .searchItems('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppTheme.backgroundColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (value) {
                Provider.of<ItemsProvider>(context, listen: false)
                    .searchItems(value);
                setState(() {});
              },
            ),
          ),

          // Filter chips
          Container(
            height: 60,
            color: Colors.white,
            child: Consumer<ItemsProvider>(
              builder: (context, itemsProvider, _) {
                return ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _buildFilterChip(
                      'All',
                      itemsProvider.selectedFilter == 'All',
                      () => itemsProvider.filterByStatus('All'),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      AppConstants.statusLost,
                      itemsProvider.selectedFilter == AppConstants.statusLost,
                      () => itemsProvider.filterByStatus(AppConstants.statusLost),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      AppConstants.statusFound,
                      itemsProvider.selectedFilter == AppConstants.statusFound,
                      () => itemsProvider.filterByStatus(AppConstants.statusFound),
                    ),
                  ],
                );
              },
            ),
          ),

          // Items list
          Expanded(
            child: Consumer<ItemsProvider>(
              builder: (context, itemsProvider, _) {
                if (itemsProvider.isLoading) {
                  return const LoadingWidget(message: 'Loading items...');
                }

                if (itemsProvider.items.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.inbox_outlined,
                          size: 64,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No items found',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Try adjusting your filters or search',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    // Refresh is handled by the stream
                    await Future.delayed(const Duration(seconds: 1));
                  },
                  child: ListView.builder(
                    itemCount: itemsProvider.items.length,
                    itemBuilder: (context, index) {
                      final item = itemsProvider.items[index];
                      return ItemCard(item: item);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.primaryColor.withValues(alpha: 0.2),
      checkmarkColor: AppTheme.primaryColor,
      labelStyle: TextStyle(
        color: isSelected ? AppTheme.primaryColor : AppTheme.textSecondaryColor,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }
}