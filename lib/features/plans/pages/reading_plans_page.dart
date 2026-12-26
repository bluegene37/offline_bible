import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/reading_plan_service.dart';
// Gene - Dec, 26, 2026: import reading progress service for streak and Bible completion dashboard
import '../../../core/services/reading_progress_service.dart';
import '../../../core/utils/ui_utils.dart';

class ReadingPlansPage extends StatefulWidget {
  const ReadingPlansPage({super.key});

  @override
  State<ReadingPlansPage> createState() => _ReadingPlansPageState();
}

class _ReadingPlansPageState extends State<ReadingPlansPage> {
  ReadingPlan? _selectedPlan;

  @override
  Widget build(BuildContext context) {
    final appController = Get.find<AppController>();

    // The detail view is state rather than a route, so the system back button
    // would otherwise leave the app instead of returning to the plan list.
    // Gene - Dec, 26, 2026: paint opaque theme surface behind ReadingPlansPage so WCAG contrast checks see the real page background even standalone
    // return PopScope(
    //   canPop: _selectedPlan == null,
    //   onPopInvokedWithResult: (didPop, _) {
    //     if (!didPop && _selectedPlan != null) {
    //       setState(() => _selectedPlan = null);
    //     }
    //   },
    //   child: _selectedPlan == null
    //       ? _buildPlansList(appController)
    //       : _buildPlanDetail(_selectedPlan!, appController),
    // );
    return PopScope(
      canPop: _selectedPlan == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedPlan != null) {
          setState(() => _selectedPlan = null);
        }
      },
      child: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: _selectedPlan == null
            ? _buildPlansList(appController)
            : _buildPlanDetail(_selectedPlan!, appController),
      ),
    );
  }

  Widget _buildPlansList(AppController appController) {
    final isDarkMode = appController.themeMode.value;
    final primaryColor = appController.activeThemeColor;
    // Gene - Dec, 26, 2026: include reading streak dashboard, custom plans, and plan creator
    final progress = ReadingProgressService.snapshot();
    final plans = ReadingPlanService.allPlans;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Icon(Icons.calendar_month_rounded, color: primaryColor, size: 28),
            const SizedBox(width: 10),
            // Gene - Dec, 25, 2026: wrap title in Expanded so large Dynamic Type scales do not overflow
            const Expanded(
              child: Text(
                'Bible Reading Plans',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              icon: Icon(Icons.add_circle_outline_rounded, color: primaryColor),
              tooltip: 'Create custom reading plan',
              onPressed: () => _showCreatePlanDialog(context, appController),
            ),
          ],
        ),
        const SizedBox(height: 6),
        // Gene - Dec, 26, 2026: use shade800 and w600 so small Raleway text stays above WCAG AA on Linux and Windows CI
        // Text(
        //   'Daily scripture journeys to deepen your faith and build consistent reading habits.',
        //   style: TextStyle(
        //     fontSize: 14,
        //     color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade700,
        //   ),
        // ),
        Text(
          'Daily scripture journeys to deepen your faith and build consistent reading habits.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isDarkMode ? Colors.grey.shade300 : Colors.grey.shade800,
          ),
        ),
        const SizedBox(height: 16),
        _buildReadingJourneyCard(progress, primaryColor, isDarkMode),
        const SizedBox(height: 18),
        ...plans.map((plan) {
          final progress = plan.progressPercentage;
          final completedDaysCount = plan.getCompletedDays().length;

          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                setState(() {
                  _selectedPlan = plan;
                });
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Gene - Dec, 25, 2026: use Wrap on category badge and progress count so narrow/scaled layouts never collide
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: primaryColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  plan.category.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: primaryColor,
                                  ),
                                ),
                              ),
                              Text(
                                '$completedDaysCount / ${plan.totalDays} Days',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (plan.isCustom)
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20),
                            tooltip: 'Delete custom plan',
                            onPressed: () {
                              UiUtils.showConfirmationDialog(
                                title: 'Delete Plan?',
                                content:
                                    'Remove "${plan.title}" and its progress?',
                                onConfirm: () async {
                                  await ReadingPlanService.deleteCustomPlan(
                                      plan.id);
                                  if (mounted) setState(() {});
                                },
                              );
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      plan.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Gene - Dec, 26, 2026: darken plan descriptions and bump weight for Linux and Windows WCAG contrast
                    // Text(
                    //   plan.description,
                    //   style: TextStyle(
                    //     fontSize: 13,
                    //     color: isDarkMode
                    //         ? Colors.grey.shade400
                    //         : Colors.grey.shade700,
                    //   ),
                    // ),
                    Text(
                      plan.description,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDarkMode
                            ? Colors.grey.shade300
                            : Colors.grey.shade800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    LinearProgressIndicator(
                      value: progress,
                      backgroundColor: primaryColor.withValues(alpha: 0.15),
                      color: primaryColor,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildReadingJourneyCard(
    ReadingProgressSnapshot progress,
    Color primaryColor,
    bool isDarkMode,
  ) {
    final pct = (progress.overallProgress * 100).toStringAsFixed(1);
    // Gene - Dec, 26, 2026: darken muted journey labels to pass WCAG AA on Linux and Windows CI
    // final muted = isDarkMode ? Colors.grey.shade400 : Colors.grey.shade700;
    final muted = isDarkMode ? Colors.grey.shade300 : Colors.grey.shade800;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.local_fire_department_rounded,
                        color: primaryColor, size: 22),
                    const SizedBox(width: 6),
                    Text(
                      '${progress.currentStreak} day streak',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Text(
                  'Best: ${progress.longestStreak}d',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Bible Read: ${progress.totalChaptersRead} / ${ReadingProgressService.totalBibleChapters} chapters ($pct%)',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: progress.overallProgress,
              backgroundColor: primaryColor.withValues(alpha: 0.14),
              color: primaryColor,
              minHeight: 7,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 8),
            // Gene - Dec, 26, 2026: use w600 on 11.5-12px muted labels so Raleway strokes do not wash out on Linux/Windows CI
            // Wrap(
            //   spacing: 14,
            //   runSpacing: 4,
            //   children: [
            //     Text(
            //       'OT: ${progress.oldTestamentRead}/${ReadingProgressService.oldTestamentChapters}',
            //       style: TextStyle(fontSize: 12, color: muted),
            //     ),
            //     Text(
            //       'NT: ${progress.newTestamentRead}/${ReadingProgressService.newTestamentChapters}',
            //       style: TextStyle(fontSize: 12, color: muted),
            //     ),
            //   ],
            // ),
            // const SizedBox(height: 12),
            // Text(
            //   'Last 14 days',
            //   style: TextStyle(fontSize: 11.5, color: muted),
            // ),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                Text(
                  'OT: ${progress.oldTestamentRead}/${ReadingProgressService.oldTestamentChapters}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
                Text(
                  'NT: ${progress.newTestamentRead}/${ReadingProgressService.newTestamentChapters}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Last 14 days',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: progress.recentDays.map((day) {
                return Tooltip(
                  message:
                      '${ReadingProgressService.dateKey(day.date)}: ${day.active ? 'Read' : 'No activity'}',
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: day.active
                          ? primaryColor
                          : (isDarkMode ? Colors.white12 : Colors.black12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreatePlanDialog(
    BuildContext context,
    AppController appController,
  ) async {
    String selectedBook = ReadingProgressService.canonicalBooks.first;
    int chaptersPerDay = 1;
    final titleController = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final totalCh =
              ReadingProgressService.canonicalBookChapters[selectedBook] ?? 1;
          final estimatedDays = (totalCh / chaptersPerDay).ceil();

          return AlertDialog(
            title: const Text('New Reading Plan'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedBook,
                    decoration: const InputDecoration(
                      labelText: 'Book',
                      border: OutlineInputBorder(),
                    ),
                    items: ReadingProgressService.canonicalBooks
                        .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                        .toList(growable: false),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedBook = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                      'Chapters per day: $chaptersPerDay ($estimatedDays days)'),
                  Slider(
                    value: chaptersPerDay.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    label: '$chaptersPerDay',
                    onChanged: (v) =>
                        setDialogState(() => chaptersPerDay = v.round()),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: titleController,
                    decoration: InputDecoration(
                      labelText: 'Plan name (optional)',
                      hintText: '$selectedBook in $estimatedDays Days',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Create'),
              ),
            ],
          );
        },
      ),
    );

    if (created == true) {
      await ReadingPlanService.createCustomBookPlan(
        book: selectedBook,
        chaptersPerDay: chaptersPerDay,
        title: titleController.text,
      );
      if (mounted) setState(() {});
    }
    titleController.dispose();
  }

  Widget _buildPlanDetail(ReadingPlan plan, AppController appController) {
    final primaryColor = appController.activeThemeColor;

    // No Scaffold or AppBar here: HomePage already provides both, and nesting
    // a second pair rendered two stacked app bars.
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back to plans',
                onPressed: () => setState(() => _selectedPlan = null),
              ),
              Expanded(
                child: Text(
                  plan.title,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: plan.days.length,
            itemBuilder: (context, index) {
              final day = plan.days[index];
              final isCompleted = plan.isDayCompleted(day.day);

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isCompleted
                        ? Colors.green.withValues(alpha: 0.2)
                        : primaryColor.withValues(alpha: 0.1),
                    child: isCompleted
                        ? const Icon(Icons.check_circle, color: Colors.green)
                        : Text(
                            'D${day.day}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                              fontSize: 13,
                            ),
                          ),
                  ),
                  title: Text(
                    day.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      decoration:
                          isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  subtitle: Text('${day.book} ${day.chapter}'),
                  // Gene - Dec, 25, 2026: add checkbox tooltip, semantics checked state, and mounted check after await
                  // trailing: IconButton(
                  //   icon: Icon(
                  //     isCompleted
                  //         ? Icons.check_box_rounded
                  //         : Icons.check_box_outline_blank_rounded,
                  //     color: isCompleted ? Colors.green : Colors.grey,
                  //   ),
                  //   onPressed: () async {
                  //     await plan.toggleDayCompletion(day.day);
                  //     setState(() {});
                  //   },
                  // ),
                  trailing: Semantics(
                    checked: isCompleted,
                    child: IconButton(
                      tooltip: isCompleted
                          ? 'Mark day ${day.day} incomplete'
                          : 'Mark day ${day.day} complete',
                      icon: Icon(
                        isCompleted
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        color: isCompleted ? Colors.green : Colors.grey,
                      ),
                      onPressed: () async {
                        await plan.toggleDayCompletion(day.day);
                        if (!mounted) return;
                        setState(() {});
                      },
                    ),
                  ),
                  onTap: () {
                    // Gene - Dec, 26, 2026: carry active plan day into reader so user can mark day done inline
                    appController.setActivePlanDay(
                      planId: plan.id,
                      planTitle: plan.title,
                      dayNumber: day.day,
                      book: day.book,
                      chapter: day.chapter,
                    );
                    appController.updateBookSelection(day.book, day.chapter);
                    appController.navigateToPage(AppConstants.biblePageIndex);
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
