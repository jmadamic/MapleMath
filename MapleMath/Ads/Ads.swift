import GoogleMobileAds
import SwiftUI

/// Google AdMob, set up for an app children use:
/// child age treatment (COPPA child-directed + GDPR under age of consent), G-rated ads only,
/// and no App Tracking Transparency prompt, so ads are never personalised.
enum Ads {
    /// True when ads should not show: the `-hideAds YES` launch argument (screenshots, UI testing).
    static var hidden: Bool { UserDefaults.standard.bool(forKey: "hideAds") }

    /// Banner ad unit from Info.plist (`ADMOB_BANNER_ID` in project.yml).
    static var bannerUnitID: String {
        Bundle.main.object(forInfoDictionaryKey: "MapleMathBannerAdUnitID") as? String ?? ""
    }

    @MainActor
    static func start() {
        guard !hidden else { return }
        let config = MobileAds.shared.requestConfiguration
        // Child age treatment: replaces the old child-directed (COPPA) and
        // under-age-of-consent (GDPR) tags; no personalised ads or remarketing.
        config.ageRestrictedTreatment = .child
        config.maxAdContentRating = .general
        MobileAds.shared.start()
    }
}

/// An anchored adaptive banner that fills the available width. It takes no space
/// until an ad has loaded, and collapses again if loading fails (e.g. offline).
struct AdBanner: View {
    @State private var loadedHeight: CGFloat = 0

    var body: some View {
        if Ads.hidden || Ads.bannerUnitID.isEmpty {
            EmptyView()
        } else {
            GeometryReader { proxy in
                BannerContainer(width: proxy.size.width, loadedHeight: $loadedHeight)
            }
            .frame(height: loadedHeight)
            .frame(maxWidth: .infinity)
            .background(Theme.paper)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Advertisement")
        }
    }
}

private struct BannerContainer: UIViewRepresentable {
    let width: CGFloat
    @Binding var loadedHeight: CGFloat

    func makeCoordinator() -> Coordinator { Coordinator(loadedHeight: $loadedHeight) }

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView()
        banner.adUnitID = Ads.bannerUnitID
        banner.delegate = context.coordinator
        return banner
    }

    func updateUIView(_ banner: BannerView, context: Context) {
        guard width > 0, context.coordinator.loadedWidth != width else { return }
        context.coordinator.loadedWidth = width
        // Full width, but capped at a standard banner height (60 pt phone, 90 pt
        // wide iPad) so it never crowds the screen; the "large" anchored size runs to 150 pt.
        banner.adSize = inlineAdaptiveBanner(width: width, maxHeight: width >= 728 ? 90 : 60)
        banner.load(Request())
    }

    final class Coordinator: NSObject, BannerViewDelegate {
        var loadedWidth: CGFloat = 0
        @Binding var loadedHeight: CGFloat

        init(loadedHeight: Binding<CGFloat>) { _loadedHeight = loadedHeight }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            loadedHeight = bannerView.adSize.size.height
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            loadedHeight = 0
        }
    }
}
