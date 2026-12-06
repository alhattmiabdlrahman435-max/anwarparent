import 'dart:async';
import 'package:firebase_in_app_messaging/firebase_in_app_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/auth/presentation/providers/auth_provider.dart';
import '../models/in_app_message_campaign.dart';
import '../network/api_client.dart';
import '../network/api_routes.dart';
import '../network/pusher_service.dart';
import '../routing/app_router.dart';

class InAppMessagesState {
  final List<InAppMessageCampaign> queue;
  final InAppMessageCampaign? activeCampaign;
  final bool isFetching;

  const InAppMessagesState({
    this.queue = const [],
    this.activeCampaign,
    this.isFetching = false,
  });

  InAppMessagesState copyWith({
    List<InAppMessageCampaign>? queue,
    InAppMessageCampaign? activeCampaign,
    bool clearActive = false,
    bool? isFetching,
  }) {
    return InAppMessagesState(
      queue: queue ?? this.queue,
      activeCampaign: clearActive ? null : (activeCampaign ?? this.activeCampaign),
      isFetching: isFetching ?? this.isFetching,
    );
  }
}

final inAppMessagesProvider =
    NotifierProvider<InAppMessagesNotifier, InAppMessagesState>(
  InAppMessagesNotifier.new,
);

class InAppMessagesNotifier extends Notifier<InAppMessagesState> {
  static const String _seenOncePrefsKey = 'in_app_seen_once_ids';

  final Set<int> _sessionShownIds = {};
  final Set<int> _impressionLoggedIds = {};
  bool _reverbSubscribed = false;
  bool _fiamInitialized = false;
  StreamSubscription<InAppMessagingClickEvent>? _fiamClickSub;

  @override
  InAppMessagesState build() {
    ref.onDispose(() {
      _fiamClickSub?.cancel();
    });
    _initFirebaseInAppMessaging();
    _subscribeRealtime();
    return const InAppMessagesState();
  }

  void _initFirebaseInAppMessaging() {
    if (_fiamInitialized) return;
    _fiamInitialized = true;
    try {
      final fiam = FirebaseInAppMessaging.instance;
      fiam.setAutomaticDataCollectionEnabled(true);
      fiam.setMessagesSuppressed(false);
      _fiamClickSub = fiam.onMessageClicked.listen((event) {
        final url = event.action.actionUrl;
        if (url != null && url.isNotEmpty) {
          _executeAction('auto', url);
        }
      });
    } catch (e) {
      debugPrint('[InAppMessages] FirebaseInAppMessaging init skipped: $e');
    }
  }

  void triggerFirebaseEvent(String eventName) {
    try {
      FirebaseInAppMessaging.instance.triggerEvent(eventName);
    } catch (e) {
      debugPrint('[InAppMessages] FIAM triggerEvent($eventName) skipped: $e');
    }
  }

  void _subscribeRealtime() {
    if (_reverbSubscribed) return;
    _reverbSubscribed = true;
    PusherService().subscribe(
      'public-in-app-messages',
      'in_app_messages_changed',
      (payload) {
        final action = payload['action']?.toString();
        final id = int.tryParse('${payload['id']}');
        if ((action == 'deleted' || action == 'status_changed') && id != null) {
          _removeCampaignFromState(id);
        }
        fetchActiveCampaigns(trigger: 'immediate');
      },
    );
  }

  Future<Set<int>> _getSeenOnceIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_seenOncePrefsKey) ?? const [];
      return list.map((e) => int.tryParse(e)).whereType<int>().toSet();
    } catch (_) {
      return {};
    }
  }

  Future<void> _markSeenOnceLocally(int id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = await _getSeenOnceIds();
      current.add(id);
      await prefs.setStringList(
        _seenOncePrefsKey,
        current.map((e) => e.toString()).toList(),
      );
    } catch (_) {}
  }

  Future<void> fetchActiveCampaigns({String trigger = 'app_open'}) async {
    final isLoggedIn = ref.read(authProvider).value ?? false;
    if (!isLoggedIn || state.isFetching) return;

    triggerFirebaseEvent(trigger);
    state = state.copyWith(isFetching: true);

    try {
      final dio = ref.read(apiClientProvider);
      final response = await dio.get(ApiRoutes.activeInAppMessages);
      if (!ref.mounted) return;

      if (response.data is Map && response.data['success'] == true) {
        final rawList = (response.data['campaigns'] as List?) ?? const [];
        final parsed = rawList
            .whereType<Map>()
            .map((e) => InAppMessageCampaign.fromJson(Map<String, dynamic>.from(e)))
            .where((c) => c.id > 0 && c.title.isNotEmpty)
            .toList();

        await _enqueueEligible(parsed);
      }
    } catch (e) {
      debugPrint('[InAppMessages] Failed to fetch active campaigns: $e');
    } finally {
      if (ref.mounted) {
        state = state.copyWith(isFetching: false);
      }
    }
  }

  /// Called when an FCM data message with kind == 'in_app_message' arrives.
  Future<void> handleIncomingFcmData(Map<String, dynamic> data) async {
    final action = data['action']?.toString() ?? 'dispatch';
    final campaignId = int.tryParse('${data['campaign_id']}');

    if (action == 'paused' || action == 'deleted') {
      if (campaignId != null) _removeCampaignFromState(campaignId);
      return;
    }

    final parsed = InAppMessageCampaign.tryFromFcmData(data);
    if (parsed != null && parsed.id > 0) {
      await _enqueueEligible([parsed], prioritizeNew: true);
    } else {
      await fetchActiveCampaigns(trigger: 'immediate');
    }
  }

  Future<void> _enqueueEligible(
    List<InAppMessageCampaign> incoming, {
    bool prioritizeNew = false,
  }) async {
    final seenOnce = await _getSeenOnceIds();
    final eligible = incoming.where((c) {
      if (c.frequency == 'once_per_user' && seenOnce.contains(c.id)) {
        return false;
      }
      if (c.frequency == 'once_per_session' && _sessionShownIds.contains(c.id)) {
        return false;
      }
      if (state.activeCampaign?.id == c.id) {
        return false;
      }
      return true;
    }).toList();

    if (eligible.isEmpty) return;

    final existingIds = state.queue.map((c) => c.id).toSet();
    final fresh = eligible.where((c) => !existingIds.contains(c.id)).toList();
    if (fresh.isEmpty && state.activeCampaign != null) return;

    final mergedQueue = prioritizeNew
        ? [...fresh, ...state.queue]
        : [...state.queue, ...fresh];

    if (state.activeCampaign == null && mergedQueue.isNotEmpty) {
      final next = mergedQueue.first;
      final rest = mergedQueue.skip(1).toList();
      _sessionShownIds.add(next.id);
      state = state.copyWith(activeCampaign: next, queue: rest);
      unawaited(recordImpression(next));
    } else {
      state = state.copyWith(queue: mergedQueue);
    }
  }

  void _removeCampaignFromState(int campaignId) {
    final updatedQueue = state.queue.where((c) => c.id != campaignId).toList();
    if (state.activeCampaign?.id == campaignId) {
      final next = updatedQueue.isNotEmpty ? updatedQueue.first : null;
      final rest = updatedQueue.length > 1 ? updatedQueue.skip(1).toList() : <InAppMessageCampaign>[];
      if (next != null) {
        _sessionShownIds.add(next.id);
        unawaited(recordImpression(next));
      }
      state = state.copyWith(
        activeCampaign: next,
        clearActive: next == null,
        queue: rest,
      );
    } else {
      state = state.copyWith(queue: updatedQueue);
    }
  }

  Future<void> recordImpression(InAppMessageCampaign campaign) async {
    if (_impressionLoggedIds.contains(campaign.id)) return;
    _impressionLoggedIds.add(campaign.id);
    if (campaign.frequency == 'once_per_user') {
      await _markSeenOnceLocally(campaign.id);
    }
    await _sendEvent(campaign.id, 'impression');
  }

  Future<void> dismiss(InAppMessageCampaign campaign) async {
    if (campaign.frequency == 'once_per_user') {
      await _markSeenOnceLocally(campaign.id);
    }
    _sessionShownIds.add(campaign.id);
    unawaited(_sendEvent(campaign.id, 'dismiss'));
    _advanceQueue();
  }

  Future<void> handleButtonAction(
    InAppMessageCampaign campaign, {
    required bool isPrimary,
  }) async {
    final actionType = isPrimary ? campaign.primaryActionType : campaign.secondaryActionType;
    final actionValue = isPrimary ? campaign.primaryActionValue : campaign.secondaryActionValue;
    final role = isPrimary ? 'primary' : 'secondary';

    if (campaign.frequency == 'once_per_user') {
      await _markSeenOnceLocally(campaign.id);
    }
    _sessionShownIds.add(campaign.id);

    if (actionType == 'dismiss' && !isPrimary) {
      unawaited(_sendEvent(campaign.id, 'dismiss', buttonRole: role));
    } else {
      unawaited(_sendEvent(campaign.id, 'click', buttonRole: role));
    }

    _advanceQueue();

    if (actionValue != null && actionValue.trim().isNotEmpty) {
      await _executeAction(actionType, actionValue.trim());
    }
  }

  void _advanceQueue() {
    if (state.queue.isNotEmpty) {
      final next = state.queue.first;
      final rest = state.queue.skip(1).toList();
      _sessionShownIds.add(next.id);
      state = state.copyWith(activeCampaign: next, queue: rest);
      unawaited(recordImpression(next));
    } else {
      state = state.copyWith(clearActive: true);
    }
  }

  Future<void> _sendEvent(
    int campaignId,
    String eventType, {
    String? buttonRole,
  }) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.post(
        ApiRoutes.inAppMessageEvent(campaignId),
        data: {
          'event_type': eventType,
          'button_role': ?buttonRole,
        },
      );
    } catch (e) {
      debugPrint('[InAppMessages] Event log ($eventType) error: $e');
    }
  }

  Future<void> _executeAction(String actionType, String actionValue) async {
    if (actionType == 'none' || actionType == 'dismiss') return;

    final looksLikeRoute = actionType == 'route' ||
        (actionType == 'auto' && actionValue.startsWith('/'));

    if (looksLikeRoute) {
      final route = actionValue.startsWith('/') ? actionValue : '/$actionValue';
      final ctx = rootNavigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        GoRouter.of(ctx).push(route);
      }
      return;
    }

    final uri = Uri.tryParse(actionValue);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (e) {
        debugPrint('[InAppMessages] Failed to launch url $actionValue: $e');
      }
    }
  }
}
