import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/utils/quill_html_sanitizers.dart';

void main() {
  group('sanitizeClipboardHtml', () {
    test('test_plain_html_is_unchanged', () {
      // GIVEN
      const html = '<p>Read <b>chapter 3</b></p><ul><li>Notes</li></ul>';

      // WHEN
      final result = sanitizeClipboardHtml(html);

      // THEN
      expect(result, html);
    });

    test('test_google_docs_wrapper_is_removed_so_text_is_not_all_bold', () {
      // GIVEN
      const html =
          '<meta charset="utf-8"><b style="font-weight:normal;" id="docs-internal-guid-1a2b">'
          '<p>First</p><p><b>Bold</b> second</p></b>';

      // WHEN
      final result = sanitizeClipboardHtml(html);

      // THEN
      expect(result, '<meta charset="utf-8"><p>First</p><p><b>Bold</b> second</p>');
    });

    test('test_bold_without_the_google_docs_id_is_kept', () {
      // GIVEN
      const html = '<b id="other">Important</b>';

      // WHEN
      final result = sanitizeClipboardHtml(html);

      // THEN
      expect(result, html);
    });

    test('test_word_online_headings_become_heading_tags', () {
      // GIVEN
      const html = '<p class="Paragraph" aria-level="2" role="heading"><span data-ccp-props="{}">Week 1</span></p>';

      // WHEN
      final result = sanitizeClipboardHtml(html);

      // THEN
      expect(result, '<h2><span data-ccp-props="{}">Week 1</span></h2>');
    });

    test('test_word_online_list_items_join_one_list_without_paragraph_breaks', () {
      // GIVEN
      const html =
          '<div class="ListContainerWrapper"><ul class="BulletListStyle"><li><p class="Paragraph">'
          '<span data-ccp-props="{}">One</span></p></li></ul></div>'
          '<div class="ListContainerWrapper"><ul class="BulletListStyle"><li><p class="Paragraph">'
          '<span data-ccp-props="{}">Two</span></p></li></ul></div>';

      // WHEN
      final result = sanitizeClipboardHtml(html);

      // THEN
      expect(
        result,
        '<ul class="BulletListStyle"><li><span data-ccp-props="{}">One</span></li>'
        '<li><span data-ccp-props="{}">Two</span></li></ul>',
      );
    });

    test('test_word_online_numbered_lists_merge_so_numbering_continues', () {
      // GIVEN
      const html =
          '<div class="ListContainerWrapper"><ol><li><p><span data-ccp-props="{}">One</span></p></li></ol></div>'
          '<div class="ListContainerWrapper"><ol start="2"><li><p><span data-ccp-props="{}">Two</span></p></li></ol></div>';

      // WHEN
      final result = sanitizeClipboardHtml(html);

      // THEN
      expect(
        result,
        '<ol><li><span data-ccp-props="{}">One</span></li><li><span data-ccp-props="{}">Two</span></li></ol>',
      );
    });

    test('test_list_html_not_from_word_online_is_unchanged', () {
      // GIVEN
      const html = '<ul><li><p>One</p></li></ul><ul><li><p>Two</p></li></ul>';

      // WHEN
      final result = sanitizeClipboardHtml(html);

      // THEN
      expect(result, html);
    });
  });
}
