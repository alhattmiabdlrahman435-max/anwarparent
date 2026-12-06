import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/in_app_message_campaign.dart';
import '../providers/in_app_messages_provider.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';

class InAppMessageOverlayHost extends ConsumerWidget {
  final Widget child;

  const InAppMessageOverlayHost({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoggedIn = ref.watch(authProvider).value ?? false;
    final campaign = ref.watch(inAppMessagesProvider.select((s) => s.activeCampaign));

    return Stack(
      children: [
        child,
        if (isLoggedIn && campaign != null)
          Positioned.fill(
            child: InAppMessageDisplay(
              key: ValueKey('in-app-${campaign.id}'),
              campaign: campaign,
              onDismiss: () => ref.read(inAppMessagesProvider.notifier).dismiss(campaign),
              onPrimaryTap: () => ref
                  .read(inAppMessagesProvider.notifier)
                  .handleButtonAction(campaign, isPrimary: true),
              onSecondaryTap: () => ref
                  .read(inAppMessagesProvider.notifier)
                  .handleButtonAction(campaign, isPrimary: false),
            ),
          ),
      ],
    );
  }
}

class InAppMessageDisplay extends StatefulWidget {
  final InAppMessageCampaign campaign;
  final VoidCallback onDismiss;
  final VoidCallback onPrimaryTap;
  final VoidCallback onSecondaryTap;

  const InAppMessageDisplay({
    super.key,
    required this.campaign,
    required this.onDismiss,
    required this.onPrimaryTap,
    required this.onSecondaryTap,
  });

  @override
  State<InAppMessageDisplay> createState() => _InAppMessageDisplayState();
}

class _InAppMessageDisplayState extends State<InAppMessageDisplay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _fadeAnim = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scaleAnim = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final campaign = widget.campaign;

    if (campaign.layout == InAppMessageLayout.topBanner) {
      return Align(
        alignment: Alignment.topCenter,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
            child: SlideTransition(
              position: _slideAnim,
              child: FadeTransition(
                opacity: _fadeAnim,
                child: Dismissible(
                  key: ValueKey('banner-dismiss-${campaign.id}'),
                  direction: DismissDirection.up,
                  onDismissed: (_) => widget.onDismiss(),
                  child: _buildTopBanner(context, campaign),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // Scrim backdrop
          FadeTransition(
            opacity: _fadeAnim,
            child: GestureDetector(
              onTap: widget.onDismiss,
              child: Container(
                color: Colors.black.withValues(alpha: 0.56),
              ),
            ),
          ),
          Center(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: ScaleTransition(
                    scale: _scaleAnim,
                    child: _buildCenteredLayout(context, campaign),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCenteredLayout(BuildContext context, InAppMessageCampaign campaign) {
    switch (campaign.layout) {
      case InAppMessageLayout.imageOnly:
        return _buildImageOnly(context, campaign);
      case InAppMessageLayout.modal:
        return _buildModal(context, campaign);
      case InAppMessageLayout.card:
      case InAppMessageLayout.topBanner:
        return _buildCard(context, campaign);
    }
  }

  Widget _buildCard(BuildContext context, InAppMessageCampaign campaign) {
    final orientation = MediaQuery.of(context).orientation;
    final imageUrl = campaign.imageForOrientation(orientation);
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final isLandscape = orientation == Orientation.landscape;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isLandscape ? 580 : 380,
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      child: Material(
        color: campaign.backgroundColor,
        elevation: 18,
        shadowColor: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (isLandscape && hasImage)
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 220,
                    child: _buildNetworkImage(imageUrl, fit: BoxFit.cover),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: _buildTextAndButtons(campaign),
                    ),
                  ),
                ],
              )
            else
              SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasImage)
                      AspectRatio(
                        aspectRatio: 3 / 2,
                        child: _buildNetworkImage(imageUrl, fit: BoxFit.cover),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                      child: _buildTextAndButtons(campaign),
                    ),
                  ],
                ),
              ),
            _buildCloseBadge(campaign),
          ],
        ),
      ),
    );
  }

  Widget _buildModal(BuildContext context, InAppMessageCampaign campaign) {
    final orientation = MediaQuery.of(context).orientation;
    final imageUrl = campaign.imageForOrientation(orientation);
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 360,
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      child: Material(
        color: campaign.backgroundColor,
        elevation: 20,
        shadowColor: Colors.black.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasImage) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: SizedBox(
                        height: 150,
                        width: double.infinity,
                        child: _buildNetworkImage(imageUrl, fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    campaign.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: campaign.textColor,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                  if (campaign.body != null && campaign.body!.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      campaign.body!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: campaign.textColor.withValues(alpha: 0.84),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        height: 1.55,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (campaign.primaryButtonText != null &&
                      campaign.primaryButtonText!.trim().isNotEmpty)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: widget.onPrimaryTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: campaign.primaryButtonColor,
                          foregroundColor: campaign.primaryButtonTextColor,
                          minimumSize: const Size.fromHeight(48),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          campaign.primaryButtonText!,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  if (campaign.secondaryButtonText != null &&
                      campaign.secondaryButtonText!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: widget.onSecondaryTap,
                      style: TextButton.styleFrom(
                        foregroundColor: campaign.textColor.withValues(alpha: 0.78),
                      ),
                      child: Text(
                        campaign.secondaryButtonText!,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _buildCloseBadge(campaign),
          ],
        ),
      ),
    );
  }

  Widget _buildImageOnly(BuildContext context, InAppMessageCampaign campaign) {
    final orientation = MediaQuery.of(context).orientation;
    final imageUrl = campaign.imageForOrientation(orientation);
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: orientation == Orientation.landscape ? 460 : 360,
        maxHeight: MediaQuery.of(context).size.height * 0.78,
      ),
      child: Material(
        color: campaign.backgroundColor,
        elevation: 22,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            InkWell(
              onTap: campaign.primaryActionType != 'none'
                  ? widget.onPrimaryTap
                  : widget.onDismiss,
              child: hasImage
                  ? _buildNetworkImage(
                      imageUrl,
                      fit: BoxFit.contain,
                      width: double.infinity,
                    )
                  : Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          campaign.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: campaign.textColor,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
            ),
            _buildCloseBadge(campaign, forceDarkCircle: true),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBanner(BuildContext context, InAppMessageCampaign campaign) {
    final orientation = MediaQuery.of(context).orientation;
    final imageUrl = campaign.imageForOrientation(orientation);
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Material(
        color: campaign.backgroundColor,
        elevation: 12,
        shadowColor: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: (campaign.primaryActionType != 'none' &&
                  campaign.primaryActionValue != null &&
                  campaign.primaryActionValue!.isNotEmpty)
              ? widget.onPrimaryTap
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                if (hasImage) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: _buildNetworkImage(imageUrl, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        campaign.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: campaign.textColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      if (campaign.body != null && campaign.body!.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          campaign.body!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: campaign.textColor.withValues(alpha: 0.8),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (campaign.primaryButtonText != null &&
                    campaign.primaryButtonText!.trim().isNotEmpty) ...[
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: widget.onPrimaryTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: campaign.primaryButtonColor,
                      foregroundColor: campaign.primaryButtonTextColor,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      campaign.primaryButtonText!,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                IconButton(
                  onPressed: widget.onDismiss,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: campaign.textColor.withValues(alpha: 0.65),
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextAndButtons(InAppMessageCampaign campaign) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 28),
          child: Text(
            campaign.title,
            style: TextStyle(
              color: campaign.textColor,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        ),
        if (campaign.body != null && campaign.body!.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            campaign.body!,
            style: TextStyle(
              color: campaign.textColor.withValues(alpha: 0.84),
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.55,
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (campaign.secondaryButtonText != null &&
                campaign.secondaryButtonText!.trim().isNotEmpty) ...[
              TextButton(
                onPressed: widget.onSecondaryTap,
                style: TextButton.styleFrom(
                  foregroundColor: campaign.textColor.withValues(alpha: 0.78),
                ),
                child: Text(
                  campaign.secondaryButtonText!,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
            ],
            if (campaign.primaryButtonText != null &&
                campaign.primaryButtonText!.trim().isNotEmpty)
              FilledButton(
                onPressed: widget.onPrimaryTap,
                style: FilledButton.styleFrom(
                  backgroundColor: campaign.primaryButtonColor,
                  foregroundColor: campaign.primaryButtonTextColor,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  campaign.primaryButtonText!,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildCloseBadge(InAppMessageCampaign campaign, {bool forceDarkCircle = false}) {
    final bg = forceDarkCircle
        ? Colors.black.withValues(alpha: 0.55)
        : campaign.textColor.withValues(alpha: 0.12);
    final fg = forceDarkCircle ? Colors.white : campaign.textColor;

    return PositionedDirectional(
      top: 10,
      end: 10,
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: widget.onDismiss,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(Icons.close_rounded, size: 18, color: fg),
          ),
        ),
      ),
    );
  }

  Widget _buildNetworkImage(
    String url, {
    required BoxFit fit,
    double? width,
  }) {
    return CachedNetworkImage(
      imageUrl: url,
      width: width,
      fit: fit,
      placeholder: (context, _) => Container(
        color: Colors.black.withValues(alpha: 0.05),
        alignment: Alignment.center,
        child: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      errorWidget: (context, _, _) => Container(
        color: Colors.black.withValues(alpha: 0.06),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(16),
        child: const Icon(Icons.image_not_supported_outlined, size: 30),
      ),
    );
  }
}
