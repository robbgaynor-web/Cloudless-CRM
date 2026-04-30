// ============================================================================
// Views.swift
// Cloudless CRM — All SwiftUI Views
// ============================================================================
//
// Contains every view in the application organized by section:
//   - ContentView & Navigation Shell
//   - Today View
//   - Contacts Views
//   - Activity Views
//   - Reminder Views
//   - Pipeline / Sales Outlook Views
//   - Calendar Views
//   - Reports Views
//   - Settings Views
//   - Business & Product Views
//   - Import / Export Views
//   - Global Search
//   - Shared UI Components
//
// ============================================================================

import SwiftUI
import Contacts
import UniformTypeIdentifiers

#if os(iOS)
import UIKit
#endif

// ============================================================================
// MARK: - CONTENT VIEW (Root)
// ============================================================================

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showSplash = true

    var body: some View {
        ZStack {
            if sizeClass == .compact {
                CompactLayout()
            } else {
                WideLayout()
            }

            if showSplash {
                SplashOverlay()
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            withAnimation(.easeOut(duration: 0.5)) { showSplash = false }
                        }
                    }
            }
        }
    }
}

// MARK: - Wide Layout (iPad Landscape / macOS)

struct WideLayout: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState
        NavigationSplitView {
            SidebarView()
                .frame(minWidth: PlatformUtilities.sidebarWidth)
        } detail: {
            mainContent
                .toolbar {
                    ToolbarItem(placement: .automatic) {
                        Button {
                            appState.showingGlobalSearch = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                        }
                        .keyboardShortcut("f", modifiers: .command)
                        .help("Search (Cmd+F)")
                    }
                }
                .sheet(isPresented: $state.showingGlobalSearch) {
                    GlobalSearchView()
                }
        }
        #if os(macOS)
        .frame(minWidth: 1000, minHeight: 650)
        #endif
    }

    @ViewBuilder
    private var mainContent: some View {
        switch appState.selectedTab {
        case .today:    TodayView()
        case .contacts: ContactsView()
        case .pipeline: PipelineView()
        case .calendar: CalendarMainView()
        case .reports:  ReportsView()
        case .settings: SettingsView()
        }
    }
}

// MARK: - Compact Layout (iPad Portrait)

struct CompactLayout: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState
        TabView(selection: $state.selectedTab) {
            TodayView().tabItem { Label("Today", systemImage: "star.fill") }.tag(NavigationTab.today)
            ContactsView().tabItem { Label("Contacts", systemImage: "person.2.fill") }.tag(NavigationTab.contacts)
            PipelineView().tabItem { Label("Pipeline", systemImage: "chart.bar.fill") }.tag(NavigationTab.pipeline)
            CalendarMainView().tabItem { Label("Calendar", systemImage: "calendar") }.tag(NavigationTab.calendar)
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape.fill") }.tag(NavigationTab.settings)
        }
        .tint(.crmBlue)
    }
}

// ============================================================================
// MARK: - SIDEBAR VIEW
// ============================================================================

struct SidebarView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState
        VStack(spacing: 0) {
            // Logo / Title
            VStack(spacing: 4) {
                Image(systemName: "chart.bar.doc.horizontal.fill")
                    .font(.system(size: 32))
                    .foregroundColor(.crmYellow)
                Text("Cloudless CRM")
                    .font(.headline)
                    .foregroundColor(.white)
            }
            .padding(.vertical, 20)

            // Global Search Button
            Button {
                appState.showingGlobalSearch = true
            } label: {
                HStack {
                    Image(systemName: "magnifyingglass")
                    Text("Search")
                    Spacer()
                }
                .foregroundColor(.white.opacity(0.7))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.1))
                .cornerRadius(8)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.bottom, 12)

            // Navigation Items
            VStack(spacing: 4) {
                ForEach(NavigationTab.allCases) { tab in
                    SidebarItem(tab: tab, isSelected: appState.selectedTab == tab) {
                        appState.selectedTab = tab
                    }
                }
            }
            .padding(.horizontal, 8)

            Spacer()

            // Sync Status
            HStack {
                Circle()
                    .fill(syncStatusColor)
                    .frame(width: 8, height: 8)
                Text(CloudKitSyncEngine.shared.syncStatus.displayText)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.6))
            }
            .padding(.bottom, 16)
        }
        .background(
            LinearGradient(colors: [.crmBlue, .crmDarkBlue], startPoint: .top, endPoint: .bottom)
        )
        .sheet(isPresented: $state.showingGlobalSearch) {
            GlobalSearchView()
        }
    }

    private var syncStatusColor: Color {
        switch CloudKitSyncEngine.shared.syncStatus {
        case .synced: return .green
        case .syncing: return .yellow
        case .offline: return .gray
        case .error: return .red
        case .idle: return .white.opacity(0.5)
        }
    }
}

struct SidebarItem: View {
    let tab: NavigationTab
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: tab.sfSymbol)
                    .frame(width: 24)
                Text(tab.rawValue)
                    .fontWeight(isSelected ? .semibold : .regular)
                Spacer()
            }
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(isSelected ? Color.crmPink.opacity(0.6) : Color.clear)
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
    }
}

// ============================================================================
// MARK: - SPLASH OVERLAY
// ============================================================================

struct SplashOverlay: View {
    var body: some View {
        ZStack {
            Color.crmBlue
                .ignoresSafeArea()
            Image("SplashLogo")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 400)
                .padding(40)
        }
    }
}

// ============================================================================
// MARK: - TODAY VIEW
// ============================================================================

struct TodayView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showAllPending = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack {
                    VStack(alignment: .leading) {
                        Text("Today's Overview")
                            .font(.largeTitle.bold())
                            .foregroundColor(.crmTextOrange)
                        Text(CRMUtilities.displayString(from: Date()))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()

                    // Quick Actions
                    let qaCols = sizeClass == .compact
                        ? [GridItem(.flexible()), GridItem(.flexible())]
                        : [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
                    LazyVGrid(columns: qaCols, spacing: 8) {
                        QuickActionButton(title: "Add Contact", icon: "person.badge.plus", color: .crmBlue) {
                            appState.showingContactForm = true
                        }
                        QuickActionButton(title: "Log Activity", icon: "square.and.pencil", color: .crmPink) {
                            appState.showingActivityForm = true
                        }
                        QuickActionButton(title: "Set Reminder", icon: "bell.badge", color: .crmOrange) {
                            appState.showingReminderForm = true
                        }
                        QuickActionButton(title: "Create Deal", icon: "dollarsign.circle", color: .crmGreen) {
                            appState.showingOutlookForm = true
                        }
                    }
                }
                .padding(.horizontal)

                // Top 5 Pending Actions — compact
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Next Actions")
                            .font(.headline)
                            .foregroundColor(.crmTextOrange)
                        Spacer()
                        if appState.allPendingActions.count > 5 {
                            Button {
                                withAnimation { showAllPending.toggle() }
                            } label: {
                                Text(showAllPending ? "Top 5" : "All \(appState.allPendingActions.count)")
                                    .font(.caption2.bold())
                                    .foregroundColor(.crmBlue)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if appState.topPendingActions.isEmpty {
                        Text("No pending actions")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.vertical, 8)
                    } else {
                        let items = showAllPending ? appState.allPendingActions : appState.topPendingActions
                        ForEach(items) { reminder in
                            CompactReminderRow(reminder: reminder)
                        }
                    }
                }
                .padding(12)
                .background(Color.white)
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.05), radius: 3, y: 1)
                .padding(.horizontal)

                // Pipeline Summary
                let cardCols = sizeClass == .compact
                    ? [GridItem(.flexible()), GridItem(.flexible())]
                    : [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
                LazyVGrid(columns: cardCols, spacing: 12) {
                    SummaryCard(title: "Open Deals", value: "\(appState.openDealsCount)", icon: "chart.bar.fill", color: .crmBlue)
                    SummaryCard(title: "Pipeline Value", value: CRMUtilities.formatCurrency(appState.totalPipelineValue), icon: "dollarsign.circle.fill", color: .crmGreen)
                    SummaryCard(title: "Total Contacts", value: "\(appState.contacts.count)", icon: "person.2.fill", color: .crmPink)
                    SummaryCard(title: "Reminders", value: "\(appState.todayReminders.count)", icon: "bell.fill", color: .crmOrange)
                }
                .padding(.horizontal)

                // Visual Schedule (embedded calendar)
                VStack(alignment: .leading, spacing: 8) {
                    Text("This Week")
                        .font(.title2.bold())
                        .foregroundColor(.crmTextOrange)
                    WeekCalendarView(centerDate: Date())
                }
                .padding()
                .background(Color.crmOffWhite)
                .cornerRadius(16)
                .padding(.horizontal)

                Spacer()
            }
            .padding(.vertical)
        }
        .background(Color.crmLightBlue.opacity(0.3))
        .sheet(isPresented: Binding(get: { appState.showingContactForm }, set: { appState.showingContactForm = $0 })) {
            ContactFormView(contact: nil)
        }
        .sheet(isPresented: Binding(get: { appState.showingActivityForm }, set: { appState.showingActivityForm = $0 })) {
            ActivityFormView(contactId: nil)
        }
        .sheet(isPresented: Binding(get: { appState.showingReminderForm }, set: { appState.showingReminderForm = $0 })) {
            ReminderFormView(contactId: nil)
        }
        .sheet(isPresented: Binding(get: { appState.showingOutlookForm }, set: { appState.showingOutlookForm = $0 })) {
            SalesOutlookFormView(contactId: nil, outlook: nil)
        }
    }
}

struct SummaryCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
            Text(value)
                .font(.title3.bold())
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
    }
}

// ============================================================================
// MARK: - CONTACTS VIEW
// ============================================================================

struct ContactsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var categoryFilter: ContactCategory? = nil

    var body: some View {
        @Bindable var state = appState
        if sizeClass == .compact {
            // iPhone: full-screen list with NavigationStack push
            NavigationStack {
                ContactListPanel(filteredContacts: filteredContacts, categoryFilter: $categoryFilter)
                    .navigationDestination(item: Binding(get: { appState.selectedContact }, set: { appState.selectedContact = $0 })) { contact in
                        ContactDetailView(contact: contact)
                    }
            }
            .sheet(isPresented: $state.showingContactForm) {
                ContactFormView(contact: appState.editingContact)
            }
        } else {
            // iPad/Mac: side-by-side
            HStack(spacing: 0) {
                ContactListPanel(filteredContacts: filteredContacts, categoryFilter: $categoryFilter)
                    .frame(width: 320)
                    .background(Color.white)

                Divider()

                if let contact = appState.selectedContact {
                    ContactDetailView(contact: contact)
                } else {
                    EmptyStateView(icon: "person.crop.circle", message: "Select a contact to view details")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .sheet(isPresented: $state.showingContactForm) {
                ContactFormView(contact: appState.editingContact)
            }
        }
    }

    private var filteredContacts: [Contact] {
        var list = appState.filteredContacts
        if let cat = categoryFilter {
            list = list.filter { $0.hasCategory(cat) }
        }
        return list
    }
}

/// Extracted contact list panel used by both compact and regular layouts
struct ContactListPanel: View {
    @Environment(AppState.self) private var appState
    let filteredContacts: [Contact]
    @Binding var categoryFilter: ContactCategory?

    var body: some View {
        @Bindable var state = appState
        VStack(spacing: 0) {
            // Search
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search contacts...", text: $state.searchText)
                    .textFieldStyle(.plain)
            }
            .padding(10)
            .background(Color.crmOffWhite)
            .cornerRadius(10)
            .padding(.horizontal, 12)
            .padding(.top, 8)

            // Category Filter
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    CategoryFilterChip(label: "All", isSelected: categoryFilter == nil) {
                        categoryFilter = nil
                    }
                    ForEach(ContactCategory.allCases) { cat in
                        CategoryFilterChip(label: cat.rawValue, isSelected: categoryFilter == cat, color: cat.color) {
                            categoryFilter = cat
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }

            // Contact List
            List {
                ForEach(filteredContacts) { contact in
                    Button {
                        appState.selectedContact = contact
                        appState.reloadActivities(for: contact.id)
                        appState.reloadAttachments(for: contact.id)
                    } label: {
                        ContactListItem(contact: contact)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(appState.selectedContact?.id == contact.id ? Color.crmBlue.opacity(0.1) : Color.clear)
                }
                .onDelete { indices in
                    for idx in indices {
                        appState.deleteContact(filteredContacts[idx])
                    }
                }
            }
            .listStyle(.plain)

            // Add Contact Button
            Button {
                appState.editingContact = nil
                appState.showingContactForm = true
            } label: {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("Add Contact")
                }
                .frame(maxWidth: .infinity)
                .padding(12)
                .foregroundColor(.white)
                .background(Color.crmBlue)
                .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .padding(12)
        }
    }
}

struct ContactListItem: View {
    let contact: Contact

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(initials: contact.initials, color: contact.primaryCategory.color, size: 40, photoPath: contact.profilePhotoPath)
            VStack(alignment: .leading, spacing: 2) {
                Text(contact.fullName)
                    .font(.body.weight(.medium))
                if !contact.company.isEmpty {
                    Text(contact.company)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
            CategoryBadges(categories: contact.categories)
        }
        .padding(.vertical, 4)
    }
}

// ============================================================================
// MARK: - CONTACT DETAIL VIEW
// ============================================================================

struct ContactDetailView: View {
    @Environment(AppState.self) private var appState
    let contact: Contact
    @State private var selectedDetailTab = 0
    @State private var showingDeleteConfirm = false
    @State private var showingPhotoPicker = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header Card
                ContactHeaderCard(contact: contact)

                // Quick Actions
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        QuickActionButton(title: "Set Photo", icon: "camera.fill", color: .purple) {
                            showingPhotoPicker = true
                        }
                        QuickActionButton(title: "Log Email", icon: "envelope.fill", color: .crmBlue) {
                            appState.showingActivityForm = true
                        }
                        QuickActionButton(title: "Log Call", icon: "phone.fill", color: .crmGreen) {
                            appState.showingActivityForm = true
                        }
                        QuickActionButton(title: "Add Note", icon: "note.text", color: .crmOrange) {
                            appState.showingActivityForm = true
                        }
                        QuickActionButton(title: "Set Reminder", icon: "bell.badge", color: .crmPink) {
                            appState.showingReminderForm = true
                        }
                        QuickActionButton(title: "Create Deal", icon: "dollarsign.circle", color: .crmGreen) {
                            appState.showingOutlookForm = true
                        }
                    }
                    .padding(.horizontal)
                }

                // Contact Info Grid
                ContactInfoGrid(contact: contact)
                    .padding(.horizontal)

                // Detail Tabs
                // Detail tab selector
                HStack(spacing: 8) {
                    DetailTabButton(title: "Activities", icon: "text.bubble.fill", isSelected: selectedDetailTab == 0, color: .crmBlue) { selectedDetailTab = 0 }
                    DetailTabButton(title: "Reminders", icon: "bell.fill", isSelected: selectedDetailTab == 1, color: .crmOrange) { selectedDetailTab = 1 }
                    DetailTabButton(title: "Deals", icon: "dollarsign.circle.fill", isSelected: selectedDetailTab == 2, color: .crmGreen) { selectedDetailTab = 2 }
                    DetailTabButton(title: "Attachments", icon: "paperclip", isSelected: selectedDetailTab == 3, color: .crmPink) { selectedDetailTab = 3 }
                }
                .padding(.horizontal)

                switch selectedDetailTab {
                case 0: ActivityListView(contactId: contact.id)
                case 1: ReminderListView(contactId: contact.id)
                case 2: ContactOutlooksView(contactId: contact.id)
                case 3: AttachmentListView(contactId: contact.id)
                default: EmptyView()
                }
            }
            .padding(.vertical)
        }
        .background(Color.crmLightBlue.opacity(0.3))
        .sheet(isPresented: Binding(get: { appState.showingActivityForm }, set: { appState.showingActivityForm = $0 })) {
            ActivityFormView(contactId: contact.id)
        }
        .sheet(isPresented: Binding(get: { appState.showingReminderForm }, set: { appState.showingReminderForm = $0 })) {
            ReminderFormView(contactId: contact.id)
        }
        .sheet(isPresented: Binding(get: { appState.showingOutlookForm }, set: { appState.showingOutlookForm = $0 })) {
            SalesOutlookFormView(contactId: contact.id, outlook: nil)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: 12) {
                    Button {
                        appState.editingContact = contact
                        appState.showingContactForm = true
                    } label: {
                        Image(systemName: "pencil")
                    }

                    Button(role: .destructive) {
                        showingDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash")
                            .foregroundColor(.red)
                    }
                }
            }
        }
        .alert("Delete Contact", isPresented: $showingDeleteConfirm) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                appState.deleteContact(contact)
            }
        } message: {
            Text("Are you sure you want to delete \(contact.fullName)? This cannot be undone.")
        }
        .fileImporter(isPresented: $showingPhotoPicker, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result {
                saveProfilePhoto(from: url)
            }
        }
    }

    private func saveProfilePhoto(from url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }

        let fm = FileManager.default
        let documentsURL = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let photosDir = documentsURL.appendingPathComponent("ProfilePhotos")
        if !fm.fileExists(atPath: photosDir.path) {
            try? fm.createDirectory(at: photosDir, withIntermediateDirectories: true)
        }

        let destName = "\(contact.id)_profile.\(url.pathExtension)"
        let destURL = photosDir.appendingPathComponent(destName)

        // Remove old photo if exists
        if !contact.profilePhotoPath.isEmpty {
            let oldURL = documentsURL.appendingPathComponent(contact.profilePhotoPath)
            try? fm.removeItem(at: oldURL)
        }

        do {
            let data = try Data(contentsOf: url)
            try data.write(to: destURL)

            var updated = contact
            updated.profilePhotoPath = "ProfilePhotos/\(destName)"
            updated.modifiedAt = Date()
            appState.updateContact(updated)
        } catch {
            print("[photo] Save error: \(error)")
        }
    }
}

struct ContactHeaderCard: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass
    let contact: Contact

    var body: some View {
        let isCompact = sizeClass == .compact
        Group {
            if isCompact {
                // iPhone: vertical layout
                VStack(spacing: 8) {
                    AvatarView(initials: contact.initials, color: contact.primaryCategory.color, size: 56, photoPath: contact.profilePhotoPath)
                    Text(contact.fullName)
                        .font(.title3.bold())
                        .foregroundColor(.white)
                    if !contact.jobTitle.isEmpty || !contact.company.isEmpty {
                        Text("\(contact.jobTitle)\(!contact.jobTitle.isEmpty && !contact.company.isEmpty ? " at " : "")\(contact.company)")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.8))
                            .multilineTextAlignment(.center)
                    }
                    CategoryBadges(categories: contact.categories)
                    HStack(spacing: 16) {
                        let activities = appState.activitiesForContact(contact.id)
                        let outlooks = appState.outlooksForContact(contact.id)
                        Text("\(activities.count) interactions").font(.caption).foregroundColor(.white.opacity(0.7))
                        Text("\(outlooks.count) deals").font(.caption).foregroundColor(.white.opacity(0.7))
                    }
                }
            } else {
                // iPad/Mac: horizontal layout
                HStack(spacing: 16) {
                    AvatarView(initials: contact.initials, color: contact.primaryCategory.color, size: 64, photoPath: contact.profilePhotoPath)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(contact.fullName)
                            .font(.title2.bold())
                            .foregroundColor(.white)
                        if !contact.jobTitle.isEmpty || !contact.company.isEmpty {
                            Text("\(contact.jobTitle)\(!contact.jobTitle.isEmpty && !contact.company.isEmpty ? " at " : "")\(contact.company)")
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.8))
                        }
                        CategoryBadges(categories: contact.categories)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        let activities = appState.activitiesForContact(contact.id)
                        let outlooks = appState.outlooksForContact(contact.id)
                        Text("\(activities.count) interactions").font(.caption).foregroundColor(.white.opacity(0.7))
                        Text("\(outlooks.count) deals").font(.caption).foregroundColor(.white.opacity(0.7))
                        let revenue = outlooks.filter { $0.stage == .approved }.reduce(0) { $0 + $1.value }
                        if revenue > 0 {
                            Text(CRMUtilities.formatCurrency(revenue)).font(.caption.bold()).foregroundColor(.crmYellow)
                        }
                    }
                }
            }
        }
        .padding()
        .background(
            LinearGradient(colors: [.crmBlue, .crmPink.opacity(0.8)], startPoint: .leading, endPoint: .trailing)
        )
        .cornerRadius(16)
        .padding(.horizontal)
    }
}

struct ContactInfoGrid: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    let contact: Contact

    var body: some View {
        let columns = sizeClass == .compact ? [GridItem(.flexible())] : [GridItem(.flexible()), GridItem(.flexible())]
        LazyVGrid(columns: columns, spacing: 12) {
            if !contact.email.isEmpty { InfoRow(label: "Email", value: contact.email, icon: "envelope") }
            if !contact.phone.isEmpty { InfoRow(label: "Phone", value: contact.phone, icon: "phone") }
            if !contact.email2.isEmpty { InfoRow(label: "Email 2", value: contact.email2, icon: "envelope") }
            if !contact.phone2.isEmpty { InfoRow(label: "Phone 2", value: contact.phone2, icon: "phone") }
            if !contact.address.isEmpty {
                InfoRow(label: "Address", value: "\(contact.address)\(contact.address2.isEmpty ? "" : ", \(contact.address2)")\n\(contact.city) \(contact.state) \(contact.zip)", icon: "mappin")
            }
            if !contact.website.isEmpty { InfoRow(label: "Website", value: contact.website, icon: "globe") }
            if !contact.industry.isEmpty { InfoRow(label: "Industry", value: contact.industry, icon: "building.2") }
            if !contact.linkedIn.isEmpty { InfoRow(label: "LinkedIn", value: contact.linkedIn, icon: "link") }
        }
    }
}

struct InfoRow: View {
    let label: String
    let value: String
    let icon: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(.crmBlue)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.body)
            }
            Spacer()
        }
        .padding(10)
        .background(Color.white)
        .cornerRadius(8)
    }
}

// ============================================================================
// MARK: - CONTACT FORM VIEW
// ============================================================================

struct ContactFormView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let contact: Contact?

    @State private var firstName = ""
    @State private var lastName = ""
    @State private var email = ""
    @State private var email2 = ""
    @State private var email3 = ""
    @State private var phone = ""
    @State private var phone2 = ""
    @State private var phone3 = ""
    @State private var company = ""
    @State private var jobTitle = ""
    @State private var selectedCategories: Set<ContactCategory> = [.prospect]
    @State private var industry = ""
    @State private var address = ""
    @State private var address2 = ""
    @State private var city = ""
    @State private var state = ""
    @State private var zip = ""
    @State private var country = ""
    @State private var website = ""
    @State private var linkedIn = ""
    @State private var notes = ""
    @State private var duplicates: [Contact] = []
    @State private var overrideDupe = false

    var isEditing: Bool { contact != nil }

    var body: some View {
        VStack(spacing: 0) {
            FormHeader(title: isEditing ? "Edit Contact" : "New Contact",
                       onCancel: { dismiss() }, onSave: { save() }, saveDisabled: !canSave)

            ScrollView {
                VStack(spacing: 16) {
                    StyledSection(title: "Basic Info") {
                        TextField("First Name", text: $firstName)
                            .styledField()
                            .onChange(of: firstName) { _, _ in checkDuplicates() }
                        TextField("Last Name", text: $lastName)
                            .styledField()
                            .onChange(of: lastName) { _, _ in checkDuplicates() }
                        TextField("Company", text: $company).styledField()
                        TextField("Job Title", text: $jobTitle).styledField()
                        TextField("Industry", text: $industry).styledField()
                    }

                    // Category tiles (multi-select)
                    StyledSection(title: "Categories (select one or more)") {
                        MultiTileSelector(
                            items: ContactCategory.allCases,
                            selection: $selectedCategories,
                            label: { $0.displayName },
                            icon: { $0.sfSymbol },
                            color: { $0.color }
                        )
                    }

                    // Duplicate Warning
                    if !duplicates.isEmpty && !isEditing {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text("Possible duplicates found:")
                                    .font(.subheadline.bold())
                            }
                            ForEach(duplicates) { dup in
                                Text("\(dup.fullName) - \(dup.company)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Toggle("Add anyway", isOn: $overrideDupe)
                        }
                        .padding(16)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.3)))
                    }

                    StyledSection(title: "Contact Info") {
                        TextField("Email", text: $email).styledField()
                        TextField("Email 2", text: $email2).styledField()
                        TextField("Email 3", text: $email3).styledField()
                        TextField("Phone", text: $phone).styledField()
                        TextField("Phone 2", text: $phone2).styledField()
                        TextField("Phone 3", text: $phone3).styledField()
                    }

                    StyledSection(title: "Address") {
                        TextField("Address", text: $address).styledField()
                        TextField("Address 2", text: $address2).styledField()
                        AdaptiveCityStateZip(city: $city, state: $state, zip: $zip)
                        TextField("Country", text: $country).styledField()
                    }

                    StyledSection(title: "Online") {
                        TextField("Website", text: $website).styledField()
                        TextField("LinkedIn", text: $linkedIn).styledField()
                    }

                    StyledSection(title: "Notes") {
                        StyledTextEditor(text: $notes, minHeight: 80)
                    }
                }
                .padding(20)
            }
            .background(Color.crmLightBlue)
        }
        .onAppear { loadContact() }
    }

    private var canSave: Bool {
        let hasName = !firstName.isEmpty || !lastName.isEmpty
        if !duplicates.isEmpty && !isEditing && !overrideDupe { return false }
        return hasName
    }

    private func checkDuplicates() {
        guard !isEditing else { return }
        duplicates = appState.findPotentialDuplicates(firstName: firstName, lastName: lastName, company: company)
    }

    private func loadContact() {
        guard let c = contact else { return }
        firstName = c.firstName; lastName = c.lastName; email = c.email
        email2 = c.email2; email3 = c.email3; phone = c.phone
        phone2 = c.phone2; phone3 = c.phone3; company = c.company
        jobTitle = c.jobTitle; selectedCategories = Set(c.categories); industry = c.industry
        address = c.address; address2 = c.address2; city = c.city
        state = c.state; zip = c.zip; country = c.country
        website = c.website; linkedIn = c.linkedIn; notes = c.notes
    }

    private func save() {
        let now = Date()
        if var existing = contact {
            existing.firstName = firstName; existing.lastName = lastName
            existing.email = email; existing.email2 = email2; existing.email3 = email3
            existing.phone = phone; existing.phone2 = phone2; existing.phone3 = phone3
            existing.company = company; existing.jobTitle = jobTitle
            existing.categoriesRaw = selectedCategories.map(\.rawValue).joined(separator: ","); existing.industry = industry
            existing.address = address; existing.address2 = address2
            existing.city = city; existing.state = state; existing.zip = zip
            existing.country = country; existing.website = website
            existing.linkedIn = linkedIn; existing.notes = notes
            existing.modifiedAt = now
            appState.updateContact(existing)
        } else {
            let newContact = Contact(
                id: UUID().uuidString, firstName: firstName, lastName: lastName,
                email: email, email2: email2, email3: email3,
                phone: phone, phone2: phone2, phone3: phone3,
                company: company, jobTitle: jobTitle,
                categoriesRaw: selectedCategories.map(\.rawValue).joined(separator: ","),
                industry: industry, address: address, address2: address2,
                city: city, state: state, zip: zip, country: country,
                website: website, linkedIn: linkedIn, notes: notes,
                profilePhotoPath: "", importantDatesJSON: "[]", customFieldsJSON: "{}",
                isDeleted: false, createdAt: now, modifiedAt: now
            )
            appState.createContact(newContact)
        }
        dismiss()
    }
}

// ============================================================================
// MARK: - ACTIVITY VIEWS
// ============================================================================

struct ActivityListView: View {
    @Environment(AppState.self) private var appState
    let contactId: String

    var body: some View {
        let activities = appState.activitiesForContact(contactId)
        if activities.isEmpty {
            EmptyStateView(icon: "text.bubble", message: "No activities yet")
                .padding()
        } else {
            VStack(spacing: 8) {
                ForEach(activities) { activity in
                    ActivityRow(activity: activity)
                }
            }
            .padding(.horizontal)
        }
    }
}

struct ActivityRow: View {
    @Environment(AppState.self) private var appState
    let activity: Activity
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: activity.type.sfSymbol)
                    .foregroundColor(.crmBlue)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(activity.subject.isEmpty ? activity.type.rawValue : activity.subject)
                        .font(.body.weight(.medium))
                    Text(CRMUtilities.displayDateTimeString(from: activity.date))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Text(activity.subType.rawValue)
                    .font(.caption2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.crmBlue.opacity(0.1))
                    .cornerRadius(4)
                Button {
                    withAnimation { isExpanded.toggle() }
                } label: {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            if isExpanded {
                if !activity.body.isEmpty {
                    Text(activity.body)
                        .font(.body)
                        .foregroundColor(.secondary)
                }
                if !activity.resolution.isEmpty {
                    HStack {
                        Text("Resolution:")
                            .font(.caption.bold())
                        Text(activity.resolution)
                            .font(.caption)
                    }
                    .foregroundColor(.secondary)
                }
                if activity.duration > 0 {
                    Text("Duration: \(activity.duration) min")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 16) {
                    // Share activity
                    ShareLink(item: activityShareText) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.crmBlue)

                    // Edit activity
                    Button {
                        appState.showingActivityEdit = activity
                    } label: {
                        Label("Edit", systemImage: "pencil")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.crmOrange)

                    // Delete activity
                    Button(role: .destructive) {
                        appState.deleteActivity(activity)
                    } label: {
                        Label("Delete", systemImage: "trash")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.red)
                }
            }
        }
        .padding(12)
        .background(Color.white)
        .cornerRadius(10)
        .shadow(color: .black.opacity(0.03), radius: 2, y: 1)
    }

    private var activityShareText: String {
        var text = "\(activity.type.rawValue): \(activity.subject)\n"
        text += "Date: \(CRMUtilities.displayDateTimeString(from: activity.date))\n"
        if !activity.body.isEmpty { text += "Details: \(activity.body)\n" }
        if !activity.resolution.isEmpty { text += "Resolution: \(activity.resolution)\n" }
        return text
    }
}

struct ActivityFormView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let contactId: String?

    @State private var selectedContactId: String = ""
    @State private var type: ActivityType = .note
    @State private var subType: ActivitySubType = .other
    @State private var subject = ""
    @State private var bodyText = ""
    @State private var date = Date()
    @State private var duration = 0
    @State private var resolution = ""

    var body: some View {
        VStack(spacing: 0) {
            FormHeader(title: "Log Activity", onCancel: { dismiss() }, onSave: { save() }, saveDisabled: effectiveContactId.isEmpty)

            ScrollView {
                VStack(spacing: 16) {
                    if contactId == nil {
                        StyledSection(title: "Contact") {
                            Picker("Contact", selection: $selectedContactId) {
                                Text("Select...").tag("")
                                ForEach(appState.contacts) { c in
                                    Text(c.fullName).tag(c.id)
                                }
                            }
                            .styledField()
                        }
                    }

                    StyledSection(title: "Activity Type") {
                        TileSelector(
                            items: ActivityType.allCases,
                            selection: $type,
                            label: { $0.rawValue },
                            icon: { $0.sfSymbol },
                            color: { _ in .crmBlue },
                            columns: 5
                        )
                    }

                    StyledSection(title: "Category") {
                        TileSelector(
                            items: ActivitySubType.allCases,
                            selection: $subType,
                            label: { $0.rawValue },
                            icon: { _ in "tag.fill" },
                            color: { _ in .crmPink },
                            columns: 5
                        )
                    }

                    StyledSection(title: "Details") {
                        TextField("Subject", text: $subject).styledField()
                        StyledTextEditor(text: $bodyText)
                        DatePicker("Date & Time", selection: $date)
                            .styledField()
                        Stepper("Duration: \(duration) min", value: $duration, in: 0...480, step: 15)
                            .styledField()
                        TextField("Resolution / Next Steps", text: $resolution).styledField()
                    }
                }
                .padding(20)
            }
            .background(Color.crmLightBlue)
        }
        .onAppear {
            if let id = contactId { selectedContactId = id }
        }
    }

    private var effectiveContactId: String { contactId ?? selectedContactId }

    private func save() {
        let now = Date()
        let activity = Activity(
            id: UUID().uuidString, contactId: effectiveContactId,
            type: type, subType: subType, subject: subject,
            body: bodyText, date: date, duration: duration,
            resolution: resolution, outlookId: nil,
            isDeleted: false, createdAt: now, modifiedAt: now
        )
        appState.logActivity(activity)
        dismiss()
    }
}

// ============================================================================
// MARK: - REMINDER VIEWS
// ============================================================================

struct ReminderListView: View {
    @Environment(AppState.self) private var appState
    let contactId: String

    var body: some View {
        let reminders = DatabaseManager.shared.fetchRemindersForContact(contactId)
        if reminders.isEmpty {
            EmptyStateView(icon: "bell", message: "No reminders set")
                .padding()
        } else {
            VStack(spacing: 8) {
                ForEach(reminders) { reminder in
                    ReminderRow(reminder: reminder)
                }
            }
            .padding(.horizontal)
        }
    }
}

struct ReminderRow: View {
    @Environment(AppState.self) private var appState
    let reminder: Reminder

    var body: some View {
        HStack {
            Button {
                appState.completeReminder(reminder)
                PlatformUtilities.hapticNotification(.success)
            } label: {
                Image(systemName: reminder.isCompleted ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(reminder.isCompleted ? .crmGreen : .secondary)
                    .font(.title3)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(reminder.title)
                    .font(.body.weight(.medium))
                    .strikethrough(reminder.isCompleted)
                HStack(spacing: 4) {
                    Text(CRMUtilities.displayDateTimeString(from: reminder.dueDate))
                        .font(.caption)
                    if reminder.isRecurring {
                        Image(systemName: "repeat")
                            .font(.caption2)
                        Text("Every \(reminder.recurringIntervalDays)d")
                            .font(.caption2)
                    }
                }
                .foregroundColor(isOverdue ? .red : .secondary)
            }

            Spacer()

            // Contact name
            if let contact = appState.contacts.first(where: { $0.id == reminder.contactId }) {
                Text(contact.fullName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            // Dismiss (snooze 1 day)
            if !reminder.isCompleted {
                Button {
                    appState.dismissReminder(reminder)
                    PlatformUtilities.hapticFeedback(.light)
                } label: {
                    Image(systemName: "bell.slash")
                        .font(.caption)
                        .foregroundColor(.crmOrange)
                }
                .buttonStyle(.plain)
                .help("Dismiss (snooze 1 day)")
            }

            Button(role: .destructive) {
                appState.deleteReminder(reminder)
            } label: {
                Image(systemName: "trash")
                    .font(.caption)
                    .foregroundColor(.red.opacity(0.6))
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(isOverdue ? Color.red.opacity(0.05) : Color.white)
        .cornerRadius(10)
        .shadow(color: .black.opacity(0.03), radius: 2, y: 1)
    }

    private var isOverdue: Bool {
        !reminder.isCompleted && reminder.dueDate < Date()
    }
}

struct ReminderFormView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let contactId: String?

    @State private var selectedContactId = ""
    @State private var title = ""
    @State private var notes = ""
    @State private var dueDate = Date()
    @State private var isRecurring = false
    @State private var recurringDays = 7

    var body: some View {
        VStack(spacing: 0) {
            FormHeader(title: "Set Reminder", onCancel: { dismiss() }, onSave: { save() }, saveDisabled: title.isEmpty || effectiveContactId.isEmpty)

            ScrollView {
                VStack(spacing: 16) {
                    if contactId == nil {
                        StyledSection(title: "Contact") {
                            Picker("Contact", selection: $selectedContactId) {
                                Text("Select...").tag("")
                                ForEach(appState.contacts) { c in
                                    Text(c.fullName).tag(c.id)
                                }
                            }
                            .styledField()
                        }
                    }

                    StyledSection(title: "Reminder Details") {
                        TextField("Title", text: $title).styledField()
                        StyledTextEditor(text: $notes, minHeight: 40)
                        DatePicker("Due Date", selection: $dueDate)
                            .styledField()
                    }

                    StyledSection(title: "Recurrence") {
                        Toggle("Recurring", isOn: $isRecurring)
                            .styledField()
                        if isRecurring {
                            Stepper("Every \(recurringDays) days", value: $recurringDays, in: 1...365)
                                .styledField()
                        }
                    }
                }
                .padding(20)
            }
            .background(Color.crmLightBlue)
        }
        .onAppear {
            if let id = contactId { selectedContactId = id }
        }
    }

    private var effectiveContactId: String { contactId ?? selectedContactId }

    private func save() {
        let now = Date()
        let reminder = Reminder(
            id: UUID().uuidString, contactId: effectiveContactId,
            title: title, notes: notes, dueDate: dueDate,
            isRecurring: isRecurring, recurringIntervalDays: isRecurring ? recurringDays : 0,
            isCompleted: false, completedAt: nil,
            isDeleted: false, createdAt: now, modifiedAt: now
        )
        appState.createReminder(reminder)
        dismiss()
    }
}

// ============================================================================
// MARK: - PIPELINE / SALES OUTLOOK VIEWS
// ============================================================================

struct PipelineView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        @Bindable var state = appState
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Sales Pipeline")
                    .font(sizeClass == .compact ? .title2.bold() : .largeTitle.bold())
                    .foregroundColor(.crmTextOrange)
                Spacer()
                Picker("View", selection: $state.pipelineViewMode) {
                    Image(systemName: "square.grid.2x2").tag(PipelineViewMode.tile)
                    Image(systemName: "list.bullet").tag(PipelineViewMode.list)
                }
                .pickerStyle(.segmented)
                .frame(width: 100)

                Button {
                    appState.showingOutlookForm = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundColor(.crmBlue)
                }
                .buttonStyle(.plain)
            }
            .padding()

            if appState.pipelineViewMode == .tile {
                PipelineTileView()
            } else {
                PipelineListView()
            }
        }
        .background(Color.crmLightBlue.opacity(0.3))
        .sheet(isPresented: $state.showingOutlookForm) {
            SalesOutlookFormView(contactId: nil, outlook: appState.editingOutlook)
        }
    }
}

struct PipelineTileView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var selectedOutlook: SalesOutlook? = nil

    private var activeOutlooks: [SalesOutlook] {
        appState.salesOutlooks.filter { !$0.isArchived }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Summary cards at top
                let totalValue = activeOutlooks.reduce(0) { $0 + $1.value }
                let weighted = activeOutlooks.reduce(0) { $0 + ($1.value * Double($1.likelihoodRating) / 10.0) }
                let cols = sizeClass == .compact
                    ? [GridItem(.flexible()), GridItem(.flexible())]
                    : [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
                LazyVGrid(columns: cols, spacing: 12) {
                    SummaryCard(title: "Total Deals", value: "\(activeOutlooks.count)", icon: "chart.bar.fill", color: .crmBlue)
                    SummaryCard(title: "Pipeline Value", value: CRMUtilities.formatCurrency(totalValue), icon: "dollarsign.circle.fill", color: .crmGreen)
                    SummaryCard(title: "Weighted Value", value: CRMUtilities.formatCurrency(weighted), icon: "scalemass.fill", color: .crmOrange)
                }

                // Stage breakdown — all stages in one card
                VStack(spacing: 0) {
                    ForEach(SalesStage.allCases) { stage in
                        let stageOutlooks = activeOutlooks.filter { $0.stage == stage }
                        let stageTotal = stageOutlooks.reduce(0) { $0 + $1.value }

                        VStack(spacing: 0) {
                            // Stage header row
                            HStack(spacing: 12) {
                                Image(systemName: stage.sfSymbol)
                                    .foregroundColor(.white)
                                    .frame(width: 28, height: 28)
                                    .background(stage.color)
                                    .cornerRadius(6)

                                Text(stage.displayName)
                                    .font(.body.weight(.medium))

                                Spacer()

                                Text(CRMUtilities.formatCurrency(stageTotal))
                                    .font(.body.weight(.semibold))
                                    .foregroundColor(stageTotal > 0 ? .primary : .secondary)

                                Text("\(stageOutlooks.count)")
                                    .font(.caption.bold())
                                    .foregroundColor(.white)
                                    .frame(width: 26, height: 26)
                                    .background(stageOutlooks.isEmpty ? Color.gray.opacity(0.3) : stage.color)
                                    .cornerRadius(13)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)

                            // Deal rows under this stage
                            if !stageOutlooks.isEmpty {
                                ForEach(stageOutlooks) { outlook in
                                    OutlookRow(outlook: outlook)
                                        .contentShape(Rectangle())
                                        .onTapGesture { selectedOutlook = outlook }
                                }
                            }

                            if stage != SalesStage.allCases.last {
                                Divider()
                            }
                        }
                    }
                }
                .background(Color.white)
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
            }
            .padding()
        }
        .sheet(item: $selectedOutlook) { outlook in
            OutlookDetailModal(outlook: outlook)
        }
    }
}

/// Compact row for a deal within the pipeline dashboard
struct OutlookRow: View {
    @Environment(AppState.self) private var appState
    let outlook: SalesOutlook

    var body: some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(Color.clear)
                .frame(width: 28)

            if let contact = appState.contacts.first(where: { $0.id == outlook.contactId }) {
                AvatarView(initials: contact.initials, color: contact.primaryCategory.color, size: 28, photoPath: contact.profilePhotoPath)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(outlook.name)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                if let contact = appState.contacts.first(where: { $0.id == outlook.contactId }) {
                    Text(contact.fullName)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            // Likelihood dots
            HStack(spacing: 2) {
                ForEach(1...10, id: \.self) { i in
                    Circle()
                        .fill(i <= outlook.likelihoodRating ? Color.crmOrange : Color.gray.opacity(0.2))
                        .frame(width: 5, height: 5)
                }
            }

            Text(CRMUtilities.formatCurrency(outlook.value))
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.crmGreen)
                .frame(width: 90, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.crmOffWhite.opacity(0.5))
    }
}

struct PipelineListView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedOutlook: SalesOutlook? = nil

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(appState.salesOutlooks.filter { !$0.isArchived }.sorted { $0.value > $1.value }) { outlook in
                    Button {
                        selectedOutlook = outlook
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: outlook.stage.sfSymbol)
                                .foregroundColor(.white)
                                .frame(width: 32, height: 32)
                                .background(outlook.stage.color)
                                .cornerRadius(8)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(outlook.name).font(.body.weight(.medium))
                                if let contact = appState.contacts.first(where: { $0.id == outlook.contactId }) {
                                    Text(contact.fullName).font(.caption).foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                            StageBadge(stage: outlook.stage)
                            Text(CRMUtilities.formatCurrency(outlook.value))
                                .font(.body.weight(.semibold))
                                .foregroundColor(.crmGreen)
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(12)
                        .background(Color.white)
                        .cornerRadius(12)
                        .shadow(color: .black.opacity(0.04), radius: 2, y: 1)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button { appState.archiveOutlook(outlook) } label: { Label("Archive", systemImage: "archivebox") }
                        Button(role: .destructive) { appState.deleteOutlook(outlook) } label: { Label("Delete", systemImage: "trash") }
                    }
                }
            }
            .padding()
        }
        .sheet(item: $selectedOutlook) { outlook in
            OutlookDetailModal(outlook: outlook)
        }
    }
}

/// Styled deal detail modal
struct OutlookDetailModal: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let outlook: SalesOutlook

    var body: some View {
        VStack(spacing: 0) {
            // Header with stage color
            VStack(spacing: 8) {
                HStack {
                    Button("Close") { dismiss() }
                        .foregroundColor(.white.opacity(0.9))
                    Spacer()
                    Button {
                        appState.editingOutlook = outlook
                        appState.showingOutlookForm = true
                        dismiss()
                    } label: {
                        Text("Edit")
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.25))
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }

                Text(outlook.name)
                    .font(.title2.bold())
                    .foregroundColor(.white)

                StageBadge(stage: outlook.stage)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(colors: [outlook.stage.color, outlook.stage.color.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
            )

            ScrollView {
                VStack(spacing: 16) {
                    // Contact card
                    if let contact = appState.contacts.first(where: { $0.id == outlook.contactId }) {
                        HStack(spacing: 12) {
                            AvatarView(initials: contact.initials, color: contact.primaryCategory.color, size: 44, photoPath: contact.profilePhotoPath)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(contact.fullName)
                                    .font(.headline)
                                Text(contact.company)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            CategoryBadges(categories: contact.categories)
                        }
                        .padding(14)
                        .background(Color.white)
                        .cornerRadius(12)
                        .shadow(color: .black.opacity(0.05), radius: 3, y: 1)
                    }

                    // Key metrics
                    HStack(spacing: 12) {
                        MetricCard(label: "Deal Value", value: CRMUtilities.formatCurrency(outlook.value), icon: "dollarsign.circle.fill", color: .crmGreen)
                        MetricCard(label: "Likelihood", value: "\(outlook.likelihoodRating)/10", icon: "chart.bar.fill", color: .crmOrange)
                    }

                    // Dates
                    StyledSection(title: "Timeline") {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Start Date")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(CRMUtilities.displayString(from: outlook.startDate))
                                    .font(.body.weight(.medium))
                            }
                            Spacer()
                            if let close = outlook.expectedCloseDate {
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("Expected Close")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text(CRMUtilities.displayString(from: close))
                                        .font(.body.weight(.medium))
                                }
                            }
                        }
                        .styledField()
                    }

                    // Stage progression
                    StyledSection(title: "Stage Progression") {
                        HStack(spacing: 4) {
                            ForEach(SalesStage.allCases) { stage in
                                VStack(spacing: 4) {
                                    Circle()
                                        .fill(stage.sortOrder <= outlook.stage.sortOrder ? outlook.stage.color : Color.gray.opacity(0.2))
                                        .frame(width: 12, height: 12)
                                    if stage == outlook.stage {
                                        Text(stage.displayName)
                                            .font(.system(size: 8).bold())
                                            .foregroundColor(stage.color)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                if stage != SalesStage.allCases.last {
                                    Rectangle()
                                        .fill(stage.sortOrder < outlook.stage.sortOrder ? outlook.stage.color : Color.gray.opacity(0.2))
                                        .frame(height: 2)
                                        .frame(maxWidth: 20)
                                        .offset(y: -6)
                                }
                            }
                        }
                    }

                    // Notes
                    if !outlook.notes.isEmpty {
                        StyledSection(title: "Notes") {
                            Text(outlook.notes)
                                .font(.body)
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .styledField()
                        }
                    }

                    // Related activities
                    let relatedActivities = DatabaseManager.shared.fetchActivitiesForOutlook(outlook.id)
                    if !relatedActivities.isEmpty {
                        StyledSection(title: "Related Activity") {
                            ForEach(relatedActivities) { activity in
                                ActivityRow(activity: activity)
                            }
                        }
                    }

                    // Actions
                    HStack(spacing: 12) {
                        Button {
                            appState.archiveOutlook(outlook)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: "archivebox.fill")
                                Text("Archive")
                            }
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .foregroundColor(.crmOrange)
                            .background(Color.crmOrange.opacity(0.1))
                            .cornerRadius(10)
                        }
                        .buttonStyle(.plain)

                        Button(role: .destructive) {
                            appState.deleteOutlook(outlook)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: "trash.fill")
                                Text("Delete")
                            }
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .foregroundColor(.red)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
            }
            .background(Color.crmLightBlue)
        }
    }
}

struct MetricCard: View {
    let label: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.title3.bold())
                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 3, y: 1)
    }
}

struct ContactOutlooksView: View {
    @Environment(AppState.self) private var appState
    let contactId: String
    @State private var selectedOutlook: SalesOutlook? = nil

    var body: some View {
        let outlooks = appState.outlooksForContact(contactId)
        if outlooks.isEmpty {
            EmptyStateView(icon: "chart.bar", message: "No deals yet")
                .padding()
        } else {
            VStack(spacing: 8) {
                ForEach(outlooks) { outlook in
                    OutlookRow(outlook: outlook)
                        .contentShape(Rectangle())
                        .onTapGesture { selectedOutlook = outlook }
                }
            }
            .padding(.horizontal)
            .sheet(item: $selectedOutlook) { outlook in
                OutlookDetailModal(outlook: outlook)
            }
        }
    }
}

struct SalesOutlookFormView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let contactId: String?
    let outlook: SalesOutlook?

    @State private var selectedContactId = ""
    @State private var name = ""
    @State private var selectedProductId: String? = nil
    @State private var stage: SalesStage = .firstContact
    @State private var value: Double = 0
    @State private var likelihoodRating = 5
    @State private var startDate = Date()
    @State private var expectedCloseDate = Date()
    @State private var hasCloseDate = false
    @State private var notes = ""

    var body: some View {
        VStack(spacing: 0) {
            FormHeader(title: outlook != nil ? "Edit Deal" : "New Deal",
                       onCancel: { dismiss() }, onSave: { save() }, saveDisabled: name.isEmpty || effectiveContactId.isEmpty)

            ScrollView {
                VStack(spacing: 16) {
                    if contactId == nil && outlook == nil {
                        StyledSection(title: "Contact") {
                            Picker("Contact", selection: $selectedContactId) {
                                Text("Select...").tag("")
                                ForEach(appState.contacts) { c in
                                    Text(c.fullName).tag(c.id)
                                }
                            }
                            .styledField()
                        }
                    }

                    StyledSection(title: "Deal Info") {
                        TextField("Deal Name", text: $name).styledField()
                        Picker("Product", selection: $selectedProductId) {
                            Text("None").tag(nil as String?)
                            ForEach(appState.products.filter { $0.isActive }) { p in
                                Text("\(p.name) - \(CRMUtilities.formatCurrency(p.price))").tag(p.id as String?)
                            }
                        }
                        .styledField()
                    }

                    StyledSection(title: "Stage") {
                        TileSelector(
                            items: SalesStage.allCases,
                            selection: $stage,
                            label: { $0.displayName },
                            icon: { $0.sfSymbol },
                            color: { $0.color },
                            columns: 4
                        )
                    }

                    StyledSection(title: "Financials") {
                        HStack {
                            Text("Value")
                                .foregroundColor(.secondary)
                            TextField("Amount", value: $value, format: .currency(code: Locale.current.currency?.identifier ?? "USD"))
                                .multilineTextAlignment(.trailing)
                        }
                        .styledField()
                        Stepper("Likelihood: \(likelihoodRating)/10", value: $likelihoodRating, in: 1...10)
                            .styledField()
                    }

                    StyledSection(title: "Dates") {
                        DatePicker("Start Date", selection: $startDate, displayedComponents: .date)
                            .styledField()
                        Toggle("Set Close Date", isOn: $hasCloseDate)
                            .styledField()
                        if hasCloseDate {
                            DatePicker("Expected Close", selection: $expectedCloseDate, displayedComponents: .date)
                                .styledField()
                        }
                    }

                    StyledSection(title: "Notes") {
                        StyledTextEditor(text: $notes, minHeight: 40)
                    }
                }
                .padding(20)
            }
            .background(Color.crmLightBlue)
        }
        .onAppear { loadOutlook() }
    }

    private var effectiveContactId: String { contactId ?? selectedContactId }

    private func loadOutlook() {
        if let id = contactId { selectedContactId = id }
        guard let o = outlook else { return }
        selectedContactId = o.contactId; name = o.name
        selectedProductId = o.productId; stage = o.stage
        value = o.value; likelihoodRating = o.likelihoodRating
        startDate = o.startDate; notes = o.notes
        if let close = o.expectedCloseDate {
            hasCloseDate = true; expectedCloseDate = close
        }
    }

    private func save() {
        let now = Date()
        if var existing = outlook {
            existing.name = name; existing.productId = selectedProductId
            existing.stage = stage; existing.value = value
            existing.likelihoodRating = likelihoodRating
            existing.startDate = startDate
            existing.expectedCloseDate = hasCloseDate ? expectedCloseDate : nil
            existing.notes = notes; existing.modifiedAt = now
            appState.updateOutlook(existing)
        } else {
            let newOutlook = SalesOutlook(
                id: UUID().uuidString, contactId: effectiveContactId,
                name: name, productId: selectedProductId, stage: stage,
                value: value, likelihoodRating: likelihoodRating,
                startDate: startDate, expectedCloseDate: hasCloseDate ? expectedCloseDate : nil,
                notes: notes, isArchived: false,
                isDeleted: false, createdAt: now, modifiedAt: now
            )
            appState.createOutlook(newOutlook)
        }
        dismiss()
    }
}

// ============================================================================
// MARK: - CALENDAR VIEWS
// ============================================================================

struct CalendarMainView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var filterContactId: String = ""

    var body: some View {
        @Bindable var state = appState
        let isCompact = sizeClass == .compact
        VStack(spacing: 0) {
            // Styled header
            VStack(spacing: 12) {
                HStack {
                    Text("Calendar")
                        .font(isCompact ? .title2.bold() : .largeTitle.bold())
                        .foregroundColor(.crmTextOrange)
                    Spacer()
                    Picker("View", selection: $state.calendarViewMode) {
                        Text("Week").tag(CalendarViewMode.week)
                        Text("Month").tag(CalendarViewMode.month)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 160)
                }

                // Date nav + filter in one styled bar
                HStack(spacing: 12) {
                    Button {
                        let offset = appState.calendarViewMode == .week ? -7 : -30
                        appState.selectedCalendarDate = Calendar.current.date(byAdding: .day, value: offset, to: appState.selectedCalendarDate) ?? Date()
                    } label: {
                        Image(systemName: "chevron.left.circle.fill")
                            .font(.title3)
                            .foregroundColor(.crmBlue)
                    }
                    .buttonStyle(.plain)

                    Text(CRMUtilities.displayString(from: appState.selectedCalendarDate))
                        .font(.headline)

                    Button {
                        let offset = appState.calendarViewMode == .week ? 7 : 30
                        appState.selectedCalendarDate = Calendar.current.date(byAdding: .day, value: offset, to: appState.selectedCalendarDate) ?? Date()
                    } label: {
                        Image(systemName: "chevron.right.circle.fill")
                            .font(.title3)
                            .foregroundColor(.crmBlue)
                    }
                    .buttonStyle(.plain)

                    Button {
                        appState.selectedCalendarDate = Date()
                    } label: {
                        Text("Today")
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .foregroundColor(.white)
                            .background(Color.crmBlue)
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if !isCompact {
                        Picker("Contact", selection: $filterContactId) {
                            Text("All Contacts").tag("")
                            ForEach(appState.contacts) { c in
                                Text(c.fullName).tag(c.id)
                            }
                        }
                        .frame(maxWidth: 200)
                    }
                }
                .padding(12)
                .background(Color.white)
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.05), radius: 3, y: 1)
            }
            .padding()

            if appState.calendarViewMode == .week {
                WeekCalendarView(centerDate: appState.selectedCalendarDate, filterContactId: filterContactId)
            } else {
                MonthCalendarView(centerDate: appState.selectedCalendarDate, filterContactId: filterContactId)
            }
        }
        .background(Color.crmLightBlue)
    }
}

struct WeekCalendarView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass
    let centerDate: Date
    var filterContactId: String = ""

    var body: some View {
        let dates = CRMUtilities.datesInWeek(for: centerDate)
        let isCompact = sizeClass == .compact
        ScrollView(isCompact ? [.vertical, .horizontal] : .vertical) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(dates, id: \.self) { date in
                    DayColumn(date: date, filterContactId: filterContactId)
                        .frame(minWidth: isCompact ? 120 : nil)
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .frame(maxHeight: .infinity)
    }
}

struct DayColumn: View {
    @Environment(AppState.self) private var appState
    let date: Date
    var filterContactId: String = ""

    private var dayReminders: [Reminder] {
        let start = Calendar.current.startOfDay(for: date)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        var results = appState.reminders.filter { $0.dueDate >= start && $0.dueDate < end }
        if !filterContactId.isEmpty {
            results = results.filter { $0.contactId == filterContactId }
        }
        return results
    }

    private var isToday: Bool { Calendar.current.isDateInToday(date) }

    var body: some View {
        VStack(spacing: 8) {
            // Day header
            VStack(spacing: 4) {
                Text(date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(.caption2.bold())
                    .foregroundColor(isToday ? .white : .secondary)
                Text(date.formatted(.dateTime.day()))
                    .font(.title2.bold())
                    .foregroundColor(isToday ? .white : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(isToday
                ? LinearGradient(colors: [.crmBlue, .crmDarkBlue], startPoint: .top, endPoint: .bottom)
                : LinearGradient(colors: [Color.white, Color.white], startPoint: .top, endPoint: .bottom)
            )
            .cornerRadius(12)
            .shadow(color: isToday ? .crmBlue.opacity(0.3) : .black.opacity(0.05), radius: 4, y: 2)

            // Items
            if dayReminders.isEmpty {
                Text("No events")
                    .font(.caption2)
                    .foregroundColor(.secondary.opacity(0.5))
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .background(Color.white.opacity(0.5))
                    .cornerRadius(8)
            } else {
                ForEach(dayReminders) { reminder in
                    CalendarItem(reminder: reminder)
                }
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

struct CalendarItem: View {
    @Environment(AppState.self) private var appState
    let reminder: Reminder
    @State private var showingDetail = false
    @State private var showingDeleteConfirm = false
    @State private var showingCompleteConfirm = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(reminder.title)
                .font(.caption.weight(.medium))
                .lineLimit(2)
                .strikethrough(reminder.isCompleted)
            HStack(spacing: 4) {
                Image(systemName: "clock")
                    .font(.caption2)
                Text(reminder.dueDate.formatted(.dateTime.hour().minute()))
                    .font(.caption2)
            }
            .foregroundColor(.secondary)

            if let contact = appState.contacts.first(where: { $0.id == reminder.contactId }) {
                Text(contact.fullName)
                    .font(.caption2)
                    .foregroundColor(.crmBlue)
            }

            // Action buttons — visible when expanded
            if showingDetail {
                Divider()
                HStack(spacing: 8) {
                    if !reminder.isCompleted {
                        Button {
                            showingCompleteConfirm = true
                        } label: {
                            Image(systemName: "checkmark.circle")
                                .font(.caption)
                                .foregroundColor(.crmGreen)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        appState.dismissReminder(reminder)
                        showingDetail = false
                    } label: {
                        Image(systemName: "bell.slash")
                            .font(.caption)
                            .foregroundColor(.crmOrange)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button {
                        showingDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(reminder.isCompleted ? Color.gray.opacity(0.08) : Color.white)
        .cornerRadius(10)
        .shadow(color: .black.opacity(0.04), radius: 2, y: 1)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(showingDetail ? Color.crmBlue.opacity(0.5) : (reminder.isCompleted ? Color.gray.opacity(0.15) : Color.crmBlue.opacity(0.2)), lineWidth: showingDetail ? 2 : 1)
        )
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) { showingDetail.toggle() }
        }
        .alert("Complete Reminder", isPresented: $showingCompleteConfirm) {
            Button("Cancel", role: .cancel) { }
            Button("Complete") {
                appState.completeReminder(reminder)
                showingDetail = false
            }
        } message: {
            Text("Mark \"\(reminder.title)\" as completed?")
        }
        .alert("Delete Reminder", isPresented: $showingDeleteConfirm) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                appState.deleteReminder(reminder)
            }
        } message: {
            Text("Are you sure you want to delete \"\(reminder.title)\"?")
        }
    }
}

struct MonthCalendarView: View {
    @Environment(AppState.self) private var appState
    let centerDate: Date
    var filterContactId: String = ""

    var body: some View {
        let days = CRMUtilities.daysInMonth(for: centerDate)
        let firstWeekday = Calendar.current.component(.weekday, from: days.first ?? Date())

        ScrollView {
            // Weekday headers
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"], id: \.self) { day in
                    Text(day)
                        .font(.caption2.bold())
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }

                let offset = (firstWeekday + 5) % 7
                ForEach(0..<offset, id: \.self) { _ in
                    Color.clear.frame(minHeight: 80)
                }

                ForEach(days, id: \.self) { date in
                    MonthDayCell(date: date, filterContactId: filterContactId)
                }
            }
            .padding()
        }
        .frame(maxHeight: .infinity)
    }
}

struct MonthDayCell: View {
    @Environment(AppState.self) private var appState
    let date: Date
    var filterContactId: String = ""

    private var dayReminders: [Reminder] {
        let start = Calendar.current.startOfDay(for: date)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        var results = appState.reminders.filter { $0.dueDate >= start && $0.dueDate < end }
        if !filterContactId.isEmpty {
            results = results.filter { $0.contactId == filterContactId }
        }
        return results
    }

    private var isToday: Bool { Calendar.current.isDateInToday(date) }

    var body: some View {
        VStack(spacing: 4) {
            // Day number
            Text(date.formatted(.dateTime.day()))
                .font(.caption.bold())
                .foregroundColor(isToday ? .white : .primary)
                .frame(width: 26, height: 26)
                .background(isToday ? Color.crmBlue : Color.clear)
                .cornerRadius(13)

            // Event dots / count
            if dayReminders.isEmpty {
                Spacer()
            } else {
                HStack(spacing: 3) {
                    ForEach(0..<min(dayReminders.count, 3), id: \.self) { _ in
                        Circle()
                            .fill(Color.crmPink)
                            .frame(width: 6, height: 6)
                    }
                }
                if dayReminders.count > 0 {
                    Text("\(dayReminders.count)")
                        .font(.system(size: 9).bold())
                        .foregroundColor(.crmBlue)
                }
                Spacer()
            }
        }
        .frame(minHeight: 80)
        .frame(maxWidth: .infinity)
        .padding(4)
        .background(Color.white)
        .cornerRadius(10)
        .shadow(color: .black.opacity(0.04), radius: 2, y: 1)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isToday ? Color.crmBlue.opacity(0.4) : Color.gray.opacity(0.1), lineWidth: isToday ? 2 : 1)
        )
    }
}

// ============================================================================
// MARK: - ATTACHMENT VIEWS
// ============================================================================

struct AttachmentListView: View {
    @Environment(AppState.self) private var appState
    let contactId: String
    @State private var showingFilePicker = false
    @State private var showingPhotoPicker = false

    var body: some View {
        VStack(spacing: 8) {
            // Add attachment buttons
            HStack(spacing: 12) {
                Button {
                    showingFilePicker = true
                } label: {
                    Label("Add File", systemImage: "doc.badge.plus")
                        .font(.caption)
                }
                .buttonStyle(.bordered)

                Button {
                    showingPhotoPicker = true
                } label: {
                    Label("Add Photo", systemImage: "photo.badge.plus")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal)

            let attachments = appState.attachmentsForContact(contactId)
            if attachments.isEmpty {
                EmptyStateView(icon: "paperclip", message: "No attachments")
                    .padding()
            } else {
                ForEach(attachments) { attachment in
                    AttachmentRow(attachment: attachment)
                }
            }
        }
        .padding(.horizontal)
        .fileImporter(isPresented: $showingFilePicker, allowedContentTypes: [.item]) { result in
            if case .success(let url) = result {
                saveAttachment(from: url)
            }
        }
        .fileImporter(isPresented: $showingPhotoPicker, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result {
                saveAttachment(from: url)
            }
        }
    }

    private func fileURL(for attachment: Attachment) -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent(attachment.filePath)
    }

    private func iconForFileType(_ type: String) -> String {
        let t = type.lowercased()
        if t.contains("image") || t.contains("jpg") || t.contains("png") || t.contains("heic") {
            return "photo.fill"
        } else if t.contains("pdf") { return "doc.richtext.fill" }
        return "doc.fill"
    }

    private func saveAttachment(from url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }

        let fm = FileManager.default
        let documentsURL = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let attachDir = documentsURL.appendingPathComponent("Attachments")

        // Ensure Attachments directory exists
        if !fm.fileExists(atPath: attachDir.path) {
            try? fm.createDirectory(at: attachDir, withIntermediateDirectories: true)
        }

        let destName = "\(UUID().uuidString)_\(url.lastPathComponent)"
        let destURL = attachDir.appendingPathComponent(destName)

        do {
            // Read data first (works better with security-scoped resources)
            let data = try Data(contentsOf: url)
            try data.write(to: destURL)

            let now = Date()
            let attachment = Attachment(
                id: UUID().uuidString, contactId: contactId, activityId: nil,
                fileName: url.lastPathComponent,
                filePath: "Attachments/\(destName)",
                fileType: url.pathExtension,
                isDeleted: false, createdAt: now, modifiedAt: now
            )
            appState.addAttachment(attachment)
        } catch {
            print("[attach] Save error: \(error)")
        }
    }
}

/// Individual attachment row with thumbnail and open action
struct AttachmentRow: View {
    @Environment(AppState.self) private var appState
    let attachment: Attachment
    @State private var showingDeleteConfirm = false

    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent(attachment.filePath)
    }

    private var isImage: Bool {
        let ext = attachment.fileType.lowercased()
        return ["jpg", "jpeg", "png", "heic", "gif", "tiff", "bmp", "webp"].contains(ext)
    }

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail or icon
            Group {
                if isImage, let nsImage = loadThumbnail() {
                    #if os(macOS)
                    Image(nsImage: nsImage)
                        .resizable()
                        .scaledToFill()
                    #else
                    Image(uiImage: nsImage)
                        .resizable()
                        .scaledToFill()
                    #endif
                } else {
                    Image(systemName: iconForFileType(attachment.fileType))
                        .font(.title2)
                        .foregroundColor(.crmBlue)
                }
            }
            .frame(width: 48, height: 48)
            .background(Color.crmOffWhite)
            .cornerRadius(8)
            .clipped()

            // File info
            VStack(alignment: .leading, spacing: 2) {
                Text(attachment.fileName)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Text(attachment.fileType.uppercased())
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.crmBlue.opacity(0.1))
                        .cornerRadius(4)
                    Text(fileSizeString)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text(CRMUtilities.relativeString(from: attachment.createdAt))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            // Open file button
            Button {
                openFile()
            } label: {
                Image(systemName: "arrow.up.right.square")
                    .font(.body)
                    .foregroundColor(.crmBlue)
            }
            .buttonStyle(.plain)
            .help("Open file")

            // Delete button
            Button {
                showingDeleteConfirm = true
            } label: {
                Image(systemName: "trash")
                    .font(.caption)
                    .foregroundColor(.red.opacity(0.6))
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(Color.white)
        .cornerRadius(10)
        .shadow(color: .black.opacity(0.04), radius: 2, y: 1)
        .contentShape(Rectangle())
        .onTapGesture { openFile() }
        .alert("Delete Attachment", isPresented: $showingDeleteConfirm) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                appState.deleteAttachment(attachment)
            }
        } message: {
            Text("Delete \"\(attachment.fileName)\"?")
        }
    }

    #if os(macOS)
    private func loadThumbnail() -> NSImage? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        return NSImage(contentsOf: fileURL)
    }
    #else
    private func loadThumbnail() -> UIImage? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        return UIImage(contentsOfFile: fileURL.path)
    }
    #endif

    private func openFile() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        #if os(macOS)
        NSWorkspace.shared.open(fileURL)
        #else
        // On iOS, use share sheet
        // UIApplication.shared.open(fileURL) doesn't work for local files
        // We'd need a QuickLook preview — for now open share sheet
        #endif
    }

    private func iconForFileType(_ type: String) -> String {
        let t = type.lowercased()
        if ["jpg", "jpeg", "png", "heic", "gif"].contains(t) { return "photo.fill" }
        if t == "pdf" { return "doc.richtext.fill" }
        if ["doc", "docx"].contains(t) { return "doc.text.fill" }
        if ["xls", "xlsx", "csv"].contains(t) { return "tablecells.fill" }
        if ["zip", "gz", "tar"].contains(t) { return "doc.zipper" }
        return "doc.fill"
    }

    private var fileSizeString: String {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
              let size = attrs[.size] as? Int64 else { return "" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }
}

// ============================================================================
// MARK: - REPORTS VIEW
// ============================================================================

struct ReportsView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var selectedReport = 0

    private let reportTypes = [
        (icon: "clock.badge.exclamationmark", title: "Pending", color: Color.crmOrange),
        (icon: "clock.arrow.circlepath", title: "Historical", color: Color.crmBlue),
        (icon: "person.2.fill", title: "Contacts", color: Color.crmPink),
        (icon: "chart.bar.fill", title: "Pipeline", color: Color.crmGreen),
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Reports")
                    .font(sizeClass == .compact ? .title2.bold() : .largeTitle.bold())
                    .foregroundColor(.crmTextOrange)
                Spacer()
            }
            .padding()

            // Report type selector — styled tiles instead of segmented
            HStack(spacing: 10) {
                ForEach(0..<4, id: \.self) { idx in
                    let r = reportTypes[idx]
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { selectedReport = idx }
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: r.icon)
                                .font(.title3)
                            Text(r.title)
                                .font(.caption.bold())
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundColor(selectedReport == idx ? .white : r.color)
                        .background(selectedReport == idx ? r.color : r.color.opacity(0.1))
                        .cornerRadius(12)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 12)

            // Report content
            switch selectedReport {
            case 0: PendingActivityReport()
            case 1: HistoricalActivityReport()
            case 2: ContactOverviewReport()
            case 3: SalesPipelineReport()
            default: EmptyView()
            }
        }
        .background(Color.crmLightBlue)
    }
}

struct PendingActivityReport: View {
    @Environment(AppState.self) private var appState
    @State private var filterContactId: String = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Filter
                HStack {
                    Text("Filter by Contact")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Picker("", selection: $filterContactId) {
                        Text("All Contacts").tag("")
                        ForEach(appState.contacts) { c in
                            Text(c.fullName).tag(c.id)
                        }
                    }
                    .frame(maxWidth: 200)
                }
                .padding(12)
                .background(Color.white)
                .cornerRadius(10)
                .shadow(color: .black.opacity(0.05), radius: 3, y: 1)

                let pending = filteredPending
                if pending.isEmpty {
                    EmptyStateView(icon: "checkmark.circle", message: "No pending actions")
                        .padding(.top, 40)
                } else {
                    ForEach(pending) { reminder in
                        HStack(spacing: 12) {
                            Image(systemName: reminder.dueDate < Date() ? "exclamationmark.circle.fill" : "bell.fill")
                                .foregroundColor(reminder.dueDate < Date() ? .red : .crmOrange)
                                .frame(width: 28)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(reminder.title)
                                    .font(.body.weight(.medium))
                                Text(CRMUtilities.displayDateTimeString(from: reminder.dueDate))
                                    .font(.caption)
                                    .foregroundColor(reminder.dueDate < Date() ? .red : .secondary)
                            }
                            Spacer()
                            if let contact = appState.contacts.first(where: { $0.id == reminder.contactId }) {
                                Text(contact.fullName)
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.crmBlue.opacity(0.1))
                                    .cornerRadius(6)
                            }
                        }
                        .padding(12)
                        .background(Color.white)
                        .cornerRadius(10)
                        .shadow(color: .black.opacity(0.04), radius: 2, y: 1)
                    }
                }
            }
            .padding()
        }
    }

    private var filteredPending: [Reminder] {
        var list = appState.allPendingActions
        if !filterContactId.isEmpty {
            list = list.filter { $0.contactId == filterContactId }
        }
        return list
    }
}

struct HistoricalActivityReport: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var selectedContactId = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Filter
                HStack {
                    Text("Filter by Contact")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Picker("", selection: $selectedContactId) {
                        Text("All Contacts").tag("")
                        ForEach(appState.contacts) { c in
                            Text(c.fullName).tag(c.id)
                        }
                    }
                    .frame(maxWidth: 200)
                }
                .padding(12)
                .background(Color.white)
                .cornerRadius(10)
                .shadow(color: .black.opacity(0.05), radius: 3, y: 1)

                let activities = selectedContactId.isEmpty
                    ? DatabaseManager.shared.searchActivities(query: "")
                    : appState.activitiesForContact(selectedContactId)

                if activities.isEmpty {
                    EmptyStateView(icon: "clock", message: "No historical activity")
                        .padding(.top, 40)
                } else {
                    // Aggregate stats
                    let statCols = sizeClass == .compact
                        ? [GridItem(.flexible()), GridItem(.flexible())]
                        : [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
                    LazyVGrid(columns: statCols, spacing: 12) {
                        SummaryCard(title: "Total", value: "\(activities.count)", icon: "number", color: .crmBlue)
                        SummaryCard(title: "Emails", value: "\(activities.filter { $0.type == .email }.count)", icon: "envelope.fill", color: .crmOrange)
                        SummaryCard(title: "Calls", value: "\(activities.filter { $0.type == .call }.count)", icon: "phone.fill", color: .crmGreen)
                        SummaryCard(title: "Meetings", value: "\(activities.filter { $0.type == .meeting }.count)", icon: "person.2.fill", color: .crmPink)
                    }

                    // Activity list
                    ForEach(activities) { activity in
                        ActivityRow(activity: activity)
                    }
                }
            }
            .padding()
        }
    }
}

struct ContactOverviewReport: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Total contacts header
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(appState.contacts.count)")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundColor(.crmBlue)
                        Text("Total Contacts")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 36))
                        .foregroundColor(.crmBlue.opacity(0.3))
                }
                .padding(20)
                .background(Color.white)
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.05), radius: 4, y: 2)

                // Category breakdown
                Text("By Category")
                    .font(.headline)
                    .foregroundColor(.crmTextOrange)
                    .frame(maxWidth: .infinity, alignment: .leading)

                let catCols = sizeClass == .compact
                    ? [GridItem(.flexible()), GridItem(.flexible())]
                    : [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
                LazyVGrid(columns: catCols, spacing: 10) {
                    ForEach(ContactCategory.allCases) { cat in
                        let count = appState.contacts.filter { $0.hasCategory(cat) }.count
                        HStack(spacing: 10) {
                            Image(systemName: cat.sfSymbol)
                                .foregroundColor(.white)
                                .frame(width: 30, height: 30)
                                .background(cat.color)
                                .cornerRadius(8)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(count)")
                                    .font(.title3.bold())
                                Text(cat.displayName)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .background(Color.white)
                        .cornerRadius(10)
                        .shadow(color: .black.opacity(0.04), radius: 2, y: 1)
                    }
                }
            }
            .padding()
        }
    }
}

struct SalesPipelineReport: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Summary totals
                let activeOutlooks = appState.salesOutlooks.filter { !$0.isArchived }
                let totalValue = activeOutlooks.reduce(0) { $0 + $1.value }
                let totalWeighted = activeOutlooks.reduce(0) { $0 + ($1.value * Double($1.likelihoodRating) / 10.0) }

                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(CRMUtilities.formatCurrency(totalValue))
                            .font(.system(size: 32, weight: .bold))
                            .foregroundColor(.crmGreen)
                        Text("Total Pipeline")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Divider().frame(height: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(CRMUtilities.formatCurrency(totalWeighted))
                            .font(.title2.bold())
                            .foregroundColor(.crmOrange)
                        Text("Weighted")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Divider().frame(height: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(activeOutlooks.count)")
                            .font(.title2.bold())
                            .foregroundColor(.crmBlue)
                        Text("Active Deals")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .padding(20)
                .background(Color.white)
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.05), radius: 4, y: 2)

                // Stage breakdown
                Text("By Stage")
                    .font(.headline)
                    .foregroundColor(.crmTextOrange)
                    .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 0) {
                    ForEach(SalesStage.allCases) { stage in
                        let outlooks = activeOutlooks.filter { $0.stage == stage }
                        let total = outlooks.reduce(0) { $0 + $1.value }
                        let weighted = outlooks.reduce(0) { $0 + ($1.value * Double($1.likelihoodRating) / 10.0) }

                        HStack(spacing: 12) {
                            Image(systemName: stage.sfSymbol)
                                .foregroundColor(.white)
                                .frame(width: 28, height: 28)
                                .background(stage.color)
                                .cornerRadius(6)

                            Text(stage.displayName)
                                .font(.body)

                            Spacer()

                            VStack(alignment: .trailing, spacing: 1) {
                                Text(CRMUtilities.formatCurrency(total))
                                    .font(.body.weight(.semibold))
                                if weighted > 0 {
                                    Text("w: \(CRMUtilities.formatCurrency(weighted))")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                            }

                            Text("\(outlooks.count)")
                                .font(.caption.bold())
                                .foregroundColor(.white)
                                .frame(width: 26, height: 26)
                                .background(outlooks.isEmpty ? Color.gray.opacity(0.3) : stage.color)
                                .cornerRadius(13)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        if stage != SalesStage.allCases.last {
                            Divider().padding(.leading, 56)
                        }
                    }
                }
                .background(Color.white)
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
            }
            .padding()
        }
    }
}

// ============================================================================
// MARK: - SETTINGS VIEW
// ============================================================================

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var syncEnabled = CloudKitSyncEngine.shared.isSyncEnabled
    @State private var showingClearDemo = false
    @State private var selectedLanguage: AppLanguage = {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: "appLanguage") ?? "system") ?? .system
    }()

    var body: some View {
        @Bindable var state = appState
        VStack(spacing: 0) {
            // Header
            HStack {
                Spacer()
                Text("Settings")
                    .font(.title2.bold())
                    .foregroundColor(.white)
                Spacer()
            }
            .padding(.vertical, 16)
            .background(
                LinearGradient(colors: [.crmBlue, .crmDarkBlue], startPoint: .leading, endPoint: .trailing)
            )

            ScrollView {
                VStack(spacing: 16) {
                    // Sync
                    StyledSection(title: "Sync") {
                        Toggle("iCloud Sync", isOn: $syncEnabled)
                            .styledField()
                            .onChange(of: syncEnabled) { _, val in
                                UserDefaults.standard.set(val, forKey: "iCloudSyncEnabled")
                            }
                        if let lastSync = CloudKitSyncEngine.shared.lastSyncDate {
                            HStack {
                                Image(systemName: "checkmark.icloud.fill")
                                    .foregroundColor(.crmGreen)
                                Text("Last synced: \(CRMUtilities.relativeString(from: lastSync))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        SettingsButton(title: "Sync Now", icon: "arrow.triangle.2.circlepath", color: .crmBlue) {
                            Task {
                                await CloudKitSyncEngine.shared.performFullSync(appState: appState)
                            }
                        }
                    }

                    // Language
                    StyledSection(title: "Language") {
                        Picker("Language", selection: $selectedLanguage) {
                            ForEach(AppLanguage.allCases) { lang in
                                Text(lang.displayName).tag(lang)
                            }
                        }
                        .styledField()
                        .onChange(of: selectedLanguage) { _, lang in
                            LanguageManager.shared.setLanguage(lang)
                        }
                    }

                    // Business
                    StyledSection(title: "Business") {
                        SettingsButton(title: "Business Setup", icon: "building.2.fill", color: .crmOrange) {
                            appState.showingBusinessSetup = true
                        }
                        SettingsButton(title: "Products & Services", icon: "shippingbox.fill", color: .crmPink) {
                            // TODO: Products view
                        }
                    }

                    // Data
                    StyledSection(title: "Data") {
                        SettingsButton(title: "Import from Apple Contacts", icon: "person.crop.circle.badge.plus", color: .crmGreen) {
                            appState.showingAppleImport = true
                        }
                        SettingsButton(title: "Import Contacts (CSV)", icon: "square.and.arrow.down.fill", color: .crmBlue) {
                            appState.showingImport = true
                        }
                        SettingsButton(title: "Import vCard (.vcf)", icon: "person.text.rectangle", color: .crmOrange) {
                            appState.showingVCardImport = true
                        }
                        if let url = appState.exportContactsCSV() {
                            ShareLink(item: url) {
                                HStack {
                                    Image(systemName: "square.and.arrow.up.fill")
                                        .foregroundColor(.crmGreen)
                                        .frame(width: 28)
                                    Text("Export Contacts (CSV)")
                                        .foregroundColor(.primary)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .padding(12)
                                .background(Color.white)
                                .cornerRadius(10)
                                .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
                            }
                            .buttonStyle(.plain)
                        }
                        SettingsButton(title: "Contact Form Customization", icon: "slider.horizontal.3", color: .crmPink) {
                            appState.showingFormCustomizer = true
                        }
                    }

                    // About
                    // Demo Data
                    StyledSection(title: "Demo Data") {
                        if appState.hasDemoData {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.crmGreen)
                                Text("Demo data is loaded")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            SettingsButton(title: "Clear Demo Data", icon: "trash.fill", color: .red) {
                                showingClearDemo = true
                            }
                        } else {
                            Text("Load sample contacts, deals, activities, and reminders to explore the app. All demo data is prefixed with \"DEMO -\" for easy identification.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            SettingsButton(title: "Load Demo Data", icon: "square.and.arrow.down.on.square.fill", color: .crmGreen) {
                                appState.loadDemoData()
                            }
                        }
                    }

                    StyledSection(title: "About") {
                        HStack {
                            Image(systemName: "chart.bar.doc.horizontal.fill")
                                .font(.title2)
                                .foregroundColor(.crmBlue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Cloudless CRM")
                                    .font(.body.bold())
                                Text("By Wheelbarrow Industries / Vibin Labs")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text("v1.0")
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.crmBlue.opacity(0.1))
                                .cornerRadius(6)
                        }
                        .padding(12)
                        .background(Color.white)
                        .cornerRadius(10)
                    }

                    // More Apps
                    StyledSection(title: "More Apps") {
                        WBIMarketingSection()
                    }
                }
                .padding(20)
            }
            .background(Color.crmLightBlue)
        }
        .sheet(isPresented: $state.showingBusinessSetup) {
            BusinessSetupView()
        }
        .sheet(isPresented: $state.showingImport) {
            CSVImportView()
        }
        .sheet(isPresented: $state.showingAppleImport) {
            AppleContactsImportView()
        }
        .sheet(isPresented: $state.showingVCardImport) {
            VCardImportView()
        }
        .sheet(isPresented: $state.showingFormCustomizer) {
            ContactFormCustomizerView()
        }
        .alert("Clear Demo Data", isPresented: $showingClearDemo) {
            Button("Cancel", role: .cancel) { }
            Button("Clear", role: .destructive) {
                appState.clearDemoData()
            }
        } message: {
            Text("This will remove all contacts, activities, deals, and reminders prefixed with \"DEMO -\". Your real data will not be affected.")
        }
    }
}

/// Styled button row for settings
struct SettingsButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .frame(width: 28)
                Text(title)
                    .foregroundColor(.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(12)
            .background(Color.white)
            .cornerRadius(10)
            .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
        }
        .buttonStyle(.plain)
    }
}

// ============================================================================
// MARK: - BUSINESS SETUP VIEW
// ============================================================================

struct BusinessSetupView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var businessName = ""
    @State private var address = ""
    @State private var city = ""
    @State private var state = ""
    @State private var zip = ""
    @State private var phone = ""
    @State private var phone2 = ""
    @State private var phone3 = ""
    @State private var email = ""
    @State private var email2 = ""
    @State private var email3 = ""
    @State private var contactPerson = ""
    @State private var contactPerson2 = ""
    @State private var website = ""

    var body: some View {
        VStack(spacing: 0) {
            FormHeader(title: "Business Setup", onCancel: { dismiss() }, onSave: { saveBiz() })

            ScrollView {
                VStack(spacing: 16) {
                    StyledSection(title: "Business") {
                        TextField("Business Name", text: $businessName).styledField()
                        TextField("Address", text: $address).styledField()
                        AdaptiveCityStateZip(city: $city, state: $state, zip: $zip)
                        TextField("Website", text: $website).styledField()
                    }

                    StyledSection(title: "People") {
                        TextField("Primary Contact", text: $contactPerson).styledField()
                        TextField("Secondary Contact", text: $contactPerson2).styledField()
                    }

                    StyledSection(title: "Phones") {
                        TextField("Phone", text: $phone).styledField()
                        TextField("Phone 2", text: $phone2).styledField()
                        TextField("Phone 3", text: $phone3).styledField()
                    }

                    StyledSection(title: "Emails") {
                        TextField("Email", text: $email).styledField()
                        TextField("Email 2", text: $email2).styledField()
                        TextField("Email 3", text: $email3).styledField()
                    }
                }
                .padding(20)
            }
            .background(Color.crmLightBlue)
        }
        .onAppear {
            if let b = appState.businessInfo {
                businessName = b.businessName; address = b.address
                city = b.city; state = b.state; zip = b.zip
                phone = b.phone; phone2 = b.phone2; phone3 = b.phone3
                email = b.email; email2 = b.email2; email3 = b.email3
                contactPerson = b.contactPerson; contactPerson2 = b.contactPerson2
                website = b.website
            }
        }
    }

    private func saveBiz() {
        let info = BusinessInfo(
            id: appState.businessInfo?.id ?? UUID().uuidString,
            businessName: businessName, address: address,
            city: city, state: state, zip: zip,
            phone: phone, phone2: phone2, phone3: phone3,
            email: email, email2: email2, email3: email3,
            contactPerson: contactPerson, contactPerson2: contactPerson2,
            website: website, logoPath: "", modifiedAt: Date()
        )
        appState.saveBusinessInfo(info)
        dismiss()
    }
}

// ============================================================================
// MARK: - CSV IMPORT VIEW
// ============================================================================

struct CSVImportView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var showFilePicker = false
    @State private var importResult: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Import Contacts")
                    .font(.title2.bold())

                Button {
                    showFilePicker = true
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.badge.plus")
                            .font(.system(size: 40))
                        Text("Select CSV File")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(40)
                    .background(Color.crmOffWhite)
                    .cornerRadius(16)
                }
                .buttonStyle(.plain)

                if let result = importResult {
                    Text(result)
                        .foregroundColor(.crmGreen)
                        .font(.headline)
                }

                // Import History
                if !appState.importRecords.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Import History")
                            .font(.headline)
                        ForEach(appState.importRecords) { record in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(record.fileName).font(.body)
                                    Text(CRMUtilities.displayDateTimeString(from: record.importDate))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Text("\(record.recordCount) records")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding()
                    .background(Color.crmOffWhite)
                    .cornerRadius(12)
                }

                Spacer()
            }
            .padding()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
            .fileImporter(isPresented: $showFilePicker, allowedContentTypes: [UTType.commaSeparatedText]) { result in
                switch result {
                case .success(let url):
                    // Auto-map: use first row headers as both key and value
                    guard url.startAccessingSecurityScopedResource() else { return }
                    defer { url.stopAccessingSecurityScopedResource() }

                    let autoMapping: [String: String] = [
                        "First Name": "firstName", "Last Name": "lastName",
                        "Email": "email", "Phone": "phone",
                        "Company": "company", "Job Title": "jobTitle",
                        "Category": "category", "Industry": "industry",
                        "Address": "address", "City": "city",
                        "State": "state", "Zip": "zip", "Country": "country",
                        "Website": "website", "LinkedIn": "linkedIn",
                        "first_name": "firstName", "last_name": "lastName",
                        "email": "email", "phone": "phone",
                        "company": "company"
                    ]
                    let count = appState.importCSV(url: url, mapping: autoMapping)
                    importResult = "Successfully imported \(count) contacts"
                case .failure(let error):
                    importResult = "Error: \(error.localizedDescription)"
                }
            }
        }
    }
}

// ============================================================================
// MARK: - VCARD IMPORT VIEW
// ============================================================================

struct VCardImportView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var showFilePicker = false
    @State private var importResult: (imported: Int, skipped: Int)?

    var body: some View {
        VStack(spacing: 0) {
            FormHeader(title: "Import vCard", onCancel: { dismiss() }, onSave: {}, saveDisabled: true)

            VStack(spacing: 20) {
                Spacer()

                if let result = importResult {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.crmGreen)
                    Text("Import Complete")
                        .font(.title2.bold())
                    Text("\(result.imported) contacts imported")
                        .font(.headline)
                        .foregroundColor(.crmGreen)
                    if result.skipped > 0 {
                        Text("\(result.skipped) skipped (duplicates or no name)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Button("Done") { dismiss() }
                        .buttonStyle(.borderedProminent)
                        .tint(.crmBlue)
                } else {
                    Image(systemName: "person.text.rectangle")
                        .font(.system(size: 50))
                        .foregroundColor(.crmOrange)
                    Text("Import a vCard File")
                        .font(.title3.bold())
                    Text("Supports .vcf files from Outlook, Apple Contacts, Google, and other contact apps. Single or multi-contact files supported.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)

                    Button {
                        showFilePicker = true
                    } label: {
                        HStack {
                            Image(systemName: "doc.badge.plus")
                            Text("Select .vcf File")
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .foregroundColor(.white)
                        .background(Color.crmOrange)
                        .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()
            }
            .padding()
            .background(Color.crmLightBlue)
        }
        .fileImporter(isPresented: $showFilePicker, allowedContentTypes: [.vCard]) { result in
            switch result {
            case .success(let url):
                guard url.startAccessingSecurityScopedResource() else { return }
                defer { url.stopAccessingSecurityScopedResource() }
                let r = appState.importVCard(url: url)
                withAnimation { importResult = r }
            case .failure(let error):
                print("[vcard] Import error: \(error)")
            }
        }
    }
}

// ============================================================================
// MARK: - APPLE CONTACTS IMPORT VIEW
// ============================================================================

/// Wrapper to make CNContact identifiable by its identifier
struct AppleContactItem: Identifiable {
    let id: String
    let cnContact: CNContact
    // Pre-computed for fast rendering
    let fullName: String
    let company: String
    let email: String
    let initials: String

    init(id: String, cnContact: CNContact) {
        self.id = id
        self.cnContact = cnContact
        let fn = cnContact.givenName
        let ln = cnContact.familyName
        self.fullName = "\(fn) \(ln)".trimmingCharacters(in: .whitespaces)
        self.company = cnContact.organizationName
        self.email = (cnContact.emailAddresses.first?.value as String?) ?? ""
        let f = fn.prefix(1).uppercased()
        let l = ln.prefix(1).uppercased()
        self.initials = "\(f)\(l)"
    }
}

struct AppleContactsImportView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var appleContacts: [AppleContactItem] = []
    @State private var selectedIds: Set<String> = []
    @State private var searchText = ""
    @State private var isLoading = true
    @State private var permissionDenied = false
    @State private var importResult: (imported: Int, skipped: Int)?

    var body: some View {
        VStack(spacing: 0) {
            FormHeader(
                title: "Import from Contacts",
                onCancel: { dismiss() },
                onSave: { importSelected() },
                saveDisabled: selectedIds.isEmpty
            )

            if permissionDenied {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "person.crop.circle.badge.exclamationmark")
                        .font(.system(size: 50))
                        .foregroundColor(.secondary)
                    Text("Contact Access Denied")
                        .font(.title3.bold())
                    Text("Please enable Contacts access in System Settings > Privacy & Security > Contacts")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)

                    Button {
                        #if os(macOS)
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Contacts") {
                            NSWorkspace.shared.open(url)
                        }
                        #else
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                        #endif
                    } label: {
                        HStack {
                            Image(systemName: "gear")
                            Text("Open Settings")
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .foregroundColor(.white)
                        .background(Color.crmBlue)
                        .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 12)

                    Spacer()
                }
            } else if isLoading {
                VStack {
                    Spacer()
                    ProgressView("Loading contacts...")
                    Spacer()
                }
            } else if let result = importResult {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.crmGreen)
                    Text("Import Complete")
                        .font(.title2.bold())
                    Text("\(result.imported) contacts imported")
                        .font(.headline)
                        .foregroundColor(.crmGreen)
                    if result.skipped > 0 {
                        Text("\(result.skipped) skipped (duplicates)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button("Done") { dismiss() }
                        .buttonStyle(.borderedProminent)
                        .tint(.crmBlue)
                        .padding(.bottom, 40)
                }
            } else {
                // Toolbar: search + select controls
                VStack(spacing: 8) {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        TextField("Search contacts...", text: $searchText)
                            .textFieldStyle(.plain)
                    }
                    .padding(10)
                    .background(Color.white)
                    .cornerRadius(10)
                    .shadow(color: .black.opacity(0.06), radius: 3, y: 1)

                    HStack {
                        Button("Select All") {
                            selectedIds = Set(filteredContacts.map { $0.id })
                        }
                        .font(.caption)
                        .buttonStyle(.bordered)

                        Button("Deselect All") {
                            selectedIds.removeAll()
                        }
                        .font(.caption)
                        .buttonStyle(.bordered)

                        Spacer()

                        Text("\(selectedIds.count) of \(appleContacts.count) selected")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                // Contact list with checkboxes
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(filteredContacts) { item in
                            HStack(spacing: 12) {
                                Image(systemName: selectedIds.contains(item.id) ? "checkmark.square.fill" : "square")
                                    .foregroundColor(selectedIds.contains(item.id) ? .crmBlue : .secondary)
                                    .font(.title3)

                                AvatarView(initials: item.initials, color: .crmBlue, size: 36)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.fullName.isEmpty ? "(No Name)" : item.fullName)
                                        .font(.body.weight(.medium))
                                    if !item.company.isEmpty {
                                        Text(item.company)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                Spacer()

                                if !item.email.isEmpty {
                                    Text(item.email)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(selectedIds.contains(item.id) ? Color.crmBlue.opacity(0.08) : Color.white)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if selectedIds.contains(item.id) {
                                    selectedIds.remove(item.id)
                                } else {
                                    selectedIds.insert(item.id)
                                }
                            }

                            Divider().padding(.leading, 70)
                        }
                    }
                }

                // Import button
                Button {
                    importSelected()
                } label: {
                    HStack {
                        Image(systemName: "square.and.arrow.down.fill")
                        Text("Import Selected (\(selectedIds.count))")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .foregroundColor(.white)
                    .background(selectedIds.isEmpty ? Color.gray : Color.crmBlue)
                    .cornerRadius(12)
                }
                .buttonStyle(.plain)
                .disabled(selectedIds.isEmpty)
                .padding(16)
            }
        }
        .background(Color.crmLightBlue)
        .onAppear { loadContacts() }
    }

    private var filteredContacts: [AppleContactItem] {
        guard !searchText.isEmpty else { return appleContacts }
        let q = searchText.lowercased()
        return appleContacts.filter {
            $0.fullName.lowercased().contains(q) ||
            $0.company.lowercased().contains(q) ||
            $0.email.lowercased().contains(q)
        }
    }

    private func loadContacts() {
        let store = CNContactStore()
        store.requestAccess(for: .contacts) { granted, _ in
            DispatchQueue.main.async {
                if granted {
                    let cnContacts = appState.fetchAppleContacts()
                    appleContacts = cnContacts.map { AppleContactItem(id: $0.identifier, cnContact: $0) }
                    isLoading = false
                } else {
                    permissionDenied = true
                    isLoading = false
                }
            }
        }
    }

    private func importSelected() {
        let selectedContacts = appleContacts
            .filter { selectedIds.contains($0.id) }
            .map { $0.cnContact }
        let result = appState.importAppleContacts(selectedContacts)
        withAnimation {
            importResult = result
        }
    }
}

// ============================================================================
// MARK: - CONTACT FORM CUSTOMIZER
// ============================================================================

struct ContactFormCustomizerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var config = ContactFormConfig.load()
    @State private var showPreview = false

    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                // Left: field list editor
                VStack {
                    Text("Drag to reorder fields, toggle visibility")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal)

                    List {
                        ForEach(config.fieldOrder, id: \.self) { field in
                            HStack {
                                Image(systemName: config.hiddenFields.contains(field) ? "eye.slash" : "eye")
                                    .foregroundColor(config.hiddenFields.contains(field) ? .secondary : .crmBlue)
                                    .onTapGesture {
                                        if config.hiddenFields.contains(field) {
                                            config.hiddenFields.removeAll { $0 == field }
                                        } else {
                                            config.hiddenFields.append(field)
                                        }
                                    }
                                Text(field.camelCaseToTitle)
                                    .strikethrough(config.hiddenFields.contains(field))
                            }
                        }
                        .onMove { source, destination in
                            config.fieldOrder.move(fromOffsets: source, toOffset: destination)
                        }
                    }
                    .listStyle(.plain)
                }

                Divider()

                // Right: live preview
                VStack(alignment: .leading, spacing: 4) {
                    Text("Form Preview")
                        .font(.headline)
                        .foregroundColor(.crmTextOrange)
                        .padding(.bottom, 4)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(config.fieldOrder.filter { !config.hiddenFields.contains($0) }, id: \.self) { field in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(field.camelCaseToTitle)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(Color.crmOffWhite)
                                        .frame(height: 32)
                                        .overlay(
                                            Text("Enter \(field.camelCaseToTitle.lowercased())...")
                                                .font(.caption)
                                                .foregroundColor(.secondary.opacity(0.5))
                                                .padding(.horizontal, 8),
                                            alignment: .leading
                                        )
                                }
                            }
                        }
                        .padding()
                    }
                }
                .frame(minWidth: 250)
                .padding()
            }
            .navigationTitle("Customize Contact Form")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { EditButton() }
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        config.save()
                        dismiss()
                    }
                }
                #if os(iOS)
                ToolbarItem(placement: .bottomBar) {
                    Button("Revert to Factory") {
                        config = .factory
                    }
                }
                #else
                ToolbarItem(placement: .automatic) {
                    Button("Revert to Factory") {
                        config = .factory
                    }
                }
                #endif
            }
        }
    }
}

extension String {
    var camelCaseToTitle: String {
        unicodeScalars.reduce("") { result, scalar in
            if CharacterSet.uppercaseLetters.contains(scalar) {
                return result + " " + String(scalar)
            }
            return result + String(scalar)
        }
        .trimmingCharacters(in: .whitespaces)
        .prefix(1).uppercased() + dropFirst()
    }
}

// ============================================================================
// MARK: - GLOBAL SEARCH VIEW
// ============================================================================

struct GlobalSearchView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            VStack {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search contacts, activities, deals...", text: $searchText)
                        .textFieldStyle(.plain)
                }
                .padding(12)
                .background(Color.crmOffWhite)
                .cornerRadius(10)
                .padding()

                if searchText.count >= 2 {
                    let contacts = DatabaseManager.shared.searchContacts(query: searchText)
                    let activities = DatabaseManager.shared.searchActivities(query: searchText)

                    List {
                        if !contacts.isEmpty {
                            Section("Contacts (\(contacts.count))") {
                                ForEach(contacts) { c in
                                    Button {
                                        appState.selectedContact = c
                                        appState.selectedTab = .contacts
                                        dismiss()
                                    } label: {
                                        ContactListItem(contact: c)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        if !activities.isEmpty {
                            Section("Activities (\(activities.count))") {
                                ForEach(activities) { a in
                                    HStack {
                                        Image(systemName: a.type.sfSymbol)
                                            .foregroundColor(.crmBlue)
                                        VStack(alignment: .leading) {
                                            Text(a.subject.isEmpty ? a.type.rawValue : a.subject)
                                                .font(.body)
                                            Text(CRMUtilities.displayDateTimeString(from: a.date))
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                            }
                        }

                        if contacts.isEmpty && activities.isEmpty {
                            Text("No results found")
                                .foregroundColor(.secondary)
                        }
                    }
                    .listStyle(.plain)
                } else {
                    Spacer()
                    Text("Type at least 2 characters to search")
                        .foregroundColor(.secondary)
                    Spacer()
                }
            }
            .navigationTitle("Search")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
    }
}

// ============================================================================
// MARK: - STYLED FORM COMPONENTS
// ============================================================================

/// Blue gradient header bar for form modals
struct FormHeader: View {
    let title: String
    let onCancel: () -> Void
    let onSave: () -> Void
    var saveDisabled: Bool = false

    var body: some View {
        HStack {
            Button(action: onCancel) {
                Text("Cancel")
                    .foregroundColor(.white.opacity(0.9))
            }
            .buttonStyle(.plain)

            Spacer()

            Text(title)
                .font(.title2.bold())
                .foregroundColor(.white)

            Spacer()

            Button(action: onSave) {
                Text("Save")
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .background(saveDisabled ? Color.white.opacity(0.2) : Color.white.opacity(0.3))
                    .cornerRadius(8)
            }
            .buttonStyle(.plain)
            .disabled(saveDisabled)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(
            LinearGradient(colors: [.crmBlue, .crmDarkBlue], startPoint: .leading, endPoint: .trailing)
        )
    }
}

/// Styled section header with orange title
struct StyledSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundColor(.crmTextOrange)
                .padding(.leading, 4)
            content()
        }
        .padding(16)
        .background(Color.white.opacity(0.6))
        .cornerRadius(12)
    }
}

/// View modifier for styled text fields
struct StyledFieldModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .padding(12)
            .background(Color.white)
            .cornerRadius(10)
            .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.15), lineWidth: 1))
    }
}

extension View {
    func styledField() -> some View {
        modifier(StyledFieldModifier())
    }
}

/// Styled text editor for multi-line input
struct StyledTextEditor: View {
    @Binding var text: String
    var minHeight: CGFloat = 60

    var body: some View {
        TextEditor(text: $text)
            .frame(minHeight: minHeight)
            .padding(4)
            .background(Color.white)
            .cornerRadius(10)
            .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.15), lineWidth: 1))
    }
}

/// Tile selector grid for enum choices
struct TileSelector<T: Hashable & Identifiable>: View {
    let items: [T]
    @Binding var selection: T
    let label: (T) -> String
    let icon: (T) -> String
    let color: (T) -> Color
    var columns: Int = 3

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(items) { item in
                let isSelected = item == selection
                Button {
                    selection = item
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: icon(item))
                            .font(.caption)
                        Text(label(item))
                            .font(.caption)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 6)
                    .foregroundColor(isSelected ? .white : color(item))
                    .background(isSelected ? color(item) : color(item).opacity(0.12))
                    .cornerRadius(10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(isSelected ? Color.clear : color(item).opacity(0.3), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Multi-select tile selector grid for enum choices (e.g. categories)
struct MultiTileSelector<T: Hashable & Identifiable>: View {
    let items: [T]
    @Binding var selection: Set<T>
    let label: (T) -> String
    let icon: (T) -> String
    let color: (T) -> Color
    var columns: Int = 3

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(items) { item in
                let isSelected = selection.contains(item)
                Button {
                    if isSelected {
                        selection.remove(item)
                        if selection.isEmpty { selection.insert(item) } // keep at least one
                    } else {
                        selection.insert(item)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isSelected ? "checkmark.square.fill" : icon(item))
                            .font(.caption)
                        Text(label(item))
                            .font(.caption)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 6)
                    .foregroundColor(isSelected ? .white : color(item))
                    .background(isSelected ? color(item) : color(item).opacity(0.12))
                    .cornerRadius(10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(isSelected ? Color.clear : color(item).opacity(0.3), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Shows multiple category badges in a horizontal flow
struct CategoryBadges: View {
    let categories: [ContactCategory]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(categories) { cat in
                CategoryBadge(category: cat)
            }
        }
    }
}

/// Adaptive City/State/Zip row — HStack on wide, VStack on compact
struct AdaptiveCityStateZip: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Binding var city: String
    @Binding var state: String
    @Binding var zip: String

    var body: some View {
        if sizeClass == .compact {
            VStack(spacing: 8) {
                TextField("City", text: $city).styledField()
                HStack(spacing: 8) {
                    TextField("State", text: $state).styledField()
                    TextField("Zip", text: $zip).styledField()
                }
            }
        } else {
            HStack(spacing: 8) {
                TextField("City", text: $city).styledField()
                TextField("State", text: $state).styledField().frame(width: 100)
                TextField("Zip", text: $zip).styledField().frame(width: 100)
            }
        }
    }
}

// ============================================================================
// MARK: - SHARED UI COMPONENTS
// ============================================================================

struct AvatarView: View {
    let initials: String
    let color: Color
    let size: CGFloat
    var photoPath: String = ""

    private var photoURL: URL? {
        guard !photoPath.isEmpty else { return nil }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent(photoPath)
    }

    var body: some View {
        Group {
            if let url = photoURL, FileManager.default.fileExists(atPath: url.path) {
                #if os(macOS)
                if let nsImg = NSImage(contentsOf: url) {
                    Image(nsImage: nsImg)
                        .resizable()
                        .scaledToFill()
                }
                #else
                if let uiImg = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: uiImg)
                        .resizable()
                        .scaledToFill()
                }
                #endif
            } else {
                Text(initials)
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundColor(.white)
            }
        }
        .frame(width: size, height: size)
        .background(color)
        .clipShape(Circle())
    }
}

struct CategoryBadge: View {
    let category: ContactCategory

    var body: some View {
        Text(category.displayName)
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundColor(.white)
            .background(category.color)
            .cornerRadius(4)
    }
}

struct StageBadge: View {
    let stage: SalesStage

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: stage.sfSymbol)
                .font(.caption2)
            Text(stage.displayName)
                .font(.caption2)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .foregroundColor(.white)
        .background(stage.color)
        .cornerRadius(4)
    }
}

struct QuickActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.body)
                Text(title)
                    .font(.caption2)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                LinearGradient(colors: [color, color.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
    }
}

struct EmptyStateView: View {
    let icon: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundColor(.secondary.opacity(0.5))
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(40)
    }
}

/// Compact single-line reminder row for Today view
struct CompactReminderRow: View {
    @Environment(AppState.self) private var appState
    let reminder: Reminder

    private var isOverdue: Bool { !reminder.isCompleted && reminder.dueDate < Date() }

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isOverdue ? Color.red : .crmBlue)
                .frame(width: 6, height: 6)

            Text(reminder.title)
                .font(.caption)
                .lineLimit(1)

            Spacer()

            if let contact = appState.contacts.first(where: { $0.id == reminder.contactId }) {
                Text(contact.fullName)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Text(CRMUtilities.relativeString(from: reminder.dueDate))
                .font(.caption2)
                .foregroundColor(isOverdue ? .red : .secondary)

            Button {
                appState.completeReminder(reminder)
            } label: {
                Image(systemName: "checkmark.circle")
                    .font(.caption)
                    .foregroundColor(.crmGreen)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }
}

struct DetailTabButton: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.body)
                Text(title)
                    .font(.caption2.bold())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .foregroundColor(isSelected ? .white : color)
            .background(isSelected ? color : color.opacity(0.1))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.clear : color.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct CategoryFilterChip: View {
    let label: String
    let isSelected: Bool
    var color: Color = .crmBlue
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .foregroundColor(isSelected ? .white : .primary)
                .background(isSelected ? color : Color.crmOffWhite)
                .cornerRadius(14)
        }
        .buttonStyle(.plain)
    }
}
