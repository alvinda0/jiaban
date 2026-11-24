import 'package:flutter/material.dart';

class FilterSectionWidget extends StatelessWidget {
  final TextEditingController searchController;
  final String searchHint;
  final VoidCallback onSearch;
  final VoidCallback onReset;
  final List<Widget>? additionalFilters;

  const FilterSectionWidget({
    super.key,
    required this.searchController,
    required this.searchHint,
    required this.onSearch,
    required this.onReset,
    this.additionalFilters,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.grey[100],
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    hintText: searchHint,
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onSubmitted: (_) => onSearch(),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: onSearch,
                icon: const Icon(Icons.search),
                label: const Text('Cari'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: onReset,
                icon: const Icon(Icons.clear),
                label: const Text('Reset'),
              ),
            ],
          ),
          if (additionalFilters != null && additionalFilters!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: additionalFilters!,
            ),
          ],
        ],
      ),
    );
  }
}
