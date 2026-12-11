import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/presentation/ui/components/links_menu.dart';

import '../../../mocks/mock_models.dart';

void main() {
  final classWebsite = Uri.parse('https://example.com/class');

  test('keeps resources in the order given, with or without a website', () {
    // GIVEN
    final manual = MockModels.createResource(id: 1, title: 'Lab Manual', website: null);
    final textbook = MockModels.createResource(id: 2, title: 'Textbook', website: 'https://example.com/book');

    // WHEN
    final items = LinksMenuItems(classWebsite: classWebsite, resources: [manual, textbook]);

    // THEN
    expect(items.classWebsite, classWebsite);
    expect(items.resources, [manual, textbook]);
    expect(items.count, 3);
    expect(items.soleLink, isNull, reason: 'more than one item opens the menu');
  });

  test('sole class website opens directly', () {
    // WHEN
    final items = LinksMenuItems(classWebsite: classWebsite);

    // THEN
    expect(items.soleLink, classWebsite);
  });

  test('sole resource website opens directly', () {
    // GIVEN
    final textbook = MockModels.createResource(id: 2, website: 'https://example.com/book');

    // WHEN
    final items = LinksMenuItems(resources: [textbook]);

    // THEN
    expect(items.soleLink, Uri.parse('https://example.com/book'));
  });

  test('sole resource without website opens the menu', () {
    // GIVEN
    final manual = MockModels.createResource(id: 1, website: null);

    // WHEN
    final items = LinksMenuItems(resources: [manual]);

    // THEN
    expect(items.count, 1);
    expect(items.soleLink, isNull, reason: 'a resource without a website has nothing to open directly');
  });

  test('no website and no resources is empty', () {
    // WHEN
    const items = LinksMenuItems();

    // THEN
    expect(items.isEmpty, isTrue);
    expect(items.soleLink, isNull);
  });
}
