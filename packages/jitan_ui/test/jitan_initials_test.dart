import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_ui/jitan_ui.dart';

void main() {
  test('letters: two words give their first letters, one word its first two', () {
    expect(JitanInitials.lettersOf('Akwa Plus'), 'AP');
    expect(JitanInitials.lettersOf('Almeco'), 'AL');
    expect(JitanInitials.lettersOf('  nordwind   transport  nv '), 'NT');
    expect(JitanInitials.lettersOf('Élan'), 'ÉL');
    expect(JitanInitials.lettersOf('X'), 'X');
    expect(JitanInitials.lettersOf(''), '');
  });

  testWidgets('a company is a rounded square, a person a circle; no name falls back to the code', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: [
            const JitanInitials('AL'),
            JitanInitials.person(const ['Jonas', 'Claes'], fallback: 'JCL'),
            JitanInitials.person(const [null, ''], fallback: 'xyz'),
          ],
        ),
      ),
    );

    BoxDecoration box(String letters) =>
        tester.widget<Container>(find.ancestor(of: find.text(letters), matching: find.byType(Container))).decoration!
            as BoxDecoration;
    expect(box('AL').shape, BoxShape.rectangle);
    expect(box('JC').shape, BoxShape.circle);
    expect(find.text('XY'), findsOneWidget);
  });

  testWidgets('a divided table has a line above every row but the first, and no stripes', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: JitanDataTable(
            divided: true,
            columns: [JitanTableColumn(label: 'Name', flex: 1)],
            rows: [
              [Text('One')],
              [Text('Two')],
            ],
          ),
        ),
      ),
    );

    BoxDecoration row(String name) =>
        tester
                .widget<DecoratedBox>(find.ancestor(of: find.text(name), matching: find.byType(DecoratedBox)).first)
                .decoration
            as BoxDecoration;
    expect(row('One').border, isNull);
    expect(row('Two').border, isNotNull);
    expect(row('Two').color, JitanColors.surface);
  });
}
