import 'dart:convert';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../utils/constants.dart';

enum InAppMessageLayout {
  card,
  modal,
  imageOnly,
  topBanner;

  static InAppMessageLayout fromString(String? raw) {
    switch (raw) {
      case 'modal':
        return InAppMessageLayout.modal;
      case 'image_only':
        return InAppMessageLayout.imageOnly;
      case 'top_banner':
        return InAppMessageLayout.topBanner;
      case 'card':
      default:
        return InAppMessageLayout.card;
    }
  }
}

class InAppMessageCampaign {
  final int id;
  final String title;
  final String? body;
  final InAppMessageLayout layout;
  final Color backgroundColor;
  final Color textColor;
  final String? portraitImageUrl;
  final String? landscapeImageUrl;
  final bool useSameImage;
  final String? primaryButtonText;
  final Color primaryButtonColor;
  final Color primaryButtonTextColor;
  final String primaryActionType; // none | route | url | dismiss
  final String? primaryActionValue;
  final String? secondaryButtonText;
  final String secondaryActionType; // none | route | url | dismiss
  final String? secondaryActionValue;
  final String targetType;
  final String triggerEvent; // app_open | immediate | dashboard_view
  final String frequency; // once_per_user | once_per_session | unlimited
  final String priority; // normal | high

  const InAppMessageCampaign({
    required this.id,
    required this.title,
    this.body,
    this.layout = InAppMessageLayout.card,
    this.backgroundColor = Colors.white,
    this.textColor = const Color(0xFF111827),
    this.portraitImageUrl,
    this.landscapeImageUrl,
    this.useSameImage = true,
    this.primaryButtonText,
    this.primaryButtonColor = const Color(0xFF1A73E8),
    this.primaryButtonTextColor = Colors.white,
    this.primaryActionType = 'none',
    this.primaryActionValue,
    this.secondaryButtonText,
    this.secondaryActionType = 'dismiss',
    this.secondaryActionValue,
    this.targetType = 'all_parents',
    this.triggerEvent = 'app_open',
    this.frequency = 'once_per_user',
    this.priority = 'normal',
  });

  String? imageForOrientation(Orientation orientation) {
    final raw = orientation == Orientation.landscape && !useSameImage
        ? (landscapeImageUrl ?? portraitImageUrl)
        : (portraitImageUrl ?? landscapeImageUrl);
    return resolveImageUrl(raw);
  }

  static String? resolveImageUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      return AppConstants.normalizeUrl(trimmed);
    }
    try {
      final uri = Uri.parse(trimmed);
      final isLocalLoopback =
          uri.host == '127.0.0.1' || uri.host == 'localhost' || uri.host == '10.0.2.2';
      if (isLocalLoopback) {
        final baseUri = Uri.parse(
          AppConfig.isLocal ? 'http://${AppConfig.localHost}:8000' : AppConfig.baseUrl,
        );
        return uri
            .replace(scheme: baseUri.scheme, host: baseUri.host, port: baseUri.port)
            .toString();
      }
      return trimmed;
    } catch (_) {
      return trimmed;
    }
  }

  static Color parseHexColor(String? hex, Color fallback) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    var cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      cleaned = 'FF$cleaned';
    }
    if (cleaned.length != 8) return fallback;
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return fallback;
    return Color(value);
  }

  factory InAppMessageCampaign.fromJson(Map<String, dynamic> json) {
    return InAppMessageCampaign(
      id: (json['id'] as num?)?.toInt() ?? int.tryParse('${json['id']}') ?? 0,
      title: (json['title'] ?? '').toString(),
      body: json['body']?.toString(),
      layout: InAppMessageLayout.fromString(json['layout']?.toString()),
      backgroundColor: parseHexColor(json['background_color']?.toString(), Colors.white),
      textColor: parseHexColor(json['text_color']?.toString(), const Color(0xFF111827)),
      portraitImageUrl: json['portrait_image_url']?.toString(),
      landscapeImageUrl: json['landscape_image_url']?.toString(),
      useSameImage: json['use_same_image'] != false && json['use_same_image'] != 0,
      primaryButtonText: json['primary_button_text']?.toString(),
      primaryButtonColor:
          parseHexColor(json['primary_button_color']?.toString(), const Color(0xFF1A73E8)),
      primaryButtonTextColor:
          parseHexColor(json['primary_button_text_color']?.toString(), Colors.white),
      primaryActionType: (json['primary_action_type'] ?? 'none').toString(),
      primaryActionValue: json['primary_action_value']?.toString(),
      secondaryButtonText: json['secondary_button_text']?.toString(),
      secondaryActionType: (json['secondary_action_type'] ?? 'dismiss').toString(),
      secondaryActionValue: json['secondary_action_value']?.toString(),
      targetType: (json['target_type'] ?? 'all_parents').toString(),
      triggerEvent: (json['trigger_event'] ?? 'app_open').toString(),
      frequency: (json['frequency'] ?? 'once_per_user').toString(),
      priority: (json['priority'] ?? 'normal').toString(),
    );
  }

  static InAppMessageCampaign? tryFromFcmData(Map<String, dynamic> data) {
    if (data['kind'] != 'in_app_message') return null;
    final rawJson = data['payload_json']?.toString();
    if (rawJson != null && rawJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawJson);
        if (decoded is Map<String, dynamic>) {
          return InAppMessageCampaign.fromJson(decoded);
        }
        if (decoded is Map) {
          return InAppMessageCampaign.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }
    return null;
  }
}
