import 'package:flutter_test/flutter_test.dart';
import 'package:anwarparent/core/models/student.dart';
import 'package:anwarparent/core/models/grade.dart';
import 'package:anwarparent/features/grades/services/grades_pdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('GradesPdfService generates PDF bytes successfully with full report data', () async {
    final student = Student(
      id: '1',
      name: 'ابراهيم انور محمد صالح مقبل الحكيمي',
      grade: 'الصف الثالث الثانوي - أ',
    );

    final subjects = [
      SubjectGrade(
        id: 'sub_1',
        studentId: '1',
        subjectName: 'القرآن الكريم',
        iconName: 'book',
        term1: TermGrade(
          month1: const MonthlyGrade(monthName: 'الشهر 1', homework: 0, attendance: 0, behavior: 0, oral: 0, written: 0),
          month2: const MonthlyGrade(monthName: 'الشهر 2', homework: 0, attendance: 0, behavior: 0, oral: 0, written: 0),
          month3: const MonthlyGrade(monthName: 'الشهر 3', homework: 0, attendance: 0, behavior: 0, oral: 0, written: 0),
          termExam: 30,
        ),
        term2: const TermGrade(
          month1: MonthlyGrade(monthName: 'الشهر 1', homework: 0, attendance: 0, behavior: 0, oral: 0, written: 0),
          month2: MonthlyGrade(monthName: 'الشهر 2', homework: 0, attendance: 0, behavior: 0, oral: 0, written: 0),
          month3: MonthlyGrade(monthName: 'الشهر 3', homework: 0, attendance: 0, behavior: 0, oral: 0, written: 0),
          termExam: 0,
        ),
      ),
    ];

    final pdfBytes = await GradesPdfService.generateReportCardPdf(
      student: student,
      subjects: subjects,
      selectedTerm: 1,
    );

    expect(pdfBytes, isNotNull);
    expect(pdfBytes.isNotEmpty, true);
    // PDF file header check (%PDF)
    final header = String.fromCharCodes(pdfBytes.take(4));
    expect(header, equals('%PDF'));
  });

  test('GradesPdfService handles descriptive, null final_exam, and hidden certificate subjects', () async {
    final student = Student(
      id: '2',
      name: 'طالب اختبار التصنيف',
      grade: 'الصف السابع - أ',
    );

    const emptyMonth = MonthlyGrade(monthName: 'الشهر', homework: 0, attendance: 0, behavior: 0, oral: 0, written: 0);
    final subjects = [
      const SubjectGrade(
        id: 'sub_basic_null',
        studentId: '2',
        subjectName: 'الرياضيات',
        iconName: 'function',
        subjectType: 'basic',
        showInGradeSheet: true,
        showInCertificate: true,
        term1: TermGrade(month1: emptyMonth, month2: emptyMonth, month3: emptyMonth, termExam: null),
        term2: TermGrade(month1: emptyMonth, month2: emptyMonth, month3: emptyMonth, termExam: null),
      ),
      const SubjectGrade(
        id: 'sub_desc_visible',
        studentId: '2',
        subjectName: 'التربية الفنية',
        iconName: 'book',
        subjectType: 'descriptive',
        showInGradeSheet: true,
        showInCertificate: true,
        term1: TermGrade(month1: emptyMonth, month2: emptyMonth, month3: emptyMonth, termExam: null, descriptiveGrade: 'ممتاز'),
        term2: TermGrade(month1: emptyMonth, month2: emptyMonth, month3: emptyMonth, termExam: null),
      ),
      const SubjectGrade(
        id: 'sub_desc_hidden',
        studentId: '2',
        subjectName: 'النشاط الحر',
        iconName: 'book',
        subjectType: 'descriptive',
        showInGradeSheet: false,
        showInCertificate: false,
        term1: TermGrade(month1: emptyMonth, month2: emptyMonth, month3: emptyMonth, termExam: null, descriptiveGrade: 'جيد'),
        term2: TermGrade(month1: emptyMonth, month2: emptyMonth, month3: emptyMonth, termExam: null),
      ),
    ];

    final pdfBytes = await GradesPdfService.generateReportCardPdf(
      student: student,
      subjects: subjects,
      selectedTerm: 1,
    );

    expect(pdfBytes.isNotEmpty, true);
    expect(String.fromCharCodes(pdfBytes.take(4)), equals('%PDF'));
  });
}
