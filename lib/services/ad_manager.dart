import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Provides the global AdManager instance
final adManagerProvider = Provider<AdManager>((ref) {
  return AdManager();
});

class AdManager {
  // ⚠️ PRODUCTION REQUIRED — Replace with real AdMob unit IDs before launch
  // Get real IDs from: https://admob.google.com → Apps → Ad units
  final String _bannerAdUnitId = 'ca-app-pub-3940256099942544/6300978111';
  final String _interstitialAdUnitId = 'ca-app-pub-3940256099942544/1033173712';

  InterstitialAd? _interstitialAd;
  bool _isInterstitialAdReady = false;

  // Track consecutive egg logs to show interstitial every 5 times
  int _eggLogCount = 0;

  Future<void> init() async {
    if (kIsWeb) return;
    await MobileAds.instance.initialize();
    _loadInterstitialAd();
  }

  void _loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isInterstitialAdReady = true;

          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              _isInterstitialAdReady = false;
              _loadInterstitialAd(); // Load the next one
            },
            onAdFailedToShowFullScreenContent: (ad, err) {
              ad.dispose();
              _isInterstitialAdReady = false;
              _loadInterstitialAd();
            },
          );
        },
        onAdFailedToLoad: (err) {
          _isInterstitialAdReady = false;
          _interstitialAd = null;
        },
      ),
    );
  }

  /// Call this when a non-premium user saves an egg log.
  /// Shows the interstitial ad on the 5th log.
  void incrementLogAndShowInterstitialIfReady() {
    _eggLogCount++;
    if (_eggLogCount >= 5) {
      if (_isInterstitialAdReady && _interstitialAd != null) {
        _interstitialAd!.show();
        _eggLogCount = 0; // Reset counter
      }
    }
  }

  /// Returns a Banner Ad to be embedded into the UI.
  BannerAd? createBannerAd() {
    if (kIsWeb) return null;
    return BannerAd(
      adUnitId: _bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {},
        onAdFailedToLoad: (ad, err) {
          ad.dispose();
        },
      ),
    )..load();
  }
}
