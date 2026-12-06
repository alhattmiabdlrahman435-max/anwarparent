import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:anwarparent/core/models/in_app_message_campaign.dart';
import 'package:anwarparent/core/widgets/in_app_message_overlay.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('InAppMessageCampaign model', () {
    test('parses JSON and FCM data payload with all layout properties', () {
      final rawPayload = {
        'id': 42,
        'title': 'تحديث مهم',
        'body': 'يرجى الاطلاع على التفاصيل',
        'layout': 'modal',
        'background_color': '#062A5A',
        'text_color': '#FFFFFF',
        'portrait_image_url': 'https://cdn.example.com/portrait.png',
        'landscape_image_url': 'https://cdn.example.com/landscape.png',
        'use_same_image': false,
        'primary_button_text': 'فتح الدرجات',
        'primary_button_color': '#FFD230',
        'primary_button_text_color': '#062A5A',
        'primary_action_type': 'route',
        'primary_action_value': '/grades',
        'secondary_button_text': 'لاحقاً',
        'secondary_action_type': 'dismiss',
        'frequency': 'once_per_user',
        'priority': 'high',
      };

      final campaign = InAppMessageCampaign.tryFromFcmData({
        'kind': 'in_app_message',
        'campaign_id': '42',
        'payload_json': jsonEncode(rawPayload),
      });

      expect(campaign, isNotNull);
      expect(campaign!.id, 42);
      expect(campaign.layout, InAppMessageLayout.modal);
      expect(campaign.backgroundColor, const Color(0xFF062A5A));
      expect(campaign.textColor, Colors.white);
      expect(campaign.primaryButtonColor, const Color(0xFFFFD230));
      expect(campaign.primaryActionType, 'route');
      expect(campaign.primaryActionValue, '/grades');
      expect(
        campaign.imageForOrientation(Orientation.portrait),
        'https://cdn.example.com/portrait.png',
      );
      expect(
        campaign.imageForOrientation(Orientation.landscape),
        'https://cdn.example.com/landscape.png',
      );
    });

    test('returns null when FCM data is not an in_app_message', () {
      final result = InAppMessageCampaign.tryFromFcmData({'type': 'notifications'});
      expect(result, isNull);
    });
  });

  group('InAppMessageDisplay widget layouts', () {
    testWidgets('renders Card layout and triggers primary & secondary callbacks', (tester) async {
      var primaryTapped = false;
      var secondaryTapped = false;

      const campaign = InAppMessageCampaign(
        id: 1,
        title: 'حملة البطاقة',
        body: 'تفاصيل الرسالة التفاعلية',
        layout: InAppMessageLayout.card,
        primaryButtonText: 'حمل التطبيق',
        secondaryButtonText: 'لاحقاً',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: InAppMessageDisplay(
                campaign: campaign,
                onDismiss: () {},
                onPrimaryTap: () => primaryTapped = true,
                onSecondaryTap: () => secondaryTapped = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('حملة البطاقة'), findsOneWidget);
      expect(find.text('تفاصيل الرسالة التفاعلية'), findsOneWidget);
      expect(find.text('حمل التطبيق'), findsOneWidget);
      expect(find.text('لاحقاً'), findsOneWidget);

      await tester.tap(find.text('حمل التطبيق'));
      expect(primaryTapped, isTrue);

      await tester.tap(find.text('لاحقاً'));
      expect(secondaryTapped, isTrue);
    });

    testWidgets('renders Modal layout and triggers dismiss on close icon', (tester) async {
      var dismissed = false;

      const campaign = InAppMessageCampaign(
        id: 2,
        title: 'نافذة منبثقة',
        body: 'نص النافذة المنبثقة',
        layout: InAppMessageLayout.modal,
        primaryButtonText: 'موافق',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InAppMessageDisplay(
              campaign: campaign,
              onDismiss: () => dismissed = true,
              onPrimaryTap: () {},
              onSecondaryTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('نافذة منبثقة'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(dismissed, isTrue);
    });

    testWidgets('renders Top Banner layout with CTA and dismiss', (tester) async {
      var primaryTapped = false;
      var dismissed = false;

      const campaign = InAppMessageCampaign(
        id: 3,
        title: 'إعلان شريط علوي',
        body: 'تم نشر الدرجات',
        layout: InAppMessageLayout.topBanner,
        primaryButtonText: 'عرض',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InAppMessageDisplay(
              campaign: campaign,
              onDismiss: () => dismissed = true,
              onPrimaryTap: () => primaryTapped = true,
              onSecondaryTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('إعلان شريط علوي'), findsOneWidget);
      expect(find.text('عرض'), findsOneWidget);

      await tester.tap(find.text('عرض'));
      expect(primaryTapped, isTrue);

      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(dismissed, isTrue);
    });

    testWidgets('renders Image Only fallback title and handles tap', (tester) async {
      var tapped = false;

      const campaign = InAppMessageCampaign(
        id: 4,
        title: 'عرض خاص',
        layout: InAppMessageLayout.imageOnly,
        primaryActionType: 'route',
        primaryActionValue: '/fees',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InAppMessageDisplay(
              campaign: campaign,
              onDismiss: () {},
              onPrimaryTap: () => tapped = true,
              onSecondaryTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('عرض خاص'), findsOneWidget);
      await tester.tap(find.text('عرض خاص'));
      expect(tapped, isTrue);
    });
  });
}
