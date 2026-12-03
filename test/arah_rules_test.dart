
import 'package:flutter_test/flutter_test.dart';
import 'package:arah_app/models/chat_attachment.dart';
import 'package:arah_app/models/message_model.dart';
import 'package:arah_app/models/task_model.dart';
import 'package:arah_app/utils/seller_rules.dart';
import 'package:arah_app/utils/task_filter.dart';

void main() {
  group('SellerRules (15–23 inclusive)', () {
    test('checks age boundaries', () {
      expect(SellerRules.check(14), SellerEligibility.tooYoung);
      expect(SellerRules.check(15), SellerEligibility.eligible);
      expect(SellerRules.check(23), SellerEligibility.eligible);
      expect(SellerRules.check(24), SellerEligibility.tooOld);
      expect(SellerRules.check(null), SellerEligibility.unknownAge);
    });

    test('ageFrom handles birthday not yet reached', () {
      final now = DateTime(2026, 10, 31);

      expect(
        SellerRules.ageFrom(DateTime(2003, 11, 1), now: now),
        22,
      );

      expect(
        SellerRules.ageFrom(DateTime(2003, 10, 31), now: now),
        23,
      );
    });

    test('Buyer is never a selling role', () {
      expect(SellerRules.isSellingRole('Buyer'), false);
      expect(SellerRules.isSellingRole('Seller'), true);
      expect(SellerRules.isSellingRole('Both'), true);
    });
  });

  group('Message edit window', () {
    final sent = DateTime(2026, 1, 1, 12, 0, 0);

    Message createMessage({
      String sender = 'a',
      MessageType type = MessageType.text,
    }) {
      return Message(
        id: '1',
        senderId: sender,
        content: 'Test message',
        type: type,
        timestamp: sent,
      );
    }

    test('allows own text message within one minute', () {
      expect(
        createMessage().canBeEditedBy(
          'a',
          now: sent.add(const Duration(seconds: 59)),
        ),
        true,
      );
    });

    test('blocks editing after one minute', () {
      expect(
        createMessage().canBeEditedBy(
          'a',
          now: sent.add(const Duration(minutes: 1)),
        ),
        false,
      );
    });

    test('prevents editing another user message', () {
      expect(
        createMessage().canBeEditedBy('b', now: sent),
        false,
      );
    });

    test('prevents editing file messages', () {
      expect(
        createMessage(type: MessageType.file).canBeEditedBy(
          'a',
          now: sent,
        ),
        false,
      );
    });
  });

  group('ChatAttachment', () {
    test('parses legacy Firebase Storage URL', () {
      final attachment = ChatAttachment.fromUrl(
        'https://firebasestorage.googleapis.com/v0/b/x/o/'
        'chats%2Fc1%2F1712345678901_My%20Deck.pptx'
        '?alt=media&token=t',
      );

      expect(attachment.fileName, 'My Deck.pptx');
      expect(attachment.kind, AttachmentKind.presentation);
    });

    test('parses Cloudinary URL', () {
      final attachment = ChatAttachment.fromUrl(
        'https://res.cloudinary.com/yinpvllu/raw/upload/'
        'v1234567890/chats/c1/1712345678901_My_Deck.pptx',
      );

      expect(attachment.fileName, 'My_Deck.pptx');
      expect(attachment.kind, AttachmentKind.presentation);
    });

    test('accepts supported PDF and image files', () {
      expect(
        AttachmentRules.validate(
          fileName: 'report.pdf',
          sizeBytes: 10,
        ),
        isNull,
      );

      expect(
        AttachmentRules.validate(
          fileName: 'photo.jpg',
          sizeBytes: 10,
        ),
        isNull,
      );
    });

    test('rejects unsupported file formats', () {
      expect(
        AttachmentRules.validate(
          fileName: 'program.exe',
          sizeBytes: 10,
        ),
        isNotNull,
      );

      expect(
        AttachmentRules.validate(
          fileName: 'video.mp4',
          sizeBytes: 10,
        ),
        isNotNull,
      );
    });

    test('rejects images larger than 5 MB', () {
      expect(
        AttachmentRules.validate(
          fileName: 'photo.jpg',
          sizeBytes: AttachmentRules.maxImageBytes + 1,
        ),
        isNotNull,
      );
    });

    test('accepts images at exactly 5 MB', () {
      expect(
        AttachmentRules.validate(
          fileName: 'photo.jpg',
          sizeBytes: AttachmentRules.maxImageBytes,
        ),
        isNull,
      );
    });

    test('rejects documents larger than 25 MB', () {
      expect(
        AttachmentRules.validate(
          fileName: 'report.pdf',
          sizeBytes: AttachmentRules.maxDocumentBytes + 1,
        ),
        isNotNull,
      );
    });

    test('accepts documents at exactly 25 MB', () {
      expect(
        AttachmentRules.validate(
          fileName: 'report.pdf',
          sizeBytes: AttachmentRules.maxDocumentBytes,
        ),
        isNull,
      );
    });

    test('rejects empty files', () {
      expect(
        AttachmentRules.validate(
          fileName: 'report.pdf',
          sizeBytes: 0,
        ),
        isNotNull,
      );
    });

    test('rejects files without extensions', () {
      expect(
        AttachmentRules.validate(
          fileName: 'report',
          sizeBytes: 100,
        ),
        isNotNull,
      );
    });
  });

  group('TaskFilter', () {
    TaskModel createTask(
      String title,
      String price, {
      List<String> tags = const [],
    }) {
      return TaskModel(
        category: 'Design',
        price: price,
        title: title,
        tags: tags,
      );
    }

    test('parses prices correctly', () {
      expect(TaskFilter.parsePrice('₹1,500')!.min, 1500);

      final range = TaskFilter.parsePrice('₹500 - 1000')!;

      expect([range.min, range.max], [500, 1000]);
      expect(TaskFilter.parsePrice('negotiable'), isNull);
    });

    test('combines query, skill and price filters', () {
      final tasks = [
        createTask(
          'Design a logo',
          '₹800',
          tags: ['Illustrator'],
        ),
        createTask(
          'Logo animation',
          '₹5000',
          tags: ['After Effects'],
        ),
      ];

      const filter = TaskFilter(
        query: 'logo',
        maxPrice: 1000,
        skill: 'illustrator',
      );

      expect(
        filter.apply(tasks).map((task) => task.title),
        ['Design a logo'],
      );
    });
  });
}
