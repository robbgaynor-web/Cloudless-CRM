// ============================================================================
// WBIMarketing.swift
// Universal WBI Marketing Widget - Drop into any WBI app
// ============================================================================
//
// USAGE:
// 1. Add this file to your Xcode project
// 2. Set WBIMarketing.currentAppId = "yourappid" in your App init
// 3. Add WBIMarketingSection() to your Settings view (light theme apps)
//    — or build your own dark variant using WBIAppListView directly
// 4. Optionally add WBIAdBannerView() for a rotating ad banner
// 5. Add WBITipJarRow() for a tip jar (requires 3 consumable IAPs in App Store Connect)
//
// GOLD VERSION - Jan 29, 2026
// Contains: Config, Settings Section, App List, App Store View,
//           Ad Banner, Tip Jar, Color Hex Extension
// ============================================================================

import SwiftUI
import StoreKit

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// ============================================================================
// MARK: - CONFIGURATION & DATA
// ============================================================================

struct WBIMarketing {
    /// Set this to your app's ID (must match an id in the apps array)
    static var currentAppId: String = "cloudlesstime"

    /// URL for fetching apps list
    static let appsJsonURL = "https://vibinlabs.com/wbi/apps.json"

    /// Fallback apps if network fails
    static let fallbackApps: [WBIAppInfo] = [
        WBIAppInfo(
            id: "wackyweather",
            name: "Wacky Weather",
            tagline: "Weather with personality",
            appStoreId: "6758303642",
            iconName: "sun.max.fill",
            iconColor: "#FFD700"
        ),
        WBIAppInfo(
            id: "subscriptionkiller",
            name: "Subscription Killer",
            tagline: "Kill unwanted subscriptions",
            appStoreId: "6757887060",
            iconName: "xmark.circle.fill",
            iconColor: "#E74C3C"
        ),
        WBIAppInfo(
            id: "mynextshow",
            name: "My Next Show",
            tagline: "Track your favorite TV shows",
            appStoreId: "0000000000",
            iconName: "tv.fill",
            iconColor: "#00C853"
        ),
        WBIAppInfo(
            id: "sportspage",
            name: "Sports Page",
            tagline: "Your daily sports schedule",
            appStoreId: "0000000000",
            iconName: "newspaper.fill",
            iconColor: "#C41E3A"
        )
    ]

    /// Fetch apps from remote JSON
    static func fetchApps() async -> WBIMarketingData {
        guard let url = URL(string: appsJsonURL) else {
            return WBIMarketingData(version: 1, dynamicMessage: "", apps: fallbackApps)
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(WBIMarketingResponse.self, from: data)

            let apps = decoded.apps.map { app in
                WBIAppInfo(
                    id: app.id,
                    name: app.name,
                    tagline: app.tagline,
                    appStoreId: app.appStoreId,
                    iconName: app.iconName,
                    iconColor: app.iconColor
                )
            }

            return WBIMarketingData(
                version: decoded.version,
                dynamicMessage: decoded.dynamicMessage ?? "",
                apps: apps
            )
        } catch {
            print("WBIMarketing: Failed to fetch apps - \(error.localizedDescription)")
            return WBIMarketingData(version: 1, dynamicMessage: "", apps: fallbackApps)
        }
    }

    /// Get apps excluding the current app
    static func getOtherApps(from data: WBIMarketingData) -> [WBIAppInfo] {
        data.apps.filter { $0.id != currentAppId }
    }

    /// Request App Store review (callable from any file without importing StoreKit)
    @MainActor static func requestReview() {
        #if os(iOS)
        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            if #available(iOS 18.0, *) {
                AppStore.requestReview(in: scene)
            } else {
                SKStoreReviewController.requestReview(in: scene)
            }
        }
        #elseif os(macOS)
        SKStoreReviewController.requestReview()
        #endif
    }
}

// JSON response structure
struct WBIMarketingResponse: Codable {
    let version: Int
    let dynamicMessage: String?
    let apps: [WBIAppResponse]
}

struct WBIAppResponse: Codable {
    let id: String
    let name: String
    let tagline: String
    let appStoreId: String
    let iconName: String
    let iconColor: String
}

// Marketing data structure
struct WBIMarketingData {
    let version: Int
    let dynamicMessage: String
    let apps: [WBIAppInfo]
}

struct WBIAppInfo: Identifiable {
    let id: String
    let name: String
    let tagline: String
    let appStoreId: String
    let iconName: String
    let iconColor: String

    var iconColorValue: Color {
        Color(hex: iconColor)
    }
}

// ============================================================================
// MARK: - SETTINGS SECTION VIEW (Light Theme)
// ============================================================================

struct WBIMarketingSection: View {
    @State private var showAppList = false

    var body: some View {
        Section {
            // Rate This App
            Button(action: rateApp) {
                HStack(spacing: 12) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.yellow)
                        .frame(width: 32)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(LocalizedStringKey("Rate This App"))
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.primary)
                        Text(LocalizedStringKey("Help us with a review!"))
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                }
            }

            // More Apps
            Button(action: { showAppList = true }) {
                HStack(spacing: 12) {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 20))
                        .foregroundColor(Color(hex: "3D8FEB"))
                        .frame(width: 32)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(LocalizedStringKey("More Apps from WBI"))
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.primary)
                        Text(LocalizedStringKey("Check out our other apps"))
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                }
            }
        } header: {
            Text(LocalizedStringKey("Wheel Barrow Industries"))
        }
        .sheet(isPresented: $showAppList) {
            WBIAppListView()
        }
    }

    private func rateApp() {
        #if os(iOS)
        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            if #available(iOS 18.0, *) {
                AppStore.requestReview(in: scene)
            } else {
                SKStoreReviewController.requestReview(in: scene)
            }
        }
        #elseif os(macOS)
        SKStoreReviewController.requestReview()
        #endif
    }
}

// ============================================================================
// MARK: - APP LIST MODAL
// ============================================================================

struct WBIAppListView: View {
    @Environment(\.dismiss) var dismiss
    @State private var selectedAppStoreId: String?
    @State private var marketingData: WBIMarketingData?
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let data = marketingData {
                    let apps = WBIMarketing.getOtherApps(from: data)

                    if apps.isEmpty {
                        Text("No other apps available")
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        List {
                            // Dynamic message if available
                            if !data.dynamicMessage.isEmpty {
                                Section {
                                    Text(data.dynamicMessage)
                                        .font(.system(size: 14))
                                        .foregroundColor(.secondary)
                                }
                            }

                            Section {
                                ForEach(apps) { app in
                                    Button(action: {
                                        selectedAppStoreId = app.appStoreId
                                    }) {
                                        HStack(spacing: 14) {
                                            // App Icon
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 12)
                                                    .fill(app.iconColorValue.gradient)
                                                    .frame(width: 50, height: 50)

                                                Image(systemName: app.iconName)
                                                    .font(.system(size: 24))
                                                    .foregroundColor(.white)
                                            }

                                            // App Info
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(app.name)
                                                    .font(.system(size: 17, weight: .semibold))
                                                    .foregroundColor(.primary)

                                                Text(app.tagline)
                                                    .font(.system(size: 14))
                                                    .foregroundColor(.secondary)
                                            }

                                            Spacer()

                                            // Get Button
                                            Text("GET")
                                                .font(.system(size: 14, weight: .bold))
                                                .foregroundColor(Color(hex: "3D8FEB"))
                                                .padding(.horizontal, 16)
                                                .padding(.vertical, 6)
                                                .background(Color(hex: "3D8FEB").opacity(0.15))
                                                .cornerRadius(15)
                                        }
                                        .padding(.vertical, 6)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("More from WBI")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .fullScreenCover(item: Binding(
                get: { selectedAppStoreId.map { WBIAppStoreItem(id: $0) } },
                set: { selectedAppStoreId = $0?.id }
            )) { item in
                WBIAppStoreProductView(appStoreId: item.id)
            }
            #elseif os(macOS)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onChange(of: selectedAppStoreId) { _, newValue in
                if let appStoreId = newValue {
                    // On macOS, open the App Store URL directly
                    if let url = URL(string: "macappstore://itunes.apple.com/app/id\(appStoreId)") {
                        NSWorkspace.shared.open(url)
                    }
                    selectedAppStoreId = nil
                }
            }
            #endif
            .task {
                isLoading = true
                marketingData = await WBIMarketing.fetchApps()
                isLoading = false
            }
        }
    }
}

// Helper for fullScreenCover item binding
struct WBIAppStoreItem: Identifiable {
    let id: String
}

// ============================================================================
// MARK: - APP STORE PRODUCT VIEW (iOS only)
// ============================================================================

#if os(iOS)
struct WBIAppStoreProductView: UIViewControllerRepresentable {
    let appStoreId: String
    @Environment(\.dismiss) var dismiss

    func makeUIViewController(context: Context) -> UIViewController {
        let hostVC = WBIAppStoreHostController()
        hostVC.appStoreId = appStoreId
        hostVC.onDismiss = { dismiss() }
        return hostVC
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

class WBIAppStoreHostController: UIViewController, SKStoreProductViewControllerDelegate {
    var appStoreId: String = ""
    var onDismiss: (() -> Void)?
    private var storeVC: SKStoreProductViewController?

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        // Only present once
        guard storeVC == nil else { return }

        let vc = SKStoreProductViewController()
        vc.delegate = self
        storeVC = vc

        vc.loadProduct(withParameters: [
            SKStoreProductParameterITunesItemIdentifier: appStoreId
        ]) { [weak self] success, error in
            if !success {
                print("WBIMarketing: Failed to load App Store product - \(error?.localizedDescription ?? "unknown")")
                DispatchQueue.main.async {
                    self?.onDismiss?()
                }
            }
        }

        present(vc, animated: true)
    }

    func productViewControllerDidFinish(_ viewController: SKStoreProductViewController) {
        viewController.dismiss(animated: true) { [weak self] in
            self?.onDismiss?()
        }
    }
}
#endif

// ============================================================================
// MARK: - DYNAMIC AD BANNER SYSTEM
// ============================================================================

// Ad banner reuses the same apps.json data - just uses tagline as promo text
// This way you only need to maintain one JSON file

extension WBIMarketing {
    /// Fetch ads from the same apps.json (reuses existing data)
    static func fetchAdsFromApps() async -> [WBIAppInfo] {
        let data = await fetchApps()
        let apps = getOtherApps(from: data)
        print("Ad Banner fetched \(apps.count) apps from JSON: \(apps.map { $0.name })")
        return apps
    }
}

// ============================================================================
// MARK: - AD BANNER VIEW
// ============================================================================

struct WBIAdBannerView: View {
    @State private var marketingData: WBIMarketingData?
    @State private var currentAdIndex: Int = 0
    @State private var selectedAppStoreId: String?
    @State private var timer: Timer?

    private let rotationInterval: TimeInterval = 5.0

    // Slightly darker/warmer than newsprint (#F5F1E8) for contrast
    private let adBackgroundColor = Color(red: 0.92, green: 0.88, blue: 0.82)

    var body: some View {
        Group {
            if let data = marketingData {
                let apps = WBIMarketing.getOtherApps(from: data)
                if !apps.isEmpty {
                    adBannerContent(apps: apps)
                }
            } else {
                Color.clear.frame(height: 44)
            }
        }
        .task {
            marketingData = await WBIMarketing.fetchApps()
            startTimer()
        }
        .onDisappear {
            timer?.invalidate()
        }
        #if os(iOS)
        .fullScreenCover(item: Binding(
            get: { selectedAppStoreId.map { WBIAppStoreItem(id: $0) } },
            set: { selectedAppStoreId = $0?.id }
        )) { item in
            WBIAppStoreProductView(appStoreId: item.id)
        }
        #elseif os(macOS)
        .onChange(of: selectedAppStoreId) { _, newValue in
            if let appStoreId = newValue {
                if let url = URL(string: "macappstore://itunes.apple.com/app/id\(appStoreId)") {
                    NSWorkspace.shared.open(url)
                }
                selectedAppStoreId = nil
            }
        }
        #endif
    }

    @ViewBuilder
    private func adBannerContent(apps: [WBIAppInfo]) -> some View {
        let app = apps[currentAdIndex % apps.count]

        Button(action: {
            selectedAppStoreId = app.appStoreId
        }) {
            HStack(spacing: 10) {
                // App Icon (smaller)
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(app.iconColorValue.gradient)
                        .frame(width: 32, height: 32)

                    Image(systemName: app.iconName)
                        .font(.system(size: 16))
                        .foregroundColor(.white)
                }

                // Ad content - uses tagline from apps.json
                VStack(alignment: .leading, spacing: 1) {
                    Text(app.name.uppercased())
                        .font(.system(size: 11, weight: .bold, design: .serif))
                        .foregroundColor(.black)

                    Text(app.tagline)
                        .font(.system(size: 10, weight: .regular, design: .serif))
                        .foregroundColor(.black.opacity(0.7))
                        .lineLimit(1)
                }

                Spacer()

                // GET button (smaller)
                Text("GET")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.black)
                    .cornerRadius(4)

                // Page indicators (inline)
                if apps.count > 1 {
                    HStack(spacing: 3) {
                        ForEach(0..<apps.count, id: \.self) { index in
                            Circle()
                                .fill(index == currentAdIndex % apps.count ? Color.black : Color.black.opacity(0.3))
                                .frame(width: 4, height: 4)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(adBackgroundColor)
        }
        .buttonStyle(.plain)
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: rotationInterval, repeats: true) { _ in
            withAnimation(.easeInOut(duration: 0.3)) {
                currentAdIndex += 1
            }
        }
    }
}

// ============================================================================
// MARK: - TIP JAR
// ============================================================================

// Single row in settings -> opens sheet with 3 tip tiers.
// Consumable IAPs: {currentAppId}.tip.small, .tip.medium, .tip.large
// Create 3 Consumable IAPs per app in App Store Connect with those IDs.
// Drop WBITipJarRow() into any settings List/Form.

struct WBITipJarRow: View {
    @State private var showTipSheet = false
    @State private var showThankYou = false

    var body: some View {
        Button(action: { showTipSheet = true }) {
            HStack(spacing: 12) {
                Text("\u{1F49C}")
                    .font(.system(size: 20))
                    .frame(width: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey("Tip Jar"))
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.primary)
                    Text(LocalizedStringKey("Support development"))
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
            }
        }
        .sheet(isPresented: $showTipSheet) {
            WBITipJarSheet(showThankYou: $showThankYou)
        }
        .alert("Thank You!", isPresented: $showThankYou) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your generosity helps us keep building great apps. We really appreciate it!")
        }
    }
}

// ============================================================================
// MARK: - TIP JAR SHEET
// ============================================================================

struct WBITipJarSheet: View {
    @Environment(\.dismiss) var dismiss
    @Binding var showThankYou: Bool
    @State private var products: [Product] = []
    @State private var isLoading = true
    @State private var purchaseError: String?
    @State private var showError = false

    private static let tipTiers: [(suffix: String, emoji: String, label: String, subtitle: String)] = [
        ("tip.small",  "\u{2615}", "Coffee",      "A little pick-me-up"),
        ("tip.medium", "\u{1F355}", "Pizza",       "Now we're talking"),
        ("tip.large",  "\u{1F680}", "Rocket Fuel", "To the moon!")
    ]

    private var productIds: [String] {
        Self.tipTiers.map { "\(WBIMarketing.currentAppId).\($0.suffix)" }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Header
                VStack(spacing: 12) {
                    Text("\u{1F49C}")
                        .font(.system(size: 50))

                    Text("Tip Jar")
                        .font(.system(size: 28, weight: .bold))

                    Text("Help fund the Software Reformation. This app is on us! Tip if you feel so inclined.")
                        .font(.system(size: 15))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .padding(.top, 30)
                .padding(.bottom, 24)

                // Tip options
                if isLoading {
                    Spacer()
                    ProgressView()
                    Spacer()
                } else if products.isEmpty {
                    Spacer()
                    Text("Tip Jar unavailable")
                        .font(.system(size: 15))
                        .foregroundColor(.secondary)
                    Spacer()
                } else {
                    VStack(spacing: 12) {
                        ForEach(sortedProducts, id: \.id) { product in
                            let tier = Self.tipTiers.first { product.id.hasSuffix($0.suffix) }
                            Button(action: { Task { await purchase(product) } }) {
                                HStack(spacing: 14) {
                                    Text(tier?.emoji ?? "\u{1F4B0}")
                                        .font(.system(size: 32))
                                        .frame(width: 44)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tier?.label ?? product.displayName)
                                            .font(.system(size: 17, weight: .semibold))
                                            .foregroundColor(.primary)
                                        Text(tier?.subtitle ?? "Leave a tip")
                                            .font(.system(size: 13))
                                            .foregroundColor(.secondary)
                                    }

                                    Spacer()

                                    Text(product.displayPrice)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 8)
                                        .background(Color(hex: "3D8FEB"))
                                        .cornerRadius(20)
                                }
                                .padding(16)
                                #if os(iOS)
                                .background(Color(.secondarySystemGroupedBackground))
                                #elseif os(macOS)
                                .background(Color(.controlBackgroundColor))
                                #endif
                                .cornerRadius(14)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)

                    Spacer()
                }
            }
            #if os(iOS)
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            #elseif os(macOS)
            .background(Color(.windowBackgroundColor))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            #endif
            .task {
                await loadProducts()
            }
            .alert("Purchase Error", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(purchaseError ?? "Something went wrong. Please try again.")
            }
        }
    }

    private var sortedProducts: [Product] {
        products.sorted { a, b in
            let aIndex = Self.tipTiers.firstIndex { a.id.hasSuffix($0.suffix) } ?? 99
            let bIndex = Self.tipTiers.firstIndex { b.id.hasSuffix($0.suffix) } ?? 99
            return aIndex < bIndex
        }
    }

    private func loadProducts() async {
        isLoading = true
        do {
            products = try await Product.products(for: productIds)
        } catch {
            print("WBIMarketing: Failed to load tip products - \(error.localizedDescription)")
        }
        isLoading = false
    }

    private func purchase(_ product: Product) async {
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    dismiss()
                    // Small delay so sheet dismisses before alert shows
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    showThankYou = true
                case .unverified:
                    purchaseError = "Purchase could not be verified."
                    showError = true
                }
            case .userCancelled:
                break
            case .pending:
                break
            @unknown default:
                break
            }
        } catch {
            purchaseError = error.localizedDescription
            showError = true
        }
    }
}

// Color(hex:) is defined in CloudlessTimeApp.swift — not duplicated here
