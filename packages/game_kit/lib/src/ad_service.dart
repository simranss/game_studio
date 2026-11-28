import 'dart:async' show Completer;

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'config.dart';
import 'platform.dart';
import 'premium_service.dart';
import 'progress_repository.dart';

/// All advertising goes through here. Every public method is safe to call
/// on any platform and for premium users — it simply does nothing.
class AdService {
  final GameConfig config;
  final PremiumService premium;
  final ProgressRepository repo;

  AdService(this.config, this.premium, this.repo);

  bool _ready = false;
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;

  bool get enabled => Capabilities.ads && _ready && !premium.isPremium;

  Future<void> init() async {
    if (!Capabilities.ads) return;

    await _gatherConsent();
    if (!await ConsentInformation.instance.canRequestAds()) return;

    await MobileAds.instance.initialize();
    _ready = true;
    _loadInterstitial();
    _loadRewarded();
  }

  /// EU/UK users must see Google's consent form (UMP) before any ad loads.
  Future<void> _gatherConsent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () =>
          ConsentForm.loadAndShowConsentFormIfRequired((_) => done.complete()),
      (_) => done.complete(),
    );
    return done.future;
  }

  void _loadInterstitial() {
    InterstitialAd.load(
      adUnitId: config.interstitialAdUnit,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (_) => _interstitial = null,
      ),
    );
  }

  void _loadRewarded() {
    RewardedAd.load(
      adUnitId: config.rewardedAdUnit,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewarded = ad,
        onAdFailedToLoad: (_) => _rewarded = null,
      ),
    );
  }

  /// Call after every finished game. Shows an ad only if enough games
  /// have passed AND enough time has passed: players hate ad spam.
  Future<void> onGameFinished() async {
    if (!enabled) return;
    final count = await repo.getInt('ads.gamesSinceAd') + 1;
    await repo.setInt('ads.gamesSinceAd', count);
    final last = DateTime.fromMillisecondsSinceEpoch(
      await repo.getInt('ads.lastInterstitial'),
    );
    final cooled =
        DateTime.now().difference(last) >= config.interstitialCooldown;
    final ad = _interstitial;
    if (count < config.gamesBetweenInterstitials || !cooled || ad == null) {
      return;
    }

    _interstitial = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _loadInterstitial();
      },
    );
    await ad.show();
    await repo.setInt('ads.gamesSinceAd', 0);
    await repo.setInt(
      'ads.lastInterstitial',
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  bool get rewardedReady => enabled && _rewarded != null;

  /// Returns true if the user watched the ad to the end (or is premium:
  /// paying users get rewards for free).
  Future<bool> showRewarded() async {
    if (premium.isPremium) return true;
    final ad = _rewarded;
    if (!enabled || ad == null) return false;
    _rewarded = null;
    final earned = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadRewarded();
        if (!earned.isCompleted) earned.complete(false);
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _loadRewarded();
        if (!earned.isCompleted) earned.complete(false);
      },
    );
    await ad.show(
      onUserEarnedReward: (_, _) {
        if (!earned.isCompleted) earned.complete(true);
      },
    );
    return earned.future;
  }
}

/// A banner that sizes itself to the screen width and disappears for
/// premium users or unsupported platforms.
class BannerSlot extends StatefulWidget {
  final AdService ads;
  const BannerSlot({super.key, required this.ads});

  @override
  State<BannerSlot> createState() => _BannerSlotState();
}

class _BannerSlotState extends State<BannerSlot> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ad == null && widget.ads.enabled) _load();
  }

  Future<void> _load() async {
    final width = MediaQuery.sizeOf(context).width.truncate();
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (size == null || !mounted) return;
    _ad = BannerAd(
      adUnitId: widget.ads.config.bannerAdUnit,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => setState(() => _loaded = true),
        onAdFailedToLoad: (ad, _) => ad.dispose(),
      ),
    )..load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ads.premium,
      builder: (context, _) {
        final ad = _ad;
        if (!_loaded || ad == null || widget.ads.premium.isPremium) {
          return const SizedBox.shrink();
        }
        return SafeArea(
          top: false,
          child: SizedBox(
            width: ad.size.width.toDouble(),
            height: ad.size.height.toDouble(),
            child: AdWidget(ad: ad),
          ),
        );
      },
    );
  }
}
