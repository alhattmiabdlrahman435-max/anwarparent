import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/app_drawer.dart';
import '../../../../core/widgets/app_sliver_header.dart';
import '../../../../core/providers/children_provider.dart';
import '../../../../core/providers/grades_provider.dart';
import '../../../../core/models/grade.dart';
import '../../../../core/models/student.dart';
import '../../../../core/extensions/localization_extension.dart';
import '../../services/grades_pdf_service.dart';

class GradesScreen extends ConsumerStatefulWidget {
  final int? initialTerm;
  final int? initialMonth;
  final bool hasInitialMonth;
  final int? initialViewMode;
  final String? initialMonthlyFormat;

  const GradesScreen({
    super.key,
    this.initialTerm,
    this.initialMonth,
    this.hasInitialMonth = false,
    this.initialViewMode,
    this.initialMonthlyFormat,
  });

  @override
  ConsumerState<GradesScreen> createState() => _GradesScreenState();
}

class _GradesScreenState extends ConsumerState<GradesScreen> {
  int _selectedTerm = 1;
  int _viewMode = 0; // 0: تفصيل المواد, 1: إشعار النتيجة
  int?
  _selectedReportMonth; // null = الفصل كامل (منتصف/نهاية العام), 1 = الشهر الأول, 2 = الشهر الثاني, 3 = الشهر الثالث
  String _monthlyFormat = 'bilingual_2up'; // 'bilingual_2up' | 'detailed' | 'compact'
  bool _isGeneratingPdf = false;

  Future<void> _exportPdfReport({
    required Student student,
    required List<SubjectGrade> subjects,
    bool isShareOnly = false,
  }) async {
    if (_isGeneratingPdf) return;
    setState(() => _isGeneratingPdf = true);

    try {
      if (isShareOnly) {
        await GradesPdfService.sharePdfFile(
          student: student,
          subjects: subjects,
          selectedTerm: _selectedTerm,
          selectedMonth: _selectedReportMonth,
        );
      } else {
        await GradesPdfService.printOrSharePdf(
          student: student,
          subjects: subjects,
          selectedTerm: _selectedTerm,
          selectedMonth: _selectedReportMonth,
        );
      }
    } catch (e) {
      if (mounted) {
        final isPluginMissing = e.toString().contains('MissingPluginException');
        final errorMsg = isPluginMissing
            ? 'يتطلب تفعيل مكتبة الـ PDF إيقاف تشغيل التطبيق بالكامل ثم إعادة بنائه وتشغيله مجدداً (flutter run).'
            : 'حدث خطأ أثناء تصدير ملف الـ PDF: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGeneratingPdf = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialTerm == 1 || widget.initialTerm == 2) {
      _selectedTerm = widget.initialTerm!;
    }
    if (widget.hasInitialMonth) {
      _selectedReportMonth = widget.initialMonth;
    }
    if (widget.initialViewMode == 0 || widget.initialViewMode == 1) {
      _viewMode = widget.initialViewMode!;
    }
    if (widget.initialMonthlyFormat != null &&
        ['bilingual_2up', 'detailed', 'compact'].contains(widget.initialMonthlyFormat)) {
      _monthlyFormat = widget.initialMonthlyFormat!;
    }
    Future.microtask(() {
      if (mounted) {
        ref.read(gradesProvider.notifier).refresh();
      }
    });
  }

  IconData _getIconData(String iconName) {
    switch (iconName) {
      case 'function':
        return CupertinoIcons.function;
      case 'lab_flask':
        return CupertinoIcons.lab_flask;
      case 'book':
        return CupertinoIcons.book;
      default:
        return CupertinoIcons.doc_text;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    final currentChild = ref.watch(currentChildProvider);
    final grades = ref.watch(gradesProvider);
    List<SubjectGrade> subjects = [];
    if (currentChild != null) {
      subjects = grades.where((g) => g.studentId == currentChild.id).toList();
    }

    final gradesStatus = ref.watch(gradesStatusProvider);
    final isFromCache = gradesStatus['isFromCache'] == true;
    final lastUpdated = gradesStatus['lastUpdated'] as DateTime?;

    return Scaffold(
      backgroundColor: bgColor,
      drawer: const AppDrawer(),
      body: RefreshIndicator(
        onRefresh: () => ref.read(gradesProvider.notifier).refresh(),
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            AppSliverHeader(
              title: context.loc.gradesAndAnalytics,
              showChildSwitcher: true,
            ),

            // Cache status banner
            if (isFromCache)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF332A00)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF785E00)
                            : const Color(0xFFFDE68A),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          CupertinoIcons.cloud_download,
                          size: 18,
                          color: Color(0xFFD97706),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            lastUpdated != null
                                ? 'عرض مؤقت من الذاكرة المحلية (${lastUpdated.hour.toString().padLeft(2, '0')}:${lastUpdated.minute.toString().padLeft(2, '0')}) - جارٍ الاتصال بالسيرفر...'
                                : 'عرض مؤقت من الذاكرة المحلية - جارٍ الاتصال بالسيرفر...',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? const Color(0xFFFDE68A)
                                  : const Color(0xFF92400E),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Term Selector
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: isDark
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                  ),
                  child: Row(
                    children: [
                      _buildTermTab(1, context.loc.firstSemester, isDark),
                      _buildTermTab(2, context.loc.secondSemester, isDark),
                    ],
                  ),
                ),
              ),
            ),

            // View Mode Selector (Shown when grades exist)
            if (currentChild != null && subjects.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF334155)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _viewMode = 0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _viewMode == 0
                                    ? const Color(0xFF062A5A)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    CupertinoIcons.list_bullet,
                                    size: 16,
                                    color: _viewMode == 0
                                        ? Colors.white
                                        : (isDark
                                              ? Colors.white54
                                              : Colors.grey[600]),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'تفصيل المواد 📊',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: _viewMode == 0
                                          ? FontWeight.bold
                                          : FontWeight.w600,
                                      color: _viewMode == 0
                                          ? Colors.white
                                          : (isDark
                                                ? Colors.white54
                                                : Colors.grey[600]),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _viewMode = 1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _viewMode == 1
                                    ? const Color(0xFF062A5A)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    CupertinoIcons.doc_plaintext,
                                    size: 16,
                                    color: _viewMode == 1
                                        ? Colors.white
                                        : (isDark
                                              ? Colors.white54
                                              : Colors.grey[600]),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'إشعار النتيجة 📜',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: _viewMode == 1
                                          ? FontWeight.bold
                                          : FontWeight.w600,
                                      color: _viewMode == 1
                                          ? Colors.white
                                          : (isDark
                                                ? Colors.white54
                                                : Colors.grey[600]),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Content Area
            if (currentChild == null)
              SliverFillRemaining(
                child: Center(child: Text(context.loc.pleaseSelectStudent)),
              )
            else if (subjects.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        CupertinoIcons.doc_chart,
                        size: 64,
                        color: isDark ? Colors.white38 : Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        context.loc.noGradesYet,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_viewMode == 1)
              SliverToBoxAdapter(
                child: _buildMidtermReportCard(
                  student: currentChild,
                  subjects: subjects,
                  isDark: isDark,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    return _buildExpandableSubjectCard(
                      subject: subjects[index],
                      isDark: isDark,
                    );
                  }, childCount: subjects.length),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }

  Widget _buildTermTab(int term, String label, bool isDark) {
    final isSelected = _selectedTerm == term;
    final primaryColor = const Color(0xFF062A5A);

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedTerm = term;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : (isDark ? Colors.white54 : Colors.grey[600]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExpandableSubjectCard({
    required SubjectGrade subject,
    required bool isDark,
  }) {
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subTextColor = isDark ? Colors.white70 : const Color(0xFF64748B);

    final termData = _selectedTerm == 1 ? subject.term1 : subject.term2;
    final bool isMinisterial = _isMinisterialGrade(ref.read(currentChildProvider)?.grade ?? '');
    final int finalMax = isMinisterial ? 80 : 30;
    final int termMax = isMinisterial ? 100 : 50;

    final double pctValue = termMax > 0 ? (termData.total / termMax) * 100 : 0;
    final percentage = pctValue
        .toStringAsFixed(1)
        .replaceAll('.0', '');

    final bool isHigh = pctValue >= 80; // 80% and above
    final gradeColor = isHigh
        ? (isDark ? Colors.greenAccent : Colors.green)
        : (isDark ? Colors.orangeAccent : Colors.orange);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          iconColor: isDark ? Colors.white : const Color(0xFF062A5A),
          collapsedIconColor: isDark ? Colors.white70 : Colors.grey[400],
          tilePadding: const EdgeInsets.all(16),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.1)
                      : const Color(0xFF062A5A).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  _getIconData(subject.iconName),
                  color: isDark ? Colors.white : const Color(0xFF062A5A),
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  subject.subjectName,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: (subject.isDescriptive ? const Color(0xFF062A5A) : gradeColor).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  subject.isDescriptive
                      ? (termData.descriptiveGrade ?? 'لم يُرصد')
                      : '$percentage%',
                  style: TextStyle(
                    fontSize: subject.isDescriptive ? 14 : 16,
                    fontWeight: FontWeight.w800,
                    color: subject.isDescriptive ? const Color(0xFF062A5A) : gradeColor,
                  ),
                ),
              ),
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                children: [
                  if (!subject.isDescriptive) ...[
                    const Divider(height: 1),
                    const SizedBox(height: 16),

                    // Months
                    _buildMonthRow(
                      termData.month1,
                      isDark,
                      textColor,
                      subTextColor,
                    ),
                    const SizedBox(height: 12),
                    _buildMonthRow(
                      termData.month2,
                      isDark,
                      textColor,
                      subTextColor,
                    ),
                    const SizedBox(height: 12),
                    _buildMonthRow(
                      termData.month3,
                      isDark,
                      textColor,
                      subTextColor,
                    ),

                    const SizedBox(height: 16),
                  ],
                  const Divider(height: 1),
                  const SizedBox(height: 16),

                  // Outcomes and Exams (Descriptive vs Basic)
                  if (subject.isDescriptive) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : const Color(0xFF062A5A).withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'التقدير الوصفي للفصل',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF062A5A),
                            ),
                          ),
                          Text(
                            termData.descriptiveGrade ?? 'لم يُرصد',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: termData.descriptiveGrade != null
                                  ? (isDark ? Colors.greenAccent : const Color(0xFF059669))
                                  : subTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    _buildSummaryRow(
                      context.loc.finalResultNote,
                      termData.outcome.toStringAsFixed(2),
                      '20',
                      textColor,
                      subTextColor,
                    ),
                    const SizedBox(height: 12),
                    _buildSummaryRow(
                      context.loc.midTermFinalExam,
                      termData.termExam == null
                          ? 'لم يُرصد'
                          : termData.termExam!
                                .toStringAsFixed(1)
                                .replaceAll('.0', ''),
                      '$finalMax',
                      textColor,
                      subTextColor,
                    ),
                    const SizedBox(height: 16),

                    // Total Term (Basic subjects only)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : const Color(0xFF062A5A).withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.loc.totalTermGrades,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF062A5A),
                            ),
                          ),
                          Text(
                            termData.termExam == null
                                ? 'غير مكتملة الرصد'
                                : '${termData.total.toStringAsFixed(1).replaceAll('.0', '')} / $termMax',
                            textDirection: termData.termExam == null
                                ? TextDirection.rtl
                                : TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF062A5A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),

                  // Total Year (Term 1 + Term 2)
                  if (!subject.isDescriptive &&
                      subject.term1.isFinalRecorded &&
                      subject.term2.isFinalRecorded &&
                      subject.term1.total > 0 &&
                      subject.term2.total > 0)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: gradeColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: gradeColor.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              context.loc.totalYearlyGrades,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: gradeColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${subject.yearlyTotal.toStringAsFixed(1).replaceAll('.0', '')} / 100',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: gradeColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthRow(
    MonthlyGrade month,
    bool isDark,
    Color textColor,
    Color subTextColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.02)
            : Colors.grey.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  month.monthName,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${month.total.toStringAsFixed(0)} / 100',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF062A5A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildGradeDetailItem(
                  context.loc.homework,
                  month.homework,
                  15,
                  subTextColor,
                ),
                const SizedBox(width: 8),
                _buildGradeDetailItem(
                  context.loc.attendanceBehavior,
                  month.attendance,
                  15,
                  subTextColor,
                ),
                const SizedBox(width: 8),
                _buildGradeDetailItem(
                  context.loc.behavior,
                  month.behavior,
                  10,
                  subTextColor,
                ),
                const SizedBox(width: 8),
                _buildGradeDetailItem(
                  context.loc.oral,
                  month.oral,
                  10,
                  subTextColor,
                ),
                const SizedBox(width: 8),
                _buildGradeDetailItem(
                  context.loc.written,
                  month.written,
                  50,
                  subTextColor,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGradeDetailItem(
    String label,
    double grade,
    int maxGrade,
    Color color,
  ) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${grade.toStringAsFixed(0)}/$maxGrade',
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: color.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryRow(
    String label,
    String grade,
    String maxGrade,
    Color textColor,
    Color subTextColor,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: subTextColor,
            ),
          ),
        ),
        Text(
          '$grade / $maxGrade',
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      ],
    );
  }

  Widget _buildMidtermReportCard({
    required Student student,
    required List<SubjectGrade> subjects,
    required bool isDark,
  }) {
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subTextColor = isDark ? Colors.white70 : const Color(0xFF64748B);
    final primaryColor = const Color(0xFF062A5A);
    final borderColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);

    final bool isMonthly = _selectedReportMonth != null;
    final int? monthNum = _selectedReportMonth;

    // Calculate totals for selected Term or Month (basic subjects only, respecting visibility)
    double totalObtained = 0.0;
    bool hasIncompleteBasic = false;
    final visibleCertSubjects = subjects
        .where((s) => !(s.isInternal && !s.showInParent))
        .where((s) => isMonthly ? s.showInGradeSheet : s.showInCertificate)
        .toList();
    final numericSubjects = visibleCertSubjects.where((s) => s.countsInOfficialTotal).toList();
    final int subjectCount = numericSubjects.length;

    for (final s in numericSubjects) {
      final termData = _selectedTerm == 1 ? s.term1 : s.term2;
      if (isMonthly) {
        final mData = monthNum == 1
            ? termData.month1
            : monthNum == 2
            ? termData.month2
            : termData.month3;
        totalObtained += mData.total;
      } else {
        if (termData.termExam == null) {
          hasIncompleteBasic = true;
          continue;
        }
        totalObtained += termData.total;
      }
    }

    final bool isMinisterial = _isMinisterialGrade(student.grade);
    final double termMax = isMinisterial ? 100.0 : 50.0;
    final double maxTotal = isMonthly
        ? (subjectCount * 100.0)
        : (subjectCount * termMax);
    final double overallPercentage = (!hasIncompleteBasic && maxTotal > 0)
        ? (totalObtained / maxTotal) * 100
        : 0.0;

    final String reportTitle = isMonthly
        ? (monthNum == 1
              ? 'إشعار درجات الشهر الأول - الفصل الدراسي $_selectedTerm'
              : monthNum == 2
              ? 'إشعار درجات الشهر الثاني - الفصل الدراسي $_selectedTerm'
              : 'إشعار درجات الشهر الثالث - الفصل الدراسي $_selectedTerm')
        : (_selectedTerm == 1
              ? 'إشعار نتيجة منتصف العام - الفصل الدراسي الأول'
              : 'إشعار نتيجة نهاية العام - الفصل الدراسي الثاني');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: primaryColor.withValues(alpha: 0.2),
          width: 1.5,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: School Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark
                  ? primaryColor.withValues(alpha: 0.3)
                  : primaryColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        'assets/icons/app_icon.jpeg',
                        width: 28,
                        height: 28,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'رياض ومدارس أنوار العلى الدولية النموذجية',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : primaryColor,
                        ),
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    reportTitle,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Report Scope Filter Chips (منتصف العام vs الأشهر 1، 2، 3)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.grey.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                _buildReportScopeChip(
                  label: 'إشعار الفصل',
                  monthValue: null,
                  isDark: isDark,
                ),
                _buildReportScopeChip(
                  label: 'الشهر 1',
                  monthValue: 1,
                  isDark: isDark,
                ),
                _buildReportScopeChip(
                  label: 'الشهر 2',
                  monthValue: 2,
                  isDark: isDark,
                ),
                _buildReportScopeChip(
                  label: 'الشهر 3',
                  monthValue: 3,
                  isDark: isDark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Monthly Report Type Selector (الأنواع الثلاثة للكشف الشهري)
          if (isMonthly) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E3A8A).withValues(alpha: 0.35)
                    : const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.45),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _monthlyFormat,
                  isExpanded: true,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Color(0xFF1D4ED8),
                    size: 24,
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF1E3A8A),
                    fontFamily: 'GoogleSans',
                  ),
                  dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                  items: const [
                    DropdownMenuItem(
                      value: 'bilingual_2up',
                      child: Text('📋 نوع التقرير: قالب الكشف الشهري المعتمد'),
                    ),
                    DropdownMenuItem(
                      value: 'detailed',
                      child: Text('📊 نوع التقرير: الكشف الشهري المفصّل (9 أعمدة)'),
                    ),
                    DropdownMenuItem(
                      value: 'compact',
                      child: Text('📑 نوع التقرير: الكشف الشهري المختصر (4 أعمدة)'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _monthlyFormat = val);
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Action Button: Single prominent primary download PDF button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isGeneratingPdf
                  ? null
                  : () => _exportPdfReport(
                      student: student,
                      subjects: subjects,
                      isShareOnly: false,
                    ),
              icon: _isGeneratingPdf
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(CupertinoIcons.arrow_down_doc_fill, size: 18),
              label: Text(
                _isGeneratingPdf
                    ? 'جارٍ تجهيز ملف PDF...'
                    : (isMonthly
                          ? 'تحميل إشعار درجات الشهر ($monthNum) PDF'
                          : (_selectedTerm == 1
                                ? 'تحميل إشعار نتيجة (الفصل الدراسي الأول) PDF'
                                : 'تحميل إشعار نتيجة (الفصل الدراسي الثاني) PDF')),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Student Info Block
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.03)
                  : Colors.grey.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'اسم الطالب:',
                        style: TextStyle(
                          fontSize: 11,
                          color: subTextColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        student.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 32, color: borderColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'الصف / المرحلة:',
                        style: TextStyle(
                          fontSize: 11,
                          color: subTextColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        student.grade.isNotEmpty ? student.grade : 'غير محدد',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Dynamic Grades Table (Monthly Breakdown vs Term Summary)
          isMonthly
              ? _buildMonthlyGradesTable(
                  subjects: subjects,
                  monthNum: monthNum!,
                  isDark: isDark,
                  primaryColor: primaryColor,
                  borderColor: borderColor,
                  textColor: textColor,
                )
              : _buildTermGradesTable(
                  subjects: subjects,
                  isDark: isDark,
                  primaryColor: primaryColor,
                  borderColor: borderColor,
                  textColor: textColor,
                ),

          const SizedBox(height: 16),

          // Total Summary Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                    : [const Color(0xFF062A5A), const Color(0xFF0B4386)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMonthly
                          ? 'المجموع العام للشهر ($monthNum)'
                          : (_selectedTerm == 1
                                ? 'المجموع العام لمنتصف العام'
                                : 'المجموع العام لنهاية العام'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasIncompleteBasic
                          ? 'غير مكتملة الرصد'
                          : '${totalObtained.toStringAsFixed(1).replaceAll('.0', '')} / ${maxTotal.toStringAsFixed(0)}',
                      textDirection: hasIncompleteBasic ? TextDirection.rtl : TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'النسبة المئوية',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasIncompleteBasic ? '—' : '${overallPercentage.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Divider(color: borderColor),
          const SizedBox(height: 12),

          // Official Footer Signatures
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildSignatureItem('مربي الفصل', subTextColor),
              _buildSignatureItem('المرشد الطلابي', subTextColor),
              _buildSignatureItem('مدير المدرسة / الختم', subTextColor),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReportScopeChip({
    required String label,
    required int? monthValue,
    required bool isDark,
  }) {
    final isSelected = _selectedReportMonth == monthValue;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedReportMonth = monthValue;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF062A5A) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF062A5A).withValues(alpha: 0.25),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTermGradesTable({
    required List<SubjectGrade> subjects,
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color textColor,
  }) {
    final visibleSubjects = subjects.where((s) => s.showInCertificate).toList();
    final basicSubjects = visibleSubjects.where((s) => !s.isDescriptive).toList();
    final descriptiveSubjects = visibleSubjects.where((s) => s.isDescriptive).toList();
    final orderedSubjects = [...basicSubjects, ...descriptiveSubjects];
    final bool isMinisterial = _isMinisterialGrade(ref.read(currentChildProvider)?.grade ?? '');
    final int finalMax = isMinisterial ? 80 : 30;
    final int termMax = isMinisterial ? 100 : 50;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: primaryColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
            ),
          ),
          child: Row(
            children: [
              const Expanded(
                flex: 3,
                child: Text(
                  'المادة',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const Expanded(
                flex: 2,
                child: Text(
                  'المحصلة (20)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'النهائي ($finalMax)',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'المجموع ($termMax)',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const Expanded(
                flex: 2,
                child: Text(
                  'التقدير',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: borderColor),
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(12),
              bottomRight: Radius.circular(12),
            ),
          ),
          child: Column(
            children: orderedSubjects.asMap().entries.map((entry) {
              final idx = entry.key;
              final sub = entry.value;
              final termData = _selectedTerm == 1 ? sub.term1 : sub.term2;
              final isEven = idx % 2 == 0;
              final rowBg = sub.isDescriptive
                  ? (isDark
                        ? Colors.white.withValues(alpha: 0.04)
                        : const Color(0xFFF8FAFC))
                  : (isEven
                        ? (isDark
                              ? Colors.white.withValues(alpha: 0.02)
                              : Colors.grey.withValues(alpha: 0.03))
                        : Colors.transparent);

              if (sub.isDescriptive) {
                final descText = (termData.descriptiveGrade ?? '').trim();
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: rowBg,
                    border: idx < orderedSubjects.length - 1
                        ? Border(
                            bottom: BorderSide(
                              color: borderColor.withValues(alpha: 0.5),
                            ),
                          )
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          sub.subjectName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(
                                color: borderColor.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                          child: Text(
                            descText.isNotEmpty ? descText : 'لم يُرصد',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: descText.isNotEmpty
                                  ? (isDark ? Colors.greenAccent : const Color(0xFF059669))
                                  : (isDark ? Colors.white54 : Colors.grey.shade600),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              final bool isIncomplete = termData.termExam == null;
              final appreciation = isIncomplete
                  ? 'غير مكتملة الرصد'
                  : _getGradeAppreciation(termData.total, termMax: termMax.toDouble());
              final appreciationColor = isIncomplete
                  ? Colors.orange
                  : _getGradeAppreciationColor(termData.total, isDark, termMax: termMax.toDouble());

              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: rowBg,
                  border: idx < orderedSubjects.length - 1
                      ? Border(
                          bottom: BorderSide(
                            color: borderColor.withValues(alpha: 0.5),
                          ),
                        )
                      : null,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        sub.subjectName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        termData.outcome
                            .toStringAsFixed(1)
                            .replaceAll('.0', ''),
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        termData.termExam == null
                            ? 'لم يُرصد'
                            : termData.termExam!
                                  .toStringAsFixed(1)
                                  .replaceAll('.0', ''),
                        textAlign: TextAlign.center,
                        textDirection: termData.termExam == null
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isIncomplete ? Colors.orange : textColor,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        isIncomplete
                            ? '—'
                            : termData.total
                                  .toStringAsFixed(1)
                                  .replaceAll('.0', ''),
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: primaryColor,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        appreciation,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: appreciationColor,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlyGradesTable({
    required List<SubjectGrade> subjects,
    required int monthNum,
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color textColor,
  }) {
    final visibleMonthly = subjects.where((s) => s.showInGradeSheet).toList();
    final basicMonthly = visibleMonthly.where((s) => !s.isDescriptive).toList();
    final descMonthly = visibleMonthly.where((s) => s.isDescriptive).toList();
    final orderedMonthly = [...basicMonthly, ...descMonthly];
    String fmtCell(double val) => val.toStringAsFixed(1).replaceAll('.0', '');

    if (_monthlyFormat == 'compact') {
      // الكشف الشهري المختصر (4 أعمدة: المادة | المجموع (100) | المحصلة (20) | التقدير)
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: primaryColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: const Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    'المادة',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'المجموع (100)',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'المحصلة (20)',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'التقدير',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: borderColor),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
            ),
            child: Column(
              children: orderedMonthly.asMap().entries.map((entry) {
                final idx = entry.key;
                final sub = entry.value;
                final termData = _selectedTerm == 1 ? sub.term1 : sub.term2;
                final isEven = idx % 2 == 0;

                if (sub.isDescriptive) {
                  final descText = (termData.descriptiveGrade ?? '').trim();
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC),
                      border: idx < orderedMonthly.length - 1
                          ? Border(bottom: BorderSide(color: borderColor.withValues(alpha: 0.5)))
                          : null,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: Text(
                            sub.subjectName,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: textColor),
                          ),
                        ),
                        Expanded(
                          flex: 6,
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              border: Border(right: BorderSide(color: borderColor.withValues(alpha: 0.7))),
                            ),
                            child: Text(
                              descText.isNotEmpty ? descText : 'لم يُرصد',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: descText.isNotEmpty
                                    ? (isDark ? Colors.greenAccent : const Color(0xFF059669))
                                    : (isDark ? Colors.white54 : Colors.grey.shade600),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final mData = monthNum == 1
                    ? termData.month1
                    : monthNum == 2
                    ? termData.month2
                    : termData.month3;
                final cw20 = (mData.total / 5.0);
                final appreciation = _getGradeAppreciation(mData.total / 2.0);
                final appreciationColor = _getGradeAppreciationColor(mData.total / 2.0, isDark);

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  decoration: BoxDecoration(
                    color: isEven
                        ? (isDark ? Colors.white.withValues(alpha: 0.02) : Colors.grey.withValues(alpha: 0.03))
                        : Colors.transparent,
                    border: idx < orderedMonthly.length - 1
                        ? Border(bottom: BorderSide(color: borderColor.withValues(alpha: 0.5)))
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: Text(
                          sub.subjectName,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          fmtCell(mData.total),
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: primaryColor),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          fmtCell(cw20),
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          appreciation,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: appreciationColor),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      );
    }

    final bool isDetailed9Col = _monthlyFormat == 'detailed';
    final double tableWidth = isDetailed9Col ? 580 : 465;
    final double mergedDescWidth = isDetailed9Col ? 485 : 370;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: tableWidth),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: isDetailed9Col ? primaryColor : const Color(0xFF475569),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 95,
                    child: Text(
                      isDetailed9Col ? 'المادة' : 'المادة\nSubject',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 60,
                    child: Text(
                      isDetailed9Col ? 'واجب (15)' : 'الواجب\nH.W 15',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 65,
                    child: Text(
                      isDetailed9Col ? 'مواظبة (15)' : 'المواظبة\nAttu 15',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 60,
                    child: Text(
                      isDetailed9Col ? 'سلوك (10)' : 'السلوك\nConduct 10',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 60,
                    child: Text(
                      isDetailed9Col ? 'شفهي (10)' : 'الشفهي\nOral 10',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 65,
                    child: Text(
                      isDetailed9Col ? 'تحريري (50)' : 'التحريري\nWritten 50',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 60,
                    child: Text(
                      isDetailed9Col ? 'المجموع' : 'المجموع\nTotal 100',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (isDetailed9Col) ...[
                    const SizedBox(
                      width: 60,
                      child: Text(
                        'المحصلة (20)',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 55,
                      child: Text(
                        'التقدير',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: borderColor),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
              ),
              child: Builder(
                builder: (context) {
                  return Column(
                    children: orderedMonthly.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final sub = entry.value;
                      final termData = _selectedTerm == 1 ? sub.term1 : sub.term2;
                      final isEven = idx % 2 == 0;

                      if (sub.isDescriptive) {
                        final descText = (termData.descriptiveGrade ?? '').trim();
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.04)
                                : const Color(0xFFF8FAFC),
                            border: idx < orderedMonthly.length - 1
                                ? Border(
                                    bottom: BorderSide(
                                      color: borderColor.withValues(alpha: 0.5),
                                    ),
                                  )
                                : null,
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 95,
                                child: Text(
                                  sub.subjectName,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Container(
                                width: mergedDescWidth,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  border: Border(
                                    right: BorderSide(
                                      color: borderColor.withValues(alpha: 0.7),
                                    ),
                                  ),
                                ),
                                child: Text(
                                  descText.isNotEmpty ? descText : 'لم يُرصد',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: descText.isNotEmpty
                                        ? (isDark ? Colors.greenAccent : const Color(0xFF059669))
                                        : (isDark ? Colors.white54 : Colors.grey.shade600),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      final mData = monthNum == 1
                          ? termData.month1
                          : monthNum == 2
                          ? termData.month2
                          : termData.month3;
                      final rowBg = isEven
                          ? (isDark
                                ? Colors.white.withValues(alpha: 0.02)
                                : Colors.grey.withValues(alpha: 0.03))
                          : Colors.transparent;
                      final appreciation = _getGradeAppreciation(mData.total / 2.0);
                      final appreciationColor = _getGradeAppreciationColor(
                        mData.total / 2.0,
                        isDark,
                      );
                      final cw20 = mData.total / 5.0;

                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: rowBg,
                          border: idx < orderedMonthly.length - 1
                              ? Border(
                                  bottom: BorderSide(
                                    color: borderColor.withValues(alpha: 0.5),
                                  ),
                                )
                              : null,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 95,
                              child: Text(
                                sub.subjectName,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            SizedBox(
                              width: 60,
                              child: Text(
                                fmtCell(mData.homework),
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 65,
                              child: Text(
                                fmtCell(mData.attendance),
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 60,
                              child: Text(
                                fmtCell(mData.behavior),
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 60,
                              child: Text(
                                fmtCell(mData.oral),
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 65,
                              child: Text(
                                fmtCell(mData.written),
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 60,
                              child: Text(
                                fmtCell(mData.total),
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                            if (isDetailed9Col) ...[
                              SizedBox(
                                width: 60,
                                child: Text(
                                  fmtCell(cw20),
                                  textAlign: TextAlign.center,
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 55,
                                child: Text(
                                  appreciation,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: appreciationColor,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignatureItem(String title, Color color) {
    return Column(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '.......................',
          style: TextStyle(fontSize: 10, color: color.withValues(alpha: 0.4)),
        ),
      ],
    );
  }

  static bool _isMinisterialGrade(String grade) {
    final norm = grade
        .trim()
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (norm.isEmpty) return false;
    return norm.contains('تاسع') ||
        norm.contains('ثالث ثانوي') ||
        norm.contains('الثالث الثانوي') ||
        norm.contains('الثالث ثانوي') ||
        norm.contains('ثالث الثانوي');
  }

  String _getGradeAppreciation(double total, {double termMax = 50}) {
    final double percentage = termMax > 0 ? (total / termMax) * 100 : 0;
    if (percentage >= 90) return 'ممتاز';
    if (percentage >= 80) return 'جيد جداً';
    if (percentage >= 65) return 'جيد';
    if (percentage >= 50) return 'مقبول';
    return 'ضعيف';
  }

  Color _getGradeAppreciationColor(double total, bool isDark, {double termMax = 50}) {
    final double percentage = termMax > 0 ? (total / termMax) * 100 : 0;
    if (percentage >= 90)
      return isDark ? Colors.greenAccent : const Color(0xFF059669);
    if (percentage >= 80)
      return isDark ? Colors.lightBlueAccent : const Color(0xFF0284C7);
    if (percentage >= 65)
      return isDark ? Colors.amberAccent : const Color(0xFFD97706);
    if (percentage >= 50)
      return isDark ? Colors.orangeAccent : const Color(0xFFEA580C);
    return isDark ? Colors.redAccent : const Color(0xFFDC2626);
  }
}
