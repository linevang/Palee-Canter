import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/app_bottom_nav.dart';
import 'package:my_app/core/widgets/app_button.dart';
import 'package:my_app/features/subjects/data/models/subject_models.dart';
import 'package:my_app/features/subjects/presentation/widgets/schedule_card.dart';

void main() {
  testWidgets('AppButton renders label and handles tap', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: AppButton(
            label: 'Continue',
            onPressed: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Continue'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    expect(tapped, isTrue);
  });

  testWidgets('ScheduleCard displays subject, class, time, and teacher', (tester) async {
    const item = TodayScheduleItem(
      scheduleId: 's1',
      classId: 'c1',
      subjectName: 'English',
      className: 'Class A',
      startTime: '08:30:00',
      endTime: '10:00:00',
      period: 'morning',
      teacherNames: ['Ms. Kham'],
      enrolledStudentCount: 25,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: ScheduleCard(item: item, isTeacherView: false),
        ),
      ),
    );

    expect(find.text('English'), findsOneWidget);
    expect(find.text('Class A'), findsOneWidget);
    expect(find.text('08:30 – 10:00'), findsOneWidget);
    expect(find.text('Teacher: Ms. Kham'), findsOneWidget);
  });

  testWidgets('AppBottomNav renders 4 tabs and switches index', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: AppBottomNav(
              currentIndex: selected,
              onTap: (i) => setState(() => selected = i),
              items: const [
                AppBottomNavItem(
                  label: 'Home',
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home,
                ),
                AppBottomNavItem(
                  label: 'Subjects',
                  icon: Icons.book_outlined,
                  activeIcon: Icons.book,
                ),
                AppBottomNavItem(
                  label: 'Message',
                  icon: Icons.chat_outlined,
                  activeIcon: Icons.chat,
                ),
                AppBottomNavItem(
                  label: 'Profile',
                  icon: Icons.person_outlined,
                  activeIcon: Icons.person,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Subjects'), findsOneWidget);
    expect(find.text('Message'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    await tester.tap(find.text('Subjects'));
    await tester.pumpAndSettle();
    expect(selected, 1);
  });
}
