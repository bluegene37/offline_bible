import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/search_controller.dart';

class SearchHistoryList extends StatelessWidget {
  const SearchHistoryList({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<BibleSearchController>(
      builder: (controller) {
        return Column(
          children: [
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              // Gene - Nov, 27, 2026: Wrap header title in Expanded so SearchHistoryList does not overflow on narrow screens or large Dynamic Type scales
              // child: Row(
              //   mainAxisAlignment: MainAxisAlignment.spaceBetween,
              //   children: [
              //     Text(
              //       controller.searchHistory.isNotEmpty
              //           ? 'Recent Searches'
              //           : 'No Search History',
              //       style: const TextStyle(
              //           fontSize: 16.0, fontWeight: FontWeight.bold),
              //     ),
              //     if (controller.searchHistory.isNotEmpty)
              //       TextButton.icon(
              //         onPressed: () => controller.clearAllHistory(),
              //         icon: const Icon(Icons.delete_sweep_rounded, size: 18),
              //         label: const Text('Clear All'),
              //       ),
              //   ],
              // ),
              // Gene - Dec, 25, 2026: wrap header in Obx so Clear All reacts to RxList history updates
              // child: Row(
              //   children: [
              //     Expanded(
              //       child: Text(
              //         controller.searchHistory.isNotEmpty
              //             ? 'Recent Searches'
              //             : 'No Search History',
              //         overflow: TextOverflow.ellipsis,
              //         style: const TextStyle(
              //             fontSize: 16.0, fontWeight: FontWeight.bold),
              //       ),
              //     ),
              //     if (controller.searchHistory.isNotEmpty) ...[
              //       const SizedBox(width: 8),
              //       TextButton.icon(
              //         onPressed: () => controller.clearAllHistory(),
              //         icon: const Icon(Icons.delete_sweep_rounded, size: 18),
              //         label: const Text('Clear All'),
              //       ),
              //     ],
              //   ],
              // ),
              child: Obx(
                () => Row(
                  children: [
                    Expanded(
                      child: Text(
                        controller.searchHistory.isNotEmpty
                            ? 'Recent Searches'
                            : 'No Search History',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16.0, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (controller.searchHistory.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () => controller.clearAllHistory(),
                        icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                        label: const Text('Clear All'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              child: Obx(() {
                if (controller.searchHistory.isEmpty) {
                  // Gene - Dec, 26, 2026: make empty search history scrollable so short screens at 1.6x text scale never clip
                  // return Center(
                  //   child: Column(
                  //     mainAxisAlignment: MainAxisAlignment.center,
                  //     children: [
                  //       Icon(Icons.manage_search,
                  //           size: 64, color: Colors.grey.shade400),
                  //       const SizedBox(height: 16),
                  //       Text(
                  //         'No search history',
                  //         style: TextStyle(
                  //           fontSize: 18,
                  //           color: Colors.grey.shade600,
                  //           fontWeight: FontWeight.w500,
                  //         ),
                  //       ),
                  //     ],
                  //   ),
                  // );
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.manage_search,
                              size: 56, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          // Gene - Dec, 26, 2026: darken empty history text and use w600 so Raleway keeps WCAG contrast on Windows CI
                          // Text(
                          //   'No search history',
                          //   textAlign: TextAlign.center,
                          //   style: TextStyle(
                          //     fontSize: 18,
                          //     color: Colors.grey.shade600,
                          //     fontWeight: FontWeight.w500,
                          //   ),
                          // ),
                          Text(
                            'No search history',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 18,
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.grey.shade300
                                  : Colors.grey.shade800,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: controller.searchHistory.length,
                  itemBuilder: (context, index) {
                    // Gene - Dec, 25, 2026: stop reversing already newest-first history, stop deleting inside itemBuilder during build, hide raw internal keys, and add delete tooltip
                    // final reversedIndex =
                    //     controller.searchHistory.length - 1 - index;
                    // final historyItem = controller.searchHistory[reversedIndex];
                    // final historyKey = historyItem['id'] as String;
                    // final historyQuery = historyItem['query'] as String;
                    //
                    // // Limit history to 25 items
                    // if (index > 25) {
                    //   controller.deleteHistoryItem(historyKey);
                    //   return const SizedBox.shrink();
                    // }
                    //
                    // return Card(
                    //   child: ListTile(
                    //     title: Text(historyQuery),
                    //     subtitle: Text(historyKey),
                    //     trailing: IconButton(
                    //       icon: const Icon(Icons.delete),
                    //       onPressed: () =>
                    //           controller.deleteHistoryItem(historyKey),
                    //     ),
                    //     onTap: () => controller.selectHistoryItem(historyQuery),
                    //   ),
                    // );
                    final historyItem = controller.searchHistory[index];
                    final historyKey = historyItem['id'].toString();
                    final historyQuery = historyItem['query'].toString();

                    return Card(
                      child: ListTile(
                        title: Text(historyQuery),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Remove search',
                          onPressed: () =>
                              controller.deleteHistoryItem(historyKey),
                        ),
                        onTap: () => controller.selectHistoryItem(historyQuery),
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        );
      },
    );
  }
}
