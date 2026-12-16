import 'package:flutter_test/flutter_test.dart';
import 'package:tripinstays_owner/features/calsync/calsync.dart';

void main() {
  test('ical url validation and export link', () {
    expect(validateIcalUrl('https://www.airbnb.co.in/calendar/ical/1.ics'), isNull);
    expect(validateIcalUrl('http://x.com/a.ics'), isNotNull);
    expect(validateIcalUrl('not a url'), isNotNull);
    expect(exportUrl('abc'), 'https://tripinstays.com/ical/abc.ics');
  });
}
