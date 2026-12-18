import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/git_detail.dart';
import 'package:orthanc/git_tree_list.dart';

void main() {
  group('groupedDigits', () {
    for (final (value, expected) in [
      (7, '7'),
      (999, '999'),
      (12480, '12,480'),
      (1048576, '1,048,576'),
    ]) {
      test('writes $value as $expected', () {
        expect(groupedDigits(value), expected);
      });
    }
  });

  group('tildePath', () {
    test('writes the home folder as ~', () {
      const expected = '~/orthanc';

      expect(tildePath('/Users/me/orthanc', home: '/Users/me'), expected);
    });

    test('leaves a folder that only begins alike', () {
      const expected = '/Users/mel/orthanc';

      expect(tildePath('/Users/mel/orthanc', home: '/Users/me'), expected);
    });

    test('matches a Windows home whichever way its slashes lean', () {
      const expected = '~/work';

      expect(tildePath('C:/Users/me/work', home: r'C:\Users\me'), expected);
    });

    test('leaves the path alone with no home known', () {
      const expected = '/srv/app';

      expect(tildePath('/srv/app', home: null), expected);
    });
  });
}
