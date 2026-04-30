// ============================================================================
// CloudlessCRMApp.swift
// Cloudless CRM — Simplified CRM for Small Business (macOS & iPad)
// ============================================================================
//
// App entry point, AppState, Data Models, Database Manager,
// Core Data Persistence, CloudKit Sync Engine, Helper Utilities
//
// ============================================================================

import SwiftUI
import SQLite3
import CoreData
import Contacts
import UniformTypeIdentifiers
import UserNotifications

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// ============================================================================
// MARK: - APP ENTRY POINT
// ============================================================================

@main
struct CloudlessCRMApp: App {
    @State private var appState = AppState()
    @State private var syncEngine = CloudKitSyncEngine.shared
    @ObservedObject private var languageManager = LanguageManager.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        WBIMarketing.currentAppId = "cloudlesscrm"
        LanguageManager.shared.applyStoredLanguage()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
                .environment(\.locale, languageManager.currentLocale)
                .onAppear {
                    appState.initialize()

                    // Request notification permission for reminders
                    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in }

                    // On launch: push local data, then pull from other devices
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        syncEngine.pushAllToCoreData()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                            syncEngine.pullFromCoreData()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                                appState.reloadContacts()
                                appState.reloadAllOutlooks()
                                appState.reloadReminders()
                                appState.reloadProducts()
                            }
                        }
                    }
                }
        }
        #if os(macOS)
        .defaultSize(width: 1200, height: 750)
        #endif
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                syncEngine.pullFromCoreData()
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                    appState.reloadContacts()
                    appState.reloadAllOutlooks()
                    appState.reloadReminders()
                }
            case .background:
                syncEngine.pushAllToCoreData()
            default:
                break
            }
        }
    }
}

// ============================================================================
// MARK: - APP STATE
// ============================================================================

@MainActor
@Observable
class AppState {
    // MARK: - Data State
    var contacts: [Contact] = []
    var activities: [String: [Activity]] = [:]      // contactId -> activities
    var salesOutlooks: [SalesOutlook] = []
    var reminders: [Reminder] = []
    var attachments: [String: [Attachment]] = [:]    // contactId -> attachments
    var businessInfo: BusinessInfo?
    var products: [CRMProduct] = []
    var importRecords: [ImportRecord] = []

    // MARK: - UI State
    var selectedTab: NavigationTab = .today
    var selectedContact: Contact? = nil
    var searchText: String = ""
    var showingContactForm: Bool = false
    var editingContact: Contact? = nil
    var showingActivityForm: Bool = false
    var showingOutlookForm: Bool = false
    var editingOutlook: SalesOutlook? = nil
    var showingReminderForm: Bool = false
    var editingReminder: Reminder? = nil
    var showingSettings: Bool = false
    var showingBusinessSetup: Bool = false
    var showingImport: Bool = false
    var showingReports: Bool = false
    var showingFormCustomizer: Bool = false
    var calendarViewMode: CalendarViewMode = .week
    var selectedCalendarDate: Date = Date()
    var pipelineViewMode: PipelineViewMode = .tile
    var showingGlobalSearch: Bool = false
    var globalSearchText: String = ""
    var showingActivityEdit: Activity? = nil
    var showingAppleImport: Bool = false
    var showingVCardImport: Bool = false

    // Auto-save
    private var saveTask: Task<Void, Never>?

    // MARK: - Initialization
    func initialize() {
        DatabaseManager.shared.createTables()
        reloadContacts()
        reloadAllOutlooks()
        reloadReminders()
        reloadProducts()
        loadBusinessInfo()
        loadImportRecords()
    }

    // MARK: - Contact Operations

    func reloadContacts() {
        contacts = DatabaseManager.shared.fetchActiveContacts()
    }

    var filteredContacts: [Contact] {
        guard !searchText.isEmpty else { return contacts }
        let query = searchText.lowercased()
        return contacts.filter {
            $0.firstName.lowercased().contains(query) ||
            $0.lastName.lowercased().contains(query) ||
            $0.company.lowercased().contains(query) ||
            $0.email.lowercased().contains(query) ||
            $0.phone.lowercased().contains(query)
        }
    }

    func createContact(_ contact: Contact) {
        DatabaseManager.shared.insertContact(contact)
        reloadContacts()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func updateContact(_ contact: Contact) {
        var updated = contact
        updated.modifiedAt = Date()
        DatabaseManager.shared.updateContact(updated)
        reloadContacts()
        if selectedContact?.id == updated.id { selectedContact = updated }
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func deleteContact(_ contact: Contact) {
        DatabaseManager.shared.softDeleteContact(id: contact.id)
        if selectedContact?.id == contact.id { selectedContact = nil }
        reloadContacts()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func findPotentialDuplicates(firstName: String, lastName: String, company: String) -> [Contact] {
        guard !firstName.isEmpty || !lastName.isEmpty else { return [] }
        let fn = firstName.lowercased()
        let ln = lastName.lowercased()
        let co = company.lowercased()
        return contacts.filter { c in
            let fnMatch = !fn.isEmpty && c.firstName.lowercased().hasPrefix(fn)
            let lnMatch = !ln.isEmpty && c.lastName.lowercased().hasPrefix(ln)
            let coMatch = !co.isEmpty && c.company.lowercased().contains(co)
            return (fnMatch && lnMatch) || (fnMatch && coMatch) || (lnMatch && coMatch)
        }
    }

    // MARK: - Activity Operations

    func reloadActivities(for contactId: String) {
        activities[contactId] = DatabaseManager.shared.fetchActivitiesForContact(contactId)
    }

    func activitiesForContact(_ contactId: String) -> [Activity] {
        if activities[contactId] == nil { reloadActivities(for: contactId) }
        return activities[contactId] ?? []
    }

    func logActivity(_ activity: Activity) {
        DatabaseManager.shared.insertActivity(activity)
        reloadActivities(for: activity.contactId)
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func updateActivity(_ activity: Activity) {
        var updated = activity
        updated.modifiedAt = Date()
        DatabaseManager.shared.updateActivity(updated)
        reloadActivities(for: activity.contactId)
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func deleteActivity(_ activity: Activity) {
        DatabaseManager.shared.softDeleteActivity(id: activity.id)
        reloadActivities(for: activity.contactId)
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    // MARK: - Sales Outlook Operations

    func reloadAllOutlooks() {
        salesOutlooks = DatabaseManager.shared.fetchActiveOutlooks()
    }

    func outlooksForContact(_ contactId: String) -> [SalesOutlook] {
        salesOutlooks.filter { $0.contactId == contactId }
    }

    func createOutlook(_ outlook: SalesOutlook) {
        DatabaseManager.shared.insertOutlook(outlook)
        reloadAllOutlooks()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func updateOutlook(_ outlook: SalesOutlook) {
        var updated = outlook
        updated.modifiedAt = Date()
        DatabaseManager.shared.updateOutlook(updated)
        reloadAllOutlooks()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func deleteOutlook(_ outlook: SalesOutlook) {
        DatabaseManager.shared.softDeleteOutlook(id: outlook.id)
        reloadAllOutlooks()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func archiveOutlook(_ outlook: SalesOutlook) {
        var updated = outlook
        updated.isArchived = true
        updated.modifiedAt = Date()
        DatabaseManager.shared.updateOutlook(updated)
        reloadAllOutlooks()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    // MARK: - Reminder Operations

    func reloadReminders() {
        reminders = DatabaseManager.shared.fetchActiveReminders()
    }

    func createReminder(_ reminder: Reminder) {
        DatabaseManager.shared.insertReminder(reminder)
        reloadReminders()
        scheduleNotification(for: reminder)
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func completeReminder(_ reminder: Reminder) {
        var updated = reminder
        updated.isCompleted = true
        updated.completedAt = Date()
        updated.modifiedAt = Date()
        DatabaseManager.shared.updateReminder(updated)
        removeNotification(for: reminder.id)

        // If recurring, create a new reminder
        if reminder.isRecurring && reminder.recurringIntervalDays > 0 {
            let nextDue = Calendar.current.date(byAdding: .day, value: reminder.recurringIntervalDays, to: reminder.dueDate) ?? Date()
            let newReminder = Reminder(
                id: UUID().uuidString,
                contactId: reminder.contactId,
                title: reminder.title,
                notes: reminder.notes,
                dueDate: nextDue,
                isRecurring: true,
                recurringIntervalDays: reminder.recurringIntervalDays,
                isCompleted: false,
                completedAt: nil,
                isDeleted: false,
                createdAt: Date(),
                modifiedAt: Date()
            )
            DatabaseManager.shared.insertReminder(newReminder)
            scheduleNotification(for: newReminder)
        }

        reloadReminders()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func dismissReminder(_ reminder: Reminder) {
        // Snooze by 1 day
        var updated = reminder
        updated.dueDate = Calendar.current.date(byAdding: .day, value: 1, to: reminder.dueDate) ?? Date()
        updated.modifiedAt = Date()
        DatabaseManager.shared.updateReminder(updated)
        removeNotification(for: reminder.id)
        scheduleNotification(for: updated)
        reloadReminders()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func deleteReminder(_ reminder: Reminder) {
        DatabaseManager.shared.softDeleteReminder(id: reminder.id)
        removeNotification(for: reminder.id)
        reloadReminders()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    // MARK: - Notification Helpers

    private func scheduleNotification(for reminder: Reminder) {
        let content = UNMutableNotificationContent()
        content.title = "CRM Reminder"
        content.body = reminder.title
        content.sound = .default

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.dueDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func removeNotification(for id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    // MARK: - Attachment Operations

    func reloadAttachments(for contactId: String) {
        attachments[contactId] = DatabaseManager.shared.fetchAttachmentsForContact(contactId)
    }

    func attachmentsForContact(_ contactId: String) -> [Attachment] {
        if attachments[contactId] == nil { reloadAttachments(for: contactId) }
        return attachments[contactId] ?? []
    }

    func addAttachment(_ attachment: Attachment) {
        DatabaseManager.shared.insertAttachment(attachment)
        reloadAttachments(for: attachment.contactId)
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func deleteAttachment(_ attachment: Attachment) {
        // Delete the actual file
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let fileURL = documentsURL.appendingPathComponent(attachment.filePath)
        try? FileManager.default.removeItem(at: fileURL)

        DatabaseManager.shared.softDeleteAttachment(id: attachment.id)
        reloadAttachments(for: attachment.contactId)
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    // MARK: - Business & Product Operations

    func loadBusinessInfo() {
        businessInfo = DatabaseManager.shared.fetchBusinessInfo()
    }

    func saveBusinessInfo(_ info: BusinessInfo) {
        DatabaseManager.shared.upsertBusinessInfo(info)
        businessInfo = info
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func reloadProducts() {
        products = DatabaseManager.shared.fetchActiveProducts()
    }

    func createProduct(_ product: CRMProduct) {
        DatabaseManager.shared.insertProduct(product)
        reloadProducts()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func updateProduct(_ product: CRMProduct) {
        var updated = product
        updated.modifiedAt = Date()
        DatabaseManager.shared.updateProduct(updated)
        reloadProducts()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func deleteProduct(_ product: CRMProduct) {
        DatabaseManager.shared.softDeleteProduct(id: product.id)
        reloadProducts()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    // MARK: - Import/Export

    func loadImportRecords() {
        importRecords = DatabaseManager.shared.fetchImportRecords()
    }

    func importCSV(url: URL, mapping: [String: String]) -> Int {
        guard let data = try? String(contentsOf: url, encoding: .utf8) else { return 0 }
        let lines = data.components(separatedBy: .newlines).filter { !$0.isEmpty }
        guard lines.count > 1 else { return 0 }

        let headers = lines[0].components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "\"")) }
        var importedCount = 0

        for i in 1..<lines.count {
            let values = parseCSVLine(lines[i])
            guard values.count == headers.count else { continue }

            var fieldMap: [String: String] = [:]
            for (idx, header) in headers.enumerated() {
                if let crmField = mapping[header] {
                    fieldMap[crmField] = values[idx]
                }
            }

            let now = Date()
            let contact = Contact(
                id: UUID().uuidString,
                firstName: fieldMap["firstName"] ?? "",
                lastName: fieldMap["lastName"] ?? "",
                email: fieldMap["email"] ?? "",
                email2: fieldMap["email2"] ?? "",
                email3: fieldMap["email3"] ?? "",
                phone: fieldMap["phone"] ?? "",
                phone2: fieldMap["phone2"] ?? "",
                phone3: fieldMap["phone3"] ?? "",
                company: fieldMap["company"] ?? "",
                jobTitle: fieldMap["jobTitle"] ?? "",
                categoriesRaw: fieldMap["category"] ?? "Prospect",
                industry: fieldMap["industry"] ?? "",
                address: fieldMap["address"] ?? "",
                address2: fieldMap["address2"] ?? "",
                city: fieldMap["city"] ?? "",
                state: fieldMap["state"] ?? "",
                zip: fieldMap["zip"] ?? "",
                country: fieldMap["country"] ?? "",
                website: fieldMap["website"] ?? "",
                linkedIn: fieldMap["linkedIn"] ?? "",
                notes: fieldMap["notes"] ?? "",
                profilePhotoPath: "",
                importantDatesJSON: "[]",
                customFieldsJSON: "{}",
                isDeleted: false,
                createdAt: now,
                modifiedAt: now
            )

            if !contact.firstName.isEmpty || !contact.lastName.isEmpty {
                DatabaseManager.shared.insertContact(contact)
                importedCount += 1
            }
        }

        // Record the import
        let record = ImportRecord(
            id: UUID().uuidString,
            fileName: url.lastPathComponent,
            importDate: Date(),
            recordCount: importedCount,
            mappingJSON: (try? JSONEncoder().encode(mapping)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        )
        DatabaseManager.shared.insertImportRecord(record)

        reloadContacts()
        loadImportRecords()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
        return importedCount
    }

    private func parseCSVLine(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false
        for char in line {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                result.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(char)
            }
        }
        result.append(current.trimmingCharacters(in: .whitespaces))
        return result
    }

    func exportContactsCSV() -> URL? {
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let fileURL = documentsURL.appendingPathComponent("cloudlesscrm_contacts_export.csv")

        var csv = "First Name,Last Name,Email,Phone,Company,Job Title,Category,Industry,Address,City,State,Zip,Country,Website\n"
        for c in contacts {
            csv += "\"\(c.firstName)\",\"\(c.lastName)\",\"\(c.email)\",\"\(c.phone)\",\"\(c.company)\",\"\(c.jobTitle)\",\"\(c.categoriesRaw)\",\"\(c.industry)\",\"\(c.address)\",\"\(c.city)\",\"\(c.state)\",\"\(c.zip)\",\"\(c.country)\",\"\(c.website)\"\n"
        }

        try? csv.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL
    }

    // MARK: - Apple Contacts Import

    func fetchAppleContacts() -> [CNContact] {
        let store = CNContactStore()
        let keysToFetch: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactJobTitleKey as CNKeyDescriptor,
            CNContactPostalAddressesKey as CNKeyDescriptor,
            CNContactUrlAddressesKey as CNKeyDescriptor,
            CNContactSocialProfilesKey as CNKeyDescriptor,
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactDatesKey as CNKeyDescriptor,
        ]

        var results: [CNContact] = []
        let request = CNContactFetchRequest(keysToFetch: keysToFetch)
        request.sortOrder = .familyName

        do {
            try store.enumerateContacts(with: request) { contact, _ in
                results.append(contact)
            }
        } catch {
            print("[contacts] Fetch error: \(error)")
        }
        return results
    }

    func importAppleContacts(_ appleContacts: [CNContact], sourceName: String = "Apple Contacts") -> (imported: Int, skipped: Int) {
        var imported = 0
        var skipped = 0
        let now = Date()

        for cn in appleContacts {
            let firstName = cn.givenName
            let lastName = cn.familyName
            let company = cn.organizationName

            // Skip if no name
            guard !firstName.isEmpty || !lastName.isEmpty else { skipped += 1; continue }

            // Duplicate check
            let dupes = findPotentialDuplicates(firstName: firstName, lastName: lastName, company: company)
            let exactMatch = dupes.contains { $0.firstName.lowercased() == firstName.lowercased() && $0.lastName.lowercased() == lastName.lowercased() && $0.company.lowercased() == company.lowercased() }
            if exactMatch { skipped += 1; continue }

            // Map emails (up to 3)
            let emails = cn.emailAddresses.map { $0.value as String }
            // Map phones (up to 3)
            let phones = cn.phoneNumbers.map { $0.value.stringValue }
            // Map address
            let addr = cn.postalAddresses.first?.value
            // Map website
            let url = cn.urlAddresses.first?.value as String? ?? ""
            // Map LinkedIn from social profiles
            let linkedIn = cn.socialProfiles.first(where: { $0.value.service.lowercased().contains("linkedin") })?.value.urlString ?? ""
            // Map birthday and dates to JSON
            var importantDates: [[String: String]] = []
            if let birthday = cn.birthday, let date = Calendar.current.date(from: birthday) {
                importantDates.append(["label": "Birthday", "date": CRMUtilities.dateString(from: date)])
            }
            for dateItem in cn.dates {
                if let date = Calendar.current.date(from: dateItem.value as DateComponents) {
                    let label = dateItem.label ?? "Other"
                    importantDates.append(["label": label, "date": CRMUtilities.dateString(from: date)])
                }
            }
            let datesJSON = (try? JSONEncoder().encode(importantDates)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"

            let contact = Contact(
                id: UUID().uuidString,
                firstName: firstName, lastName: lastName,
                email: emails.count > 0 ? emails[0] : "",
                email2: emails.count > 1 ? emails[1] : "",
                email3: emails.count > 2 ? emails[2] : "",
                phone: phones.count > 0 ? phones[0] : "",
                phone2: phones.count > 1 ? phones[1] : "",
                phone3: phones.count > 2 ? phones[2] : "",
                company: company,
                jobTitle: cn.jobTitle,
                categoriesRaw: "Prospect",
                industry: "",
                address: addr?.street ?? "",
                address2: "",
                city: addr?.city ?? "",
                state: addr?.state ?? "",
                zip: addr?.postalCode ?? "",
                country: addr?.country ?? "",
                website: url,
                linkedIn: linkedIn,
                notes: "",
                profilePhotoPath: "",
                importantDatesJSON: datesJSON,
                customFieldsJSON: "{}",
                isDeleted: false,
                createdAt: now,
                modifiedAt: now
            )
            DatabaseManager.shared.insertContact(contact)
            imported += 1
        }

        if imported > 0 {
            reloadContacts()
            // Record the import
            let record = ImportRecord(
                id: UUID().uuidString,
                fileName: sourceName,
                importDate: now,
                recordCount: imported,
                mappingJSON: "{\"source\": \"apple_contacts\"}"
            )
            DatabaseManager.shared.insertImportRecord(record)
            loadImportRecords()
            DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
        }

        return (imported, skipped)
    }

    // MARK: - vCard Import

    func importVCard(url: URL) -> (imported: Int, skipped: Int) {
        guard let data = try? Data(contentsOf: url) else { return (0, 0) }
        guard let cnContacts = try? CNContactVCardSerialization.contacts(with: data) else { return (0, 0) }
        return importAppleContacts(cnContacts, sourceName: url.lastPathComponent)
    }

    // MARK: - Demo / Seed Data

    static let demoPrefix = "DEMO - "

    func loadDemoData() {
        let now = Date()
        let cal = Calendar.current

        // 8 demo contacts across categories
        let demoContacts: [(fn: String, ln: String, co: String, title: String, cat: String, email: String, phone: String, industry: String)] = [
            ("Sarah", "Mitchell", "Bright Ideas Inc", "CEO", "Customer", "sarah@brightideas.com", "555-100-1001", "Technology"),
            ("James", "Rodriguez", "Peak Performance LLC", "VP Sales", "Prospect", "james@peakperf.com", "555-100-1002", "Consulting"),
            ("Emily", "Chen", "GreenLeaf Solutions", "Director", "Partner", "emily@greenleaf.com", "555-100-1003", "Environmental"),
            ("Michael", "Thompson", "DataFlow Systems", "CTO", "Customer,Friend", "michael@dataflow.io", "555-100-1004", "Technology"),
            ("Lisa", "Park", "Summit Marketing", "Marketing Director", "Vendor", "lisa@summitmktg.com", "555-100-1005", "Marketing"),
            ("David", "Nguyen", "Apex Legal Group", "Managing Partner", "Legal", "david@apexlegal.com", "555-100-1006", "Legal"),
            ("Rachel", "Foster", "CloudNine Ventures", "Investment Analyst", "Industry Contact", "rachel@cloudnine.vc", "555-100-1007", "Finance"),
            ("Tom", "Bradley", "Metro Construction", "Owner", "Prospect,Industry Contact", "tom@metroconst.com", "555-100-1008", "Construction"),
        ]

        var contactIds: [String] = []

        for dc in demoContacts {
            let id = UUID().uuidString
            contactIds.append(id)
            let contact = Contact(
                id: id, firstName: "\(Self.demoPrefix)\(dc.fn)", lastName: dc.ln,
                email: dc.email, email2: "", email3: "",
                phone: dc.phone, phone2: "", phone3: "",
                company: dc.co, jobTitle: dc.title,
                categoriesRaw: dc.cat, industry: dc.industry,
                address: "\(Int.random(in: 100...999)) Main St", address2: "",
                city: "Austin", state: "TX", zip: "78701", country: "US",
                website: "", linkedIn: "", notes: "Demo contact for testing.",
                profilePhotoPath: "", importantDatesJSON: "[]", customFieldsJSON: "{}",
                isDeleted: false, createdAt: now, modifiedAt: now
            )
            DatabaseManager.shared.insertContact(contact)
        }

        // Activities — 3 per contact, spread over last 30 days
        let actTypes: [ActivityType] = [.email, .call, .meeting, .note, .call]
        let subTypes: [ActivitySubType] = [.sales, .casual, .customerService, .billing, .other]
        for (idx, cid) in contactIds.enumerated() {
            for j in 0..<3 {
                let daysAgo = (idx * 3) + (j * 5) + 1
                let actDate = cal.date(byAdding: .day, value: -daysAgo, to: now) ?? now
                let activity = Activity(
                    id: UUID().uuidString, contactId: cid,
                    type: actTypes[(idx + j) % actTypes.count],
                    subType: subTypes[(idx + j) % subTypes.count],
                    subject: "\(Self.demoPrefix)Follow-up #\(j + 1)",
                    body: "Discussed project timeline and next steps.",
                    date: actDate, duration: [15, 30, 45, 60][(idx + j) % 4],
                    resolution: j == 2 ? "Scheduled next meeting" : "",
                    outlookId: nil,
                    isDeleted: false, createdAt: actDate, modifiedAt: actDate
                )
                DatabaseManager.shared.insertActivity(activity)
            }
        }

        // Sales outlooks — 6 deals across stages
        let dealData: [(name: String, stage: SalesStage, value: Double, likelihood: Int, contactIdx: Int)] = [
            ("Website Redesign", .salesProcess, 15000, 7, 0),
            ("Annual Consulting", .quoted, 48000, 8, 1),
            ("Software License", .firstContact, 5000, 3, 3),
            ("Marketing Campaign", .finalDecision, 25000, 9, 4),
            ("Legal Retainer", .approvedPending, 36000, 10, 5),
            ("Data Migration", .salesProcess, 12000, 5, 7),
        ]
        for dd in dealData {
            let startDate = cal.date(byAdding: .day, value: -Int.random(in: 10...60), to: now) ?? now
            let closeDate = cal.date(byAdding: .day, value: Int.random(in: 14...90), to: now)
            let outlook = SalesOutlook(
                id: UUID().uuidString, contactId: contactIds[dd.contactIdx],
                name: "\(Self.demoPrefix)\(dd.name)", productId: nil,
                stage: dd.stage, value: dd.value, likelihoodRating: dd.likelihood,
                startDate: startDate, expectedCloseDate: closeDate,
                notes: "Demo deal.", isArchived: false,
                isDeleted: false, createdAt: now, modifiedAt: now
            )
            DatabaseManager.shared.insertOutlook(outlook)
        }

        // Reminders — mix of upcoming, today, and overdue
        let reminderData: [(title: String, daysOffset: Int, contactIdx: Int, recurring: Bool)] = [
            ("Call Sarah re: project update", -2, 0, false),
            ("Send proposal to James", 0, 1, false),
            ("Follow up with Emily", 1, 2, false),
            ("Quarterly check-in", 3, 3, true),
            ("Review contract draft", 5, 5, false),
            ("Monthly sync with Lisa", 7, 4, true),
            ("Prepare pitch deck for Tom", 10, 7, false),
            ("Invoice follow-up", 14, 0, true),
        ]
        for rd in reminderData {
            let dueDate = cal.date(byAdding: .day, value: rd.daysOffset, to: cal.startOfDay(for: now))!
                .addingTimeInterval(Double([9, 10, 11, 14, 15, 16].randomElement()!) * 3600)
            let reminder = Reminder(
                id: UUID().uuidString, contactId: contactIds[rd.contactIdx],
                title: "\(Self.demoPrefix)\(rd.title)", notes: "",
                dueDate: dueDate, isRecurring: rd.recurring,
                recurringIntervalDays: rd.recurring ? [7, 14, 30].randomElement()! : 0,
                isCompleted: false, completedAt: nil,
                isDeleted: false, createdAt: now, modifiedAt: now
            )
            DatabaseManager.shared.insertReminder(reminder)
        }

        // Reload everything
        reloadContacts()
        reloadAllOutlooks()
        reloadReminders()
        reloadProducts()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    func clearDemoData() {
        // Delete all contacts, activities, outlooks, reminders that start with "DEMO - "
        let allContacts = DatabaseManager.shared.fetchAllContacts()
        for c in allContacts where c.firstName.hasPrefix(Self.demoPrefix) {
            DatabaseManager.shared.softDeleteContact(id: c.id)
        }
        let allActivities = DatabaseManager.shared.fetchAllActivities()
        for a in allActivities where a.subject.hasPrefix(Self.demoPrefix) {
            DatabaseManager.shared.softDeleteActivity(id: a.id)
        }
        let allOutlooks = DatabaseManager.shared.fetchAllOutlooks()
        for o in allOutlooks where o.name.hasPrefix(Self.demoPrefix) {
            DatabaseManager.shared.softDeleteOutlook(id: o.id)
        }
        let allReminders = DatabaseManager.shared.fetchAllReminders()
        for r in allReminders where r.title.hasPrefix(Self.demoPrefix) {
            DatabaseManager.shared.softDeleteReminder(id: r.id)
        }

        reloadContacts()
        reloadAllOutlooks()
        reloadReminders()
        DispatchQueue.main.async { CloudKitSyncEngine.shared.scheduleBulkPush() }
    }

    var hasDemoData: Bool {
        contacts.contains { $0.firstName.hasPrefix(Self.demoPrefix) }
    }

    // MARK: - Today View Computed Properties

    var todayReminders: [Reminder] {
        let today = Calendar.current.startOfDay(for: Date())
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!
        return reminders.filter { !$0.isCompleted && $0.dueDate < tomorrow }
            .sorted { $0.dueDate < $1.dueDate }
    }

    var topPendingActions: [Reminder] {
        Array(reminders.filter { !$0.isCompleted }
            .sorted { $0.dueDate < $1.dueDate }
            .prefix(5))
    }

    var allPendingActions: [Reminder] {
        reminders.filter { !$0.isCompleted }
            .sorted { $0.dueDate < $1.dueDate }
    }

    var totalPipelineValue: Double {
        salesOutlooks.filter { !$0.isArchived && $0.stage != .approved && $0.stage != .notApproved }
            .reduce(0) { $0 + $1.value }
    }

    var openDealsCount: Int {
        salesOutlooks.filter { !$0.isArchived && $0.stage != .approved && $0.stage != .notApproved }.count
    }

    // MARK: - Global Search

    func globalSearchResults() -> (contacts: [Contact], activities: [Activity], outlooks: [SalesOutlook], reminders: [Reminder]) {
        guard !globalSearchText.isEmpty else { return ([], [], [], []) }
        let foundContacts = DatabaseManager.shared.searchContacts(query: globalSearchText)
        let foundActivities = DatabaseManager.shared.searchActivities(query: globalSearchText)
        let query = globalSearchText.lowercased()
        let foundOutlooks = salesOutlooks.filter { $0.name.lowercased().contains(query) }
        let foundReminders = reminders.filter { $0.title.lowercased().contains(query) || $0.notes.lowercased().contains(query) }
        return (foundContacts, foundActivities, foundOutlooks, foundReminders)
    }

    // MARK: - Auto-save

    func scheduleAutoSave() {
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled else { return }
            print("[appstate] Auto-save complete")
        }
    }
}

// ============================================================================
// MARK: - DATA MODELS
// ============================================================================

struct Contact: Identifiable, Codable, Hashable {
    var id: String
    var firstName: String
    var lastName: String
    var email: String
    var email2: String
    var email3: String
    var phone: String
    var phone2: String
    var phone3: String
    var company: String
    var jobTitle: String
    var categoriesRaw: String          // comma-separated category raw values e.g. "Prospect,Friend"
    var industry: String
    var address: String
    var address2: String
    var city: String
    var state: String
    var zip: String
    var country: String
    var website: String
    var linkedIn: String
    var notes: String
    var profilePhotoPath: String        // relative to Documents, empty if none
    var importantDatesJSON: String      // JSON array of {label, date} objects
    var customFieldsJSON: String        // JSON object of key-value pairs
    var isDeleted: Bool
    var createdAt: Date
    var modifiedAt: Date

    var fullName: String { "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces) }
    var initials: String {
        let f = firstName.prefix(1).uppercased()
        let l = lastName.prefix(1).uppercased()
        return "\(f)\(l)"
    }

    /// Parsed array of categories from the comma-separated string
    var categories: [ContactCategory] {
        categoriesRaw.split(separator: ",").compactMap { ContactCategory(rawValue: String($0).trimmingCharacters(in: .whitespaces)) }
    }

    /// Primary category (first one) for display/color
    var primaryCategory: ContactCategory {
        categories.first ?? .prospect
    }

    /// Check if contact has a specific category
    func hasCategory(_ cat: ContactCategory) -> Bool {
        categories.contains(cat)
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Contact, rhs: Contact) -> Bool {
        lhs.id == rhs.id && lhs.modifiedAt == rhs.modifiedAt
    }
}

struct Activity: Identifiable, Codable, Hashable {
    var id: String
    var contactId: String
    var type: ActivityType
    var subType: ActivitySubType
    var subject: String
    var body: String
    var date: Date
    var duration: Int               // minutes
    var resolution: String
    var outlookId: String?          // optional link to SalesOutlook
    var isDeleted: Bool
    var createdAt: Date
    var modifiedAt: Date

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Activity, rhs: Activity) -> Bool {
        lhs.id == rhs.id && lhs.modifiedAt == rhs.modifiedAt
    }
}

struct SalesOutlook: Identifiable, Codable, Hashable {
    var id: String
    var contactId: String
    var name: String
    var productId: String?
    var stage: SalesStage
    var value: Double
    var likelihoodRating: Int       // 1-10
    var startDate: Date
    var expectedCloseDate: Date?
    var notes: String
    var isArchived: Bool
    var isDeleted: Bool
    var createdAt: Date
    var modifiedAt: Date

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: SalesOutlook, rhs: SalesOutlook) -> Bool {
        lhs.id == rhs.id && lhs.modifiedAt == rhs.modifiedAt
    }
}

struct Reminder: Identifiable, Codable, Hashable {
    var id: String
    var contactId: String
    var title: String
    var notes: String
    var dueDate: Date
    var isRecurring: Bool
    var recurringIntervalDays: Int
    var isCompleted: Bool
    var completedAt: Date?
    var isDeleted: Bool
    var createdAt: Date
    var modifiedAt: Date

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Reminder, rhs: Reminder) -> Bool {
        lhs.id == rhs.id && lhs.modifiedAt == rhs.modifiedAt
    }
}

struct Attachment: Identifiable, Codable, Hashable {
    var id: String
    var contactId: String
    var activityId: String?
    var fileName: String
    var filePath: String            // relative to Documents
    var fileType: String
    var isDeleted: Bool
    var createdAt: Date
    var modifiedAt: Date

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct BusinessInfo: Codable {
    var id: String
    var businessName: String
    var address: String
    var city: String
    var state: String
    var zip: String
    var phone: String
    var phone2: String
    var phone3: String
    var email: String
    var email2: String
    var email3: String
    var contactPerson: String       // primary contact name
    var contactPerson2: String      // secondary contact
    var website: String
    var logoPath: String
    var modifiedAt: Date
}

struct CRMProduct: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var productDescription: String
    var price: Double
    var isActive: Bool
    var isDeleted: Bool
    var createdAt: Date
    var modifiedAt: Date

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct ImportRecord: Identifiable, Codable {
    var id: String
    var fileName: String
    var importDate: Date
    var recordCount: Int
    var mappingJSON: String
}

// MARK: - Contact Form Configuration

struct CustomFieldDef: Codable, Identifiable, Hashable {
    var id: String
    var label: String
    var fieldType: String       // "text", "date", "number"
}

struct ContactFormConfig: Codable {
    var fieldOrder: [String]
    var hiddenFields: [String]
    var customFields: [CustomFieldDef]

    static let defaultFieldOrder: [String] = [
        "firstName", "lastName", "company", "jobTitle", "email", "phone",
        "category", "industry", "address", "address2", "city", "state", "zip",
        "country", "website", "linkedIn", "email2", "email3", "phone2", "phone3",
        "notes", "importantDates"
    ]

    static var factory: ContactFormConfig {
        ContactFormConfig(fieldOrder: defaultFieldOrder, hiddenFields: [], customFields: [])
    }

    static func load() -> ContactFormConfig {
        guard let data = UserDefaults.standard.data(forKey: "contactFormConfig"),
              let config = try? JSONDecoder().decode(ContactFormConfig.self, from: data) else {
            return .factory
        }
        return config
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: "contactFormConfig")
        }
    }
}

// ============================================================================
// MARK: - ENUMS
// ============================================================================

enum NavigationTab: String, CaseIterable, Identifiable {
    case today = "Today"
    case contacts = "Contacts"
    case pipeline = "Pipeline"
    case calendar = "Calendar"
    case reports = "Reports"
    case settings = "Settings"

    var id: String { rawValue }

    var sfSymbol: String {
        switch self {
        case .today:    return "star.fill"
        case .contacts: return "person.2.fill"
        case .pipeline: return "chart.bar.fill"
        case .calendar: return "calendar"
        case .reports:  return "doc.text.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

enum ContactCategory: String, Codable, CaseIterable, Identifiable {
    case prospect = "Prospect"
    case customer = "Customer"
    case partner = "Partner"
    case vendor = "Vendor"
    case friend = "Friend"
    case family = "Family"
    case industryContact = "Industry Contact"
    case industryOrg = "Industry Org"
    case government = "Government"
    case legal = "Legal"
    case hr = "HR"

    var id: String { rawValue }
    var displayName: String { rawValue }
    var localizedName: LocalizedStringKey { LocalizedStringKey(rawValue) }

    var color: Color {
        switch self {
        case .prospect:        return Color(hex: "007AFF")
        case .customer:        return Color(hex: "34C759")
        case .partner:         return Color(hex: "FF9500")
        case .vendor:          return Color(hex: "AF52DE")
        case .friend:          return Color(hex: "30B0C7")
        case .family:          return Color(hex: "FF6B8A")
        case .industryContact: return Color(hex: "5AC8FA")
        case .industryOrg:     return Color(hex: "FF3B7D")
        case .government:      return Color(hex: "8E8E93")
        case .legal:           return Color(hex: "FF2D55")
        case .hr:              return Color(hex: "FFCC00")
        }
    }

    var sfSymbol: String {
        switch self {
        case .prospect:        return "person.badge.plus"
        case .customer:        return "person.fill.checkmark"
        case .partner:         return "person.2.fill"
        case .vendor:          return "shippingbox.fill"
        case .friend:          return "face.smiling.fill"
        case .family:          return "house.fill"
        case .industryContact: return "building.2.fill"
        case .industryOrg:     return "building.columns.fill"
        case .government:      return "building.fill"
        case .legal:           return "scale.3d"
        case .hr:              return "person.crop.rectangle.fill"
        }
    }
}

enum ActivityType: String, Codable, CaseIterable, Identifiable {
    case email = "Email"
    case call = "Call"
    case note = "Note"
    case meeting = "Meeting"
    case other = "Other"

    var id: String { rawValue }

    var sfSymbol: String {
        switch self {
        case .email:   return "envelope.fill"
        case .call:    return "phone.fill"
        case .note:    return "note.text"
        case .meeting: return "person.2.fill"
        case .other:   return "ellipsis.circle.fill"
        }
    }
}

enum ActivitySubType: String, Codable, CaseIterable, Identifiable {
    case casual = "Casual"
    case sales = "Sales"
    case billing = "Billing"
    case customerService = "Customer Service"
    case other = "Other"

    var id: String { rawValue }
}

enum SalesStage: String, Codable, CaseIterable, Identifiable {
    case firstContact = "First Contact"
    case salesProcess = "Sales Process"
    case quoted = "Quoted"
    case finalDecision = "Final Decision"
    case approvedPending = "Approved/Pending Signature"
    case approved = "Approved"
    case notApproved = "Not Approved"

    var id: String { rawValue }
    var displayName: String { rawValue }

    var sortOrder: Int {
        switch self {
        case .firstContact:    return 0
        case .salesProcess:    return 1
        case .quoted:          return 2
        case .finalDecision:   return 3
        case .approvedPending: return 4
        case .approved:        return 5
        case .notApproved:     return 6
        }
    }

    var color: Color {
        switch self {
        case .firstContact:    return Color(hex: "5AC8FA")
        case .salesProcess:    return Color(hex: "007AFF")
        case .quoted:          return Color(hex: "FF9500")
        case .finalDecision:   return Color(hex: "FFCC00")
        case .approvedPending: return Color(hex: "AF52DE")
        case .approved:        return Color(hex: "34C759")
        case .notApproved:     return Color(hex: "FF3B30")
        }
    }

    var sfSymbol: String {
        switch self {
        case .firstContact:    return "hand.wave.fill"
        case .salesProcess:    return "arrow.triangle.2.circlepath"
        case .quoted:          return "doc.text.fill"
        case .finalDecision:   return "checkmark.circle"
        case .approvedPending: return "signature"
        case .approved:        return "checkmark.seal.fill"
        case .notApproved:     return "xmark.seal.fill"
        }
    }
}

enum CalendarViewMode: String, CaseIterable {
    case week = "Week"
    case month = "Month"
}

enum PipelineViewMode: String, CaseIterable {
    case tile = "Tile"
    case list = "List"
}

// ============================================================================
// MARK: - APP COLORS
// ============================================================================

extension Color {
    static let crmBlue       = Color(hex: "007AFF")
    static let crmPink       = Color(hex: "FF3B7D")
    static let crmYellow     = Color(hex: "FFCC00")
    static let crmOrange     = Color(hex: "FF9500")
    static let crmTextOrange = Color(hex: "FF6B35")
    static let crmOffWhite   = Color(hex: "FAFBFC")
    static let crmLightBlue  = Color(hex: "F0F8FF")
    static let crmGreen      = Color(hex: "34C759")
    static let crmDarkBlue   = Color(hex: "0056CC")

    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)

        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255,
                            (int >> 8) * 17,
                            (int >> 4 & 0xF) * 17,
                            (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255,
                            int >> 16,
                            int >> 8 & 0xFF,
                            int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24,
                            int >> 16 & 0xFF,
                            int >> 8 & 0xFF,
                            int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// ============================================================================
// MARK: - DATABASE MANAGER (SQLite3)
// ============================================================================

class DatabaseManager {
    static let shared = DatabaseManager()
    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "com.wheelbarrowindustries.cloudlesscrm.db", qos: .userInitiated)

    private static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private init() { openDatabase() }

    deinit {
        if db != nil { sqlite3_close(db) }
    }

    // MARK: - Open Database

    private func openDatabase() {
        let fileManager = FileManager.default
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dbURL = documentsURL.appendingPathComponent("cloudlesscrm.sqlite")

        if !fileManager.fileExists(atPath: documentsURL.path) {
            try? fileManager.createDirectory(at: documentsURL, withIntermediateDirectories: true)
        }

        let dbPath = dbURL.path
        if sqlite3_open_v2(dbPath, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) != SQLITE_OK {
            print("[db] Failed to open database at \(dbPath)")
        } else {
            print("[db] Database opened at \(dbPath)")
            execute("PRAGMA journal_mode=WAL;", silent: true)
        }
    }

    // MARK: - Create Tables

    func createTables() {
        execute("""
        CREATE TABLE IF NOT EXISTS contacts (
            id TEXT PRIMARY KEY,
            first_name TEXT NOT NULL DEFAULT '',
            last_name TEXT NOT NULL DEFAULT '',
            email TEXT DEFAULT '',
            email2 TEXT DEFAULT '',
            email3 TEXT DEFAULT '',
            phone TEXT DEFAULT '',
            phone2 TEXT DEFAULT '',
            phone3 TEXT DEFAULT '',
            company TEXT DEFAULT '',
            job_title TEXT DEFAULT '',
            category TEXT DEFAULT 'Prospect',
            industry TEXT DEFAULT '',
            address TEXT DEFAULT '',
            address2 TEXT DEFAULT '',
            city TEXT DEFAULT '',
            state TEXT DEFAULT '',
            zip TEXT DEFAULT '',
            country TEXT DEFAULT '',
            website TEXT DEFAULT '',
            linked_in TEXT DEFAULT '',
            notes TEXT DEFAULT '',
            profile_photo_path TEXT DEFAULT '',
            important_dates_json TEXT DEFAULT '[]',
            custom_fields_json TEXT DEFAULT '{}',
            is_deleted INTEGER DEFAULT 0,
            created_at TEXT NOT NULL,
            modified_at TEXT NOT NULL
        );
        """)

        execute("""
        CREATE TABLE IF NOT EXISTS activities (
            id TEXT PRIMARY KEY,
            contact_id TEXT NOT NULL,
            type TEXT NOT NULL DEFAULT 'Note',
            sub_type TEXT DEFAULT 'Other',
            subject TEXT DEFAULT '',
            body TEXT DEFAULT '',
            date TEXT NOT NULL,
            duration INTEGER DEFAULT 0,
            resolution TEXT DEFAULT '',
            outlook_id TEXT,
            is_deleted INTEGER DEFAULT 0,
            created_at TEXT NOT NULL,
            modified_at TEXT NOT NULL,
            FOREIGN KEY (contact_id) REFERENCES contacts(id)
        );
        """)

        execute("""
        CREATE TABLE IF NOT EXISTS sales_outlooks (
            id TEXT PRIMARY KEY,
            contact_id TEXT NOT NULL,
            name TEXT NOT NULL DEFAULT '',
            product_id TEXT,
            stage TEXT DEFAULT 'First Contact',
            value REAL DEFAULT 0,
            likelihood_rating INTEGER DEFAULT 5,
            start_date TEXT NOT NULL,
            expected_close_date TEXT,
            notes TEXT DEFAULT '',
            is_archived INTEGER DEFAULT 0,
            is_deleted INTEGER DEFAULT 0,
            created_at TEXT NOT NULL,
            modified_at TEXT NOT NULL,
            FOREIGN KEY (contact_id) REFERENCES contacts(id)
        );
        """)

        execute("""
        CREATE TABLE IF NOT EXISTS reminders (
            id TEXT PRIMARY KEY,
            contact_id TEXT NOT NULL,
            title TEXT NOT NULL DEFAULT '',
            notes TEXT DEFAULT '',
            due_date TEXT NOT NULL,
            is_recurring INTEGER DEFAULT 0,
            recurring_interval_days INTEGER DEFAULT 0,
            is_completed INTEGER DEFAULT 0,
            completed_at TEXT,
            is_deleted INTEGER DEFAULT 0,
            created_at TEXT NOT NULL,
            modified_at TEXT NOT NULL,
            FOREIGN KEY (contact_id) REFERENCES contacts(id)
        );
        """)

        execute("""
        CREATE TABLE IF NOT EXISTS attachments (
            id TEXT PRIMARY KEY,
            contact_id TEXT NOT NULL,
            activity_id TEXT,
            file_name TEXT DEFAULT '',
            file_path TEXT DEFAULT '',
            file_type TEXT DEFAULT '',
            is_deleted INTEGER DEFAULT 0,
            created_at TEXT NOT NULL,
            modified_at TEXT NOT NULL,
            FOREIGN KEY (contact_id) REFERENCES contacts(id)
        );
        """)

        execute("""
        CREATE TABLE IF NOT EXISTS business_info (
            id TEXT PRIMARY KEY,
            business_name TEXT DEFAULT '',
            address TEXT DEFAULT '',
            city TEXT DEFAULT '',
            state TEXT DEFAULT '',
            zip TEXT DEFAULT '',
            phone TEXT DEFAULT '',
            phone2 TEXT DEFAULT '',
            phone3 TEXT DEFAULT '',
            email TEXT DEFAULT '',
            email2 TEXT DEFAULT '',
            email3 TEXT DEFAULT '',
            contact_person TEXT DEFAULT '',
            contact_person2 TEXT DEFAULT '',
            website TEXT DEFAULT '',
            logo_path TEXT DEFAULT '',
            modified_at TEXT NOT NULL
        );
        """)

        execute("""
        CREATE TABLE IF NOT EXISTS products (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL DEFAULT '',
            description TEXT DEFAULT '',
            price REAL DEFAULT 0,
            is_active INTEGER DEFAULT 1,
            is_deleted INTEGER DEFAULT 0,
            created_at TEXT NOT NULL,
            modified_at TEXT NOT NULL
        );
        """)

        execute("""
        CREATE TABLE IF NOT EXISTS import_records (
            id TEXT PRIMARY KEY,
            file_name TEXT DEFAULT '',
            import_date TEXT NOT NULL,
            record_count INTEGER DEFAULT 0,
            mapping_json TEXT DEFAULT '{}'
        );
        """)

        // Indexes
        execute("CREATE INDEX IF NOT EXISTS idx_contacts_category ON contacts(category);", silent: true)
        execute("CREATE INDEX IF NOT EXISTS idx_contacts_deleted ON contacts(is_deleted);", silent: true)
        execute("CREATE INDEX IF NOT EXISTS idx_activities_contact ON activities(contact_id);", silent: true)
        execute("CREATE INDEX IF NOT EXISTS idx_activities_date ON activities(date);", silent: true)
        execute("CREATE INDEX IF NOT EXISTS idx_outlooks_contact ON sales_outlooks(contact_id);", silent: true)
        execute("CREATE INDEX IF NOT EXISTS idx_outlooks_stage ON sales_outlooks(stage);", silent: true)
        execute("CREATE INDEX IF NOT EXISTS idx_reminders_due ON reminders(due_date);", silent: true)
        execute("CREATE INDEX IF NOT EXISTS idx_reminders_contact ON reminders(contact_id);", silent: true)
        execute("CREATE INDEX IF NOT EXISTS idx_attachments_contact ON attachments(contact_id);", silent: true)

        // Migration: add profile_photo_path if missing
        if !columnExists("profile_photo_path", inTable: "contacts") {
            execute("ALTER TABLE contacts ADD COLUMN profile_photo_path TEXT DEFAULT '';", silent: true)
        }

        // Ensure Attachments directory exists
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let attachDir = documentsURL.appendingPathComponent("Attachments")
        if !FileManager.default.fileExists(atPath: attachDir.path) {
            try? FileManager.default.createDirectory(at: attachDir, withIntermediateDirectories: true)
        }
    }

    private func columnExists(_ column: String, inTable table: String) -> Bool {
        var stmt: OpaquePointer?
        let sql = "PRAGMA table_info(\(table));"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let cName = sqlite3_column_text(stmt, 1) {
                    if String(cString: cName) == column {
                        sqlite3_finalize(stmt)
                        return true
                    }
                }
            }
        }
        sqlite3_finalize(stmt)
        return false
    }

    private func execute(_ sql: String, silent: Bool = false) {
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            if !silent {
                let msg = errMsg != nil ? String(cString: errMsg!) : "unknown"
                print("[db] Execute error: \(msg)")
            }
            sqlite3_free(errMsg)
        }
    }

    // MARK: - Bind Helpers

    private func bindText(_ stmt: OpaquePointer?, _ index: Int32, _ value: String) {
        sqlite3_bind_text(stmt, index, (value as NSString).utf8String, -1, nil)
    }

    private func bindOptionalText(_ stmt: OpaquePointer?, index: Int32, value: String?) {
        if let value = value {
            sqlite3_bind_text(stmt, index, (value as NSString).utf8String, -1, nil)
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    private func bindDate(_ stmt: OpaquePointer?, _ index: Int32, _ value: Date) {
        sqlite3_bind_text(stmt, index, (Self.iso8601.string(from: value) as NSString).utf8String, -1, nil)
    }

    private func bindOptionalDate(_ stmt: OpaquePointer?, index: Int32, value: Date?) {
        if let date = value {
            sqlite3_bind_text(stmt, index, (Self.iso8601.string(from: date) as NSString).utf8String, -1, nil)
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    private func readText(_ stmt: OpaquePointer?, _ index: Int32) -> String {
        if let ptr = sqlite3_column_text(stmt, index) { return String(cString: ptr) }
        return ""
    }

    private func readOptionalText(_ stmt: OpaquePointer?, _ index: Int32) -> String? {
        sqlite3_column_type(stmt, index) != SQLITE_NULL
            ? String(cString: sqlite3_column_text(stmt, index)) : nil
    }

    private func readDate(_ stmt: OpaquePointer?, _ index: Int32) -> Date {
        let str = readText(stmt, index)
        return Self.iso8601.date(from: str) ?? Date()
    }

    private func readOptionalDate(_ stmt: OpaquePointer?, _ index: Int32) -> Date? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        return Self.iso8601.date(from: String(cString: sqlite3_column_text(stmt, index)))
    }

    // MARK: - Contact CRUD

    func insertContact(_ c: Contact) {
        let sql = "INSERT OR IGNORE INTO contacts (id, first_name, last_name, email, email2, email3, phone, phone2, phone3, company, job_title, category, industry, address, address2, city, state, zip, country, website, linked_in, notes, profile_photo_path, important_dates_json, custom_fields_json, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, c.id)
            bindText(stmt, 2, c.firstName)
            bindText(stmt, 3, c.lastName)
            bindText(stmt, 4, c.email)
            bindText(stmt, 5, c.email2)
            bindText(stmt, 6, c.email3)
            bindText(stmt, 7, c.phone)
            bindText(stmt, 8, c.phone2)
            bindText(stmt, 9, c.phone3)
            bindText(stmt, 10, c.company)
            bindText(stmt, 11, c.jobTitle)
            bindText(stmt, 12, c.categoriesRaw)
            bindText(stmt, 13, c.industry)
            bindText(stmt, 14, c.address)
            bindText(stmt, 15, c.address2)
            bindText(stmt, 16, c.city)
            bindText(stmt, 17, c.state)
            bindText(stmt, 18, c.zip)
            bindText(stmt, 19, c.country)
            bindText(stmt, 20, c.website)
            bindText(stmt, 21, c.linkedIn)
            bindText(stmt, 22, c.notes)
            bindText(stmt, 23, c.profilePhotoPath)
            bindText(stmt, 24, c.importantDatesJSON)
            bindText(stmt, 25, c.customFieldsJSON)
            sqlite3_bind_int(stmt, 26, c.isDeleted ? 1 : 0)
            bindDate(stmt, 27, c.createdAt)
            bindDate(stmt, 28, c.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func updateContact(_ c: Contact) {
        let sql = "UPDATE contacts SET first_name=?, last_name=?, email=?, email2=?, email3=?, phone=?, phone2=?, phone3=?, company=?, job_title=?, category=?, industry=?, address=?, address2=?, city=?, state=?, zip=?, country=?, website=?, linked_in=?, notes=?, profile_photo_path=?, important_dates_json=?, custom_fields_json=?, is_deleted=?, modified_at=? WHERE id=?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, c.firstName)
            bindText(stmt, 2, c.lastName)
            bindText(stmt, 3, c.email)
            bindText(stmt, 4, c.email2)
            bindText(stmt, 5, c.email3)
            bindText(stmt, 6, c.phone)
            bindText(stmt, 7, c.phone2)
            bindText(stmt, 8, c.phone3)
            bindText(stmt, 9, c.company)
            bindText(stmt, 10, c.jobTitle)
            bindText(stmt, 11, c.categoriesRaw)
            bindText(stmt, 12, c.industry)
            bindText(stmt, 13, c.address)
            bindText(stmt, 14, c.address2)
            bindText(stmt, 15, c.city)
            bindText(stmt, 16, c.state)
            bindText(stmt, 17, c.zip)
            bindText(stmt, 18, c.country)
            bindText(stmt, 19, c.website)
            bindText(stmt, 20, c.linkedIn)
            bindText(stmt, 21, c.notes)
            bindText(stmt, 22, c.profilePhotoPath)
            bindText(stmt, 23, c.importantDatesJSON)
            bindText(stmt, 24, c.customFieldsJSON)
            sqlite3_bind_int(stmt, 25, c.isDeleted ? 1 : 0)
            bindDate(stmt, 26, c.modifiedAt)
            bindText(stmt, 27, c.id)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func upsertContact(_ c: Contact) {
        let sql = "INSERT OR REPLACE INTO contacts (id, first_name, last_name, email, email2, email3, phone, phone2, phone3, company, job_title, category, industry, address, address2, city, state, zip, country, website, linked_in, notes, profile_photo_path, important_dates_json, custom_fields_json, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, c.id)
            bindText(stmt, 2, c.firstName)
            bindText(stmt, 3, c.lastName)
            bindText(stmt, 4, c.email)
            bindText(stmt, 5, c.email2)
            bindText(stmt, 6, c.email3)
            bindText(stmt, 7, c.phone)
            bindText(stmt, 8, c.phone2)
            bindText(stmt, 9, c.phone3)
            bindText(stmt, 10, c.company)
            bindText(stmt, 11, c.jobTitle)
            bindText(stmt, 12, c.categoriesRaw)
            bindText(stmt, 13, c.industry)
            bindText(stmt, 14, c.address)
            bindText(stmt, 15, c.address2)
            bindText(stmt, 16, c.city)
            bindText(stmt, 17, c.state)
            bindText(stmt, 18, c.zip)
            bindText(stmt, 19, c.country)
            bindText(stmt, 20, c.website)
            bindText(stmt, 21, c.linkedIn)
            bindText(stmt, 22, c.notes)
            bindText(stmt, 23, c.profilePhotoPath)
            bindText(stmt, 24, c.importantDatesJSON)
            bindText(stmt, 25, c.customFieldsJSON)
            sqlite3_bind_int(stmt, 26, c.isDeleted ? 1 : 0)
            bindDate(stmt, 27, c.createdAt)
            bindDate(stmt, 28, c.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func softDeleteContact(id: String) {
        let now = Self.iso8601.string(from: Date())
        let sql = "UPDATE contacts SET is_deleted = 1, modified_at = ? WHERE id = ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (now as NSString).utf8String, -1, nil)
            sqlite3_bind_text(stmt, 2, (id as NSString).utf8String, -1, nil)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func fetchActiveContacts() -> [Contact] {
        let sql = "SELECT id, first_name, last_name, email, email2, email3, phone, phone2, phone3, company, job_title, category, industry, address, address2, city, state, zip, country, website, linked_in, notes, profile_photo_path, important_dates_json, custom_fields_json, is_deleted, created_at, modified_at FROM contacts WHERE is_deleted = 0 ORDER BY last_name ASC, first_name ASC;"
        return fetchContacts(sql: sql)
    }

    func fetchAllContacts() -> [Contact] {
        let sql = "SELECT id, first_name, last_name, email, email2, email3, phone, phone2, phone3, company, job_title, category, industry, address, address2, city, state, zip, country, website, linked_in, notes, profile_photo_path, important_dates_json, custom_fields_json, is_deleted, created_at, modified_at FROM contacts ORDER BY modified_at DESC;"
        return fetchContacts(sql: sql)
    }

    func searchContacts(query: String) -> [Contact] {
        let sql = "SELECT id, first_name, last_name, email, email2, email3, phone, phone2, phone3, company, job_title, category, industry, address, address2, city, state, zip, country, website, linked_in, notes, profile_photo_path, important_dates_json, custom_fields_json, is_deleted, created_at, modified_at FROM contacts WHERE is_deleted = 0 AND (first_name LIKE ? OR last_name LIKE ? OR company LIKE ? OR email LIKE ? OR notes LIKE ?) ORDER BY last_name ASC;"
        let pattern = "%\(query)%"
        var contacts: [Contact] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            for i: Int32 in 1...5 {
                sqlite3_bind_text(stmt, i, (pattern as NSString).utf8String, -1, nil)
            }
            while sqlite3_step(stmt) == SQLITE_ROW {
                contacts.append(parseContact(stmt))
            }
        }
        sqlite3_finalize(stmt)
        return contacts
    }

    private func fetchContacts(sql: String) -> [Contact] {
        var contacts: [Contact] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                contacts.append(parseContact(stmt))
            }
        }
        sqlite3_finalize(stmt)
        return contacts
    }

    private func parseContact(_ stmt: OpaquePointer?) -> Contact {
        Contact(
            id: readText(stmt, 0),
            firstName: readText(stmt, 1),
            lastName: readText(stmt, 2),
            email: readText(stmt, 3),
            email2: readText(stmt, 4),
            email3: readText(stmt, 5),
            phone: readText(stmt, 6),
            phone2: readText(stmt, 7),
            phone3: readText(stmt, 8),
            company: readText(stmt, 9),
            jobTitle: readText(stmt, 10),
            categoriesRaw: readText(stmt, 11),
            industry: readText(stmt, 12),
            address: readText(stmt, 13),
            address2: readText(stmt, 14),
            city: readText(stmt, 15),
            state: readText(stmt, 16),
            zip: readText(stmt, 17),
            country: readText(stmt, 18),
            website: readText(stmt, 19),
            linkedIn: readText(stmt, 20),
            notes: readText(stmt, 21),
            profilePhotoPath: readText(stmt, 22),
            importantDatesJSON: readText(stmt, 23),
            customFieldsJSON: readText(stmt, 24),
            isDeleted: sqlite3_column_int(stmt, 25) == 1,
            createdAt: readDate(stmt, 26),
            modifiedAt: readDate(stmt, 27)
        )
    }

    // MARK: - Activity CRUD

    func insertActivity(_ a: Activity) {
        let sql = "INSERT OR IGNORE INTO activities (id, contact_id, type, sub_type, subject, body, date, duration, resolution, outlook_id, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, a.id)
            bindText(stmt, 2, a.contactId)
            bindText(stmt, 3, a.type.rawValue)
            bindText(stmt, 4, a.subType.rawValue)
            bindText(stmt, 5, a.subject)
            bindText(stmt, 6, a.body)
            bindDate(stmt, 7, a.date)
            sqlite3_bind_int(stmt, 8, Int32(a.duration))
            bindText(stmt, 9, a.resolution)
            bindOptionalText(stmt, index: 10, value: a.outlookId)
            sqlite3_bind_int(stmt, 11, a.isDeleted ? 1 : 0)
            bindDate(stmt, 12, a.createdAt)
            bindDate(stmt, 13, a.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func updateActivity(_ a: Activity) {
        let sql = "UPDATE activities SET contact_id=?, type=?, sub_type=?, subject=?, body=?, date=?, duration=?, resolution=?, outlook_id=?, is_deleted=?, modified_at=? WHERE id=?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, a.contactId)
            bindText(stmt, 2, a.type.rawValue)
            bindText(stmt, 3, a.subType.rawValue)
            bindText(stmt, 4, a.subject)
            bindText(stmt, 5, a.body)
            bindDate(stmt, 6, a.date)
            sqlite3_bind_int(stmt, 7, Int32(a.duration))
            bindText(stmt, 8, a.resolution)
            bindOptionalText(stmt, index: 9, value: a.outlookId)
            sqlite3_bind_int(stmt, 10, a.isDeleted ? 1 : 0)
            bindDate(stmt, 11, a.modifiedAt)
            bindText(stmt, 12, a.id)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func upsertActivity(_ a: Activity) {
        let sql = "INSERT OR REPLACE INTO activities (id, contact_id, type, sub_type, subject, body, date, duration, resolution, outlook_id, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, a.id)
            bindText(stmt, 2, a.contactId)
            bindText(stmt, 3, a.type.rawValue)
            bindText(stmt, 4, a.subType.rawValue)
            bindText(stmt, 5, a.subject)
            bindText(stmt, 6, a.body)
            bindDate(stmt, 7, a.date)
            sqlite3_bind_int(stmt, 8, Int32(a.duration))
            bindText(stmt, 9, a.resolution)
            bindOptionalText(stmt, index: 10, value: a.outlookId)
            sqlite3_bind_int(stmt, 11, a.isDeleted ? 1 : 0)
            bindDate(stmt, 12, a.createdAt)
            bindDate(stmt, 13, a.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func softDeleteActivity(id: String) {
        let now = Self.iso8601.string(from: Date())
        let sql = "UPDATE activities SET is_deleted = 1, modified_at = ? WHERE id = ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, now); bindText(stmt, 2, id)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func fetchActivitiesForContact(_ contactId: String) -> [Activity] {
        let sql = "SELECT id, contact_id, type, sub_type, subject, body, date, duration, resolution, outlook_id, is_deleted, created_at, modified_at FROM activities WHERE contact_id = ? AND is_deleted = 0 ORDER BY date DESC;"
        var results: [Activity] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, contactId)
            while sqlite3_step(stmt) == SQLITE_ROW { results.append(parseActivity(stmt)) }
        }
        sqlite3_finalize(stmt)
        return results
    }

    func fetchAllActivities() -> [Activity] {
        let sql = "SELECT id, contact_id, type, sub_type, subject, body, date, duration, resolution, outlook_id, is_deleted, created_at, modified_at FROM activities ORDER BY modified_at DESC;"
        var results: [Activity] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW { results.append(parseActivity(stmt)) }
        }
        sqlite3_finalize(stmt)
        return results
    }

    func searchActivities(query: String) -> [Activity] {
        let sql = "SELECT id, contact_id, type, sub_type, subject, body, date, duration, resolution, outlook_id, is_deleted, created_at, modified_at FROM activities WHERE is_deleted = 0 AND (subject LIKE ? OR body LIKE ?) ORDER BY date DESC;"
        let pattern = "%\(query)%"
        var results: [Activity] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, pattern); bindText(stmt, 2, pattern)
            while sqlite3_step(stmt) == SQLITE_ROW { results.append(parseActivity(stmt)) }
        }
        sqlite3_finalize(stmt)
        return results
    }

    func fetchActivitiesForOutlook(_ outlookId: String) -> [Activity] {
        let sql = "SELECT id, contact_id, type, sub_type, subject, body, date, duration, resolution, outlook_id, is_deleted, created_at, modified_at FROM activities WHERE outlook_id = ? AND is_deleted = 0 ORDER BY date DESC;"
        var results: [Activity] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, outlookId)
            while sqlite3_step(stmt) == SQLITE_ROW { results.append(parseActivity(stmt)) }
        }
        sqlite3_finalize(stmt)
        return results
    }

    private func parseActivity(_ stmt: OpaquePointer?) -> Activity {
        Activity(
            id: readText(stmt, 0),
            contactId: readText(stmt, 1),
            type: ActivityType(rawValue: readText(stmt, 2)) ?? .other,
            subType: ActivitySubType(rawValue: readText(stmt, 3)) ?? .other,
            subject: readText(stmt, 4),
            body: readText(stmt, 5),
            date: readDate(stmt, 6),
            duration: Int(sqlite3_column_int(stmt, 7)),
            resolution: readText(stmt, 8),
            outlookId: readOptionalText(stmt, 9),
            isDeleted: sqlite3_column_int(stmt, 10) == 1,
            createdAt: readDate(stmt, 11),
            modifiedAt: readDate(stmt, 12)
        )
    }

    // MARK: - Sales Outlook CRUD

    func insertOutlook(_ o: SalesOutlook) {
        let sql = "INSERT OR IGNORE INTO sales_outlooks (id, contact_id, name, product_id, stage, value, likelihood_rating, start_date, expected_close_date, notes, is_archived, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, o.id)
            bindText(stmt, 2, o.contactId)
            bindText(stmt, 3, o.name)
            bindOptionalText(stmt, index: 4, value: o.productId)
            bindText(stmt, 5, o.stage.rawValue)
            sqlite3_bind_double(stmt, 6, o.value)
            sqlite3_bind_int(stmt, 7, Int32(o.likelihoodRating))
            bindDate(stmt, 8, o.startDate)
            bindOptionalDate(stmt, index: 9, value: o.expectedCloseDate)
            bindText(stmt, 10, o.notes)
            sqlite3_bind_int(stmt, 11, o.isArchived ? 1 : 0)
            sqlite3_bind_int(stmt, 12, o.isDeleted ? 1 : 0)
            bindDate(stmt, 13, o.createdAt)
            bindDate(stmt, 14, o.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func updateOutlook(_ o: SalesOutlook) {
        let sql = "UPDATE sales_outlooks SET contact_id=?, name=?, product_id=?, stage=?, value=?, likelihood_rating=?, start_date=?, expected_close_date=?, notes=?, is_archived=?, is_deleted=?, modified_at=? WHERE id=?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, o.contactId)
            bindText(stmt, 2, o.name)
            bindOptionalText(stmt, index: 3, value: o.productId)
            bindText(stmt, 4, o.stage.rawValue)
            sqlite3_bind_double(stmt, 5, o.value)
            sqlite3_bind_int(stmt, 6, Int32(o.likelihoodRating))
            bindDate(stmt, 7, o.startDate)
            bindOptionalDate(stmt, index: 8, value: o.expectedCloseDate)
            bindText(stmt, 9, o.notes)
            sqlite3_bind_int(stmt, 10, o.isArchived ? 1 : 0)
            sqlite3_bind_int(stmt, 11, o.isDeleted ? 1 : 0)
            bindDate(stmt, 12, o.modifiedAt)
            bindText(stmt, 13, o.id)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func upsertOutlook(_ o: SalesOutlook) {
        let sql = "INSERT OR REPLACE INTO sales_outlooks (id, contact_id, name, product_id, stage, value, likelihood_rating, start_date, expected_close_date, notes, is_archived, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, o.id)
            bindText(stmt, 2, o.contactId)
            bindText(stmt, 3, o.name)
            bindOptionalText(stmt, index: 4, value: o.productId)
            bindText(stmt, 5, o.stage.rawValue)
            sqlite3_bind_double(stmt, 6, o.value)
            sqlite3_bind_int(stmt, 7, Int32(o.likelihoodRating))
            bindDate(stmt, 8, o.startDate)
            bindOptionalDate(stmt, index: 9, value: o.expectedCloseDate)
            bindText(stmt, 10, o.notes)
            sqlite3_bind_int(stmt, 11, o.isArchived ? 1 : 0)
            sqlite3_bind_int(stmt, 12, o.isDeleted ? 1 : 0)
            bindDate(stmt, 13, o.createdAt)
            bindDate(stmt, 14, o.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func softDeleteOutlook(id: String) {
        let now = Self.iso8601.string(from: Date())
        let sql = "UPDATE sales_outlooks SET is_deleted = 1, modified_at = ? WHERE id = ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, now); bindText(stmt, 2, id)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func fetchActiveOutlooks() -> [SalesOutlook] {
        let sql = "SELECT id, contact_id, name, product_id, stage, value, likelihood_rating, start_date, expected_close_date, notes, is_archived, is_deleted, created_at, modified_at FROM sales_outlooks WHERE is_deleted = 0 ORDER BY modified_at DESC;"
        return fetchOutlooks(sql: sql)
    }

    func fetchAllOutlooks() -> [SalesOutlook] {
        let sql = "SELECT id, contact_id, name, product_id, stage, value, likelihood_rating, start_date, expected_close_date, notes, is_archived, is_deleted, created_at, modified_at FROM sales_outlooks ORDER BY modified_at DESC;"
        return fetchOutlooks(sql: sql)
    }

    private func fetchOutlooks(sql: String) -> [SalesOutlook] {
        var results: [SalesOutlook] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW { results.append(parseOutlook(stmt)) }
        }
        sqlite3_finalize(stmt)
        return results
    }

    private func parseOutlook(_ stmt: OpaquePointer?) -> SalesOutlook {
        SalesOutlook(
            id: readText(stmt, 0),
            contactId: readText(stmt, 1),
            name: readText(stmt, 2),
            productId: readOptionalText(stmt, 3),
            stage: SalesStage(rawValue: readText(stmt, 4)) ?? .firstContact,
            value: sqlite3_column_double(stmt, 5),
            likelihoodRating: Int(sqlite3_column_int(stmt, 6)),
            startDate: readDate(stmt, 7),
            expectedCloseDate: readOptionalDate(stmt, 8),
            notes: readText(stmt, 9),
            isArchived: sqlite3_column_int(stmt, 10) == 1,
            isDeleted: sqlite3_column_int(stmt, 11) == 1,
            createdAt: readDate(stmt, 12),
            modifiedAt: readDate(stmt, 13)
        )
    }

    // MARK: - Reminder CRUD

    func insertReminder(_ r: Reminder) {
        let sql = "INSERT OR IGNORE INTO reminders (id, contact_id, title, notes, due_date, is_recurring, recurring_interval_days, is_completed, completed_at, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, r.id)
            bindText(stmt, 2, r.contactId)
            bindText(stmt, 3, r.title)
            bindText(stmt, 4, r.notes)
            bindDate(stmt, 5, r.dueDate)
            sqlite3_bind_int(stmt, 6, r.isRecurring ? 1 : 0)
            sqlite3_bind_int(stmt, 7, Int32(r.recurringIntervalDays))
            sqlite3_bind_int(stmt, 8, r.isCompleted ? 1 : 0)
            bindOptionalDate(stmt, index: 9, value: r.completedAt)
            sqlite3_bind_int(stmt, 10, r.isDeleted ? 1 : 0)
            bindDate(stmt, 11, r.createdAt)
            bindDate(stmt, 12, r.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func updateReminder(_ r: Reminder) {
        let sql = "UPDATE reminders SET contact_id=?, title=?, notes=?, due_date=?, is_recurring=?, recurring_interval_days=?, is_completed=?, completed_at=?, is_deleted=?, modified_at=? WHERE id=?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, r.contactId)
            bindText(stmt, 2, r.title)
            bindText(stmt, 3, r.notes)
            bindDate(stmt, 4, r.dueDate)
            sqlite3_bind_int(stmt, 5, r.isRecurring ? 1 : 0)
            sqlite3_bind_int(stmt, 6, Int32(r.recurringIntervalDays))
            sqlite3_bind_int(stmt, 7, r.isCompleted ? 1 : 0)
            bindOptionalDate(stmt, index: 8, value: r.completedAt)
            sqlite3_bind_int(stmt, 9, r.isDeleted ? 1 : 0)
            bindDate(stmt, 10, r.modifiedAt)
            bindText(stmt, 11, r.id)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func upsertReminder(_ r: Reminder) {
        let sql = "INSERT OR REPLACE INTO reminders (id, contact_id, title, notes, due_date, is_recurring, recurring_interval_days, is_completed, completed_at, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, r.id)
            bindText(stmt, 2, r.contactId)
            bindText(stmt, 3, r.title)
            bindText(stmt, 4, r.notes)
            bindDate(stmt, 5, r.dueDate)
            sqlite3_bind_int(stmt, 6, r.isRecurring ? 1 : 0)
            sqlite3_bind_int(stmt, 7, Int32(r.recurringIntervalDays))
            sqlite3_bind_int(stmt, 8, r.isCompleted ? 1 : 0)
            bindOptionalDate(stmt, index: 9, value: r.completedAt)
            sqlite3_bind_int(stmt, 10, r.isDeleted ? 1 : 0)
            bindDate(stmt, 11, r.createdAt)
            bindDate(stmt, 12, r.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func softDeleteReminder(id: String) {
        let now = Self.iso8601.string(from: Date())
        let sql = "UPDATE reminders SET is_deleted = 1, modified_at = ? WHERE id = ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, now); bindText(stmt, 2, id)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func fetchActiveReminders() -> [Reminder] {
        let sql = "SELECT id, contact_id, title, notes, due_date, is_recurring, recurring_interval_days, is_completed, completed_at, is_deleted, created_at, modified_at FROM reminders WHERE is_deleted = 0 AND is_completed = 0 ORDER BY due_date ASC;"
        return fetchReminders(sql: sql)
    }

    func fetchAllReminders() -> [Reminder] {
        let sql = "SELECT id, contact_id, title, notes, due_date, is_recurring, recurring_interval_days, is_completed, completed_at, is_deleted, created_at, modified_at FROM reminders ORDER BY modified_at DESC;"
        return fetchReminders(sql: sql)
    }

    func fetchRemindersForContact(_ contactId: String) -> [Reminder] {
        let sql = "SELECT id, contact_id, title, notes, due_date, is_recurring, recurring_interval_days, is_completed, completed_at, is_deleted, created_at, modified_at FROM reminders WHERE contact_id = ? AND is_deleted = 0 ORDER BY due_date ASC;"
        var results: [Reminder] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, contactId)
            while sqlite3_step(stmt) == SQLITE_ROW { results.append(parseReminder(stmt)) }
        }
        sqlite3_finalize(stmt)
        return results
    }

    func fetchRemindersInRange(from: Date, to: Date) -> [Reminder] {
        let sql = "SELECT id, contact_id, title, notes, due_date, is_recurring, recurring_interval_days, is_completed, completed_at, is_deleted, created_at, modified_at FROM reminders WHERE is_deleted = 0 AND due_date >= ? AND due_date <= ? ORDER BY due_date ASC;"
        var results: [Reminder] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindDate(stmt, 1, from); bindDate(stmt, 2, to)
            while sqlite3_step(stmt) == SQLITE_ROW { results.append(parseReminder(stmt)) }
        }
        sqlite3_finalize(stmt)
        return results
    }

    private func fetchReminders(sql: String) -> [Reminder] {
        var results: [Reminder] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW { results.append(parseReminder(stmt)) }
        }
        sqlite3_finalize(stmt)
        return results
    }

    private func parseReminder(_ stmt: OpaquePointer?) -> Reminder {
        Reminder(
            id: readText(stmt, 0),
            contactId: readText(stmt, 1),
            title: readText(stmt, 2),
            notes: readText(stmt, 3),
            dueDate: readDate(stmt, 4),
            isRecurring: sqlite3_column_int(stmt, 5) == 1,
            recurringIntervalDays: Int(sqlite3_column_int(stmt, 6)),
            isCompleted: sqlite3_column_int(stmt, 7) == 1,
            completedAt: readOptionalDate(stmt, 8),
            isDeleted: sqlite3_column_int(stmt, 9) == 1,
            createdAt: readDate(stmt, 10),
            modifiedAt: readDate(stmt, 11)
        )
    }

    // MARK: - Attachment CRUD

    func insertAttachment(_ a: Attachment) {
        let sql = "INSERT OR IGNORE INTO attachments (id, contact_id, activity_id, file_name, file_path, file_type, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, a.id)
            bindText(stmt, 2, a.contactId)
            bindOptionalText(stmt, index: 3, value: a.activityId)
            bindText(stmt, 4, a.fileName)
            bindText(stmt, 5, a.filePath)
            bindText(stmt, 6, a.fileType)
            sqlite3_bind_int(stmt, 7, a.isDeleted ? 1 : 0)
            bindDate(stmt, 8, a.createdAt)
            bindDate(stmt, 9, a.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func softDeleteAttachment(id: String) {
        let now = Self.iso8601.string(from: Date())
        let sql = "UPDATE attachments SET is_deleted = 1, modified_at = ? WHERE id = ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, now); bindText(stmt, 2, id)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func fetchAttachmentsForContact(_ contactId: String) -> [Attachment] {
        let sql = "SELECT id, contact_id, activity_id, file_name, file_path, file_type, is_deleted, created_at, modified_at FROM attachments WHERE contact_id = ? AND is_deleted = 0 ORDER BY created_at DESC;"
        var results: [Attachment] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, contactId)
            while sqlite3_step(stmt) == SQLITE_ROW {
                results.append(Attachment(
                    id: readText(stmt, 0),
                    contactId: readText(stmt, 1),
                    activityId: readOptionalText(stmt, 2),
                    fileName: readText(stmt, 3),
                    filePath: readText(stmt, 4),
                    fileType: readText(stmt, 5),
                    isDeleted: sqlite3_column_int(stmt, 6) == 1,
                    createdAt: readDate(stmt, 7),
                    modifiedAt: readDate(stmt, 8)
                ))
            }
        }
        sqlite3_finalize(stmt)
        return results
    }

    func fetchAllAttachments() -> [Attachment] {
        let sql = "SELECT id, contact_id, activity_id, file_name, file_path, file_type, is_deleted, created_at, modified_at FROM attachments ORDER BY modified_at DESC;"
        var results: [Attachment] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                results.append(Attachment(
                    id: readText(stmt, 0),
                    contactId: readText(stmt, 1),
                    activityId: readOptionalText(stmt, 2),
                    fileName: readText(stmt, 3),
                    filePath: readText(stmt, 4),
                    fileType: readText(stmt, 5),
                    isDeleted: sqlite3_column_int(stmt, 6) == 1,
                    createdAt: readDate(stmt, 7),
                    modifiedAt: readDate(stmt, 8)
                ))
            }
        }
        sqlite3_finalize(stmt)
        return results
    }

    // MARK: - Business Info CRUD

    func upsertBusinessInfo(_ b: BusinessInfo) {
        let sql = "INSERT OR REPLACE INTO business_info (id, business_name, address, city, state, zip, phone, phone2, phone3, email, email2, email3, contact_person, contact_person2, website, logo_path, modified_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, b.id)
            bindText(stmt, 2, b.businessName)
            bindText(stmt, 3, b.address)
            bindText(stmt, 4, b.city)
            bindText(stmt, 5, b.state)
            bindText(stmt, 6, b.zip)
            bindText(stmt, 7, b.phone)
            bindText(stmt, 8, b.phone2)
            bindText(stmt, 9, b.phone3)
            bindText(stmt, 10, b.email)
            bindText(stmt, 11, b.email2)
            bindText(stmt, 12, b.email3)
            bindText(stmt, 13, b.contactPerson)
            bindText(stmt, 14, b.contactPerson2)
            bindText(stmt, 15, b.website)
            bindText(stmt, 16, b.logoPath)
            bindDate(stmt, 17, b.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func fetchBusinessInfo() -> BusinessInfo? {
        let sql = "SELECT id, business_name, address, city, state, zip, phone, phone2, phone3, email, email2, email3, contact_person, contact_person2, website, logo_path, modified_at FROM business_info LIMIT 1;"
        var stmt: OpaquePointer?
        var result: BusinessInfo?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            if sqlite3_step(stmt) == SQLITE_ROW {
                result = BusinessInfo(
                    id: readText(stmt, 0),
                    businessName: readText(stmt, 1),
                    address: readText(stmt, 2),
                    city: readText(stmt, 3),
                    state: readText(stmt, 4),
                    zip: readText(stmt, 5),
                    phone: readText(stmt, 6),
                    phone2: readText(stmt, 7),
                    phone3: readText(stmt, 8),
                    email: readText(stmt, 9),
                    email2: readText(stmt, 10),
                    email3: readText(stmt, 11),
                    contactPerson: readText(stmt, 12),
                    contactPerson2: readText(stmt, 13),
                    website: readText(stmt, 14),
                    logoPath: readText(stmt, 15),
                    modifiedAt: readDate(stmt, 16)
                )
            }
        }
        sqlite3_finalize(stmt)
        return result
    }

    // MARK: - Product CRUD

    func insertProduct(_ p: CRMProduct) {
        let sql = "INSERT OR IGNORE INTO products (id, name, description, price, is_active, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, p.id)
            bindText(stmt, 2, p.name)
            bindText(stmt, 3, p.productDescription)
            sqlite3_bind_double(stmt, 4, p.price)
            sqlite3_bind_int(stmt, 5, p.isActive ? 1 : 0)
            sqlite3_bind_int(stmt, 6, p.isDeleted ? 1 : 0)
            bindDate(stmt, 7, p.createdAt)
            bindDate(stmt, 8, p.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func updateProduct(_ p: CRMProduct) {
        let sql = "UPDATE products SET name=?, description=?, price=?, is_active=?, is_deleted=?, modified_at=? WHERE id=?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, p.name)
            bindText(stmt, 2, p.productDescription)
            sqlite3_bind_double(stmt, 3, p.price)
            sqlite3_bind_int(stmt, 4, p.isActive ? 1 : 0)
            sqlite3_bind_int(stmt, 5, p.isDeleted ? 1 : 0)
            bindDate(stmt, 6, p.modifiedAt)
            bindText(stmt, 7, p.id)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func upsertProduct(_ p: CRMProduct) {
        let sql = "INSERT OR REPLACE INTO products (id, name, description, price, is_active, is_deleted, created_at, modified_at) VALUES (?,?,?,?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, p.id)
            bindText(stmt, 2, p.name)
            bindText(stmt, 3, p.productDescription)
            sqlite3_bind_double(stmt, 4, p.price)
            sqlite3_bind_int(stmt, 5, p.isActive ? 1 : 0)
            sqlite3_bind_int(stmt, 6, p.isDeleted ? 1 : 0)
            bindDate(stmt, 7, p.createdAt)
            bindDate(stmt, 8, p.modifiedAt)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func softDeleteProduct(id: String) {
        let now = Self.iso8601.string(from: Date())
        let sql = "UPDATE products SET is_deleted = 1, modified_at = ? WHERE id = ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, now); bindText(stmt, 2, id)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func fetchActiveProducts() -> [CRMProduct] {
        let sql = "SELECT id, name, description, price, is_active, is_deleted, created_at, modified_at FROM products WHERE is_deleted = 0 ORDER BY name ASC;"
        return fetchProducts(sql: sql)
    }

    func fetchAllProducts() -> [CRMProduct] {
        let sql = "SELECT id, name, description, price, is_active, is_deleted, created_at, modified_at FROM products ORDER BY modified_at DESC;"
        return fetchProducts(sql: sql)
    }

    private func fetchProducts(sql: String) -> [CRMProduct] {
        var results: [CRMProduct] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                results.append(CRMProduct(
                    id: readText(stmt, 0),
                    name: readText(stmt, 1),
                    productDescription: readText(stmt, 2),
                    price: sqlite3_column_double(stmt, 3),
                    isActive: sqlite3_column_int(stmt, 4) == 1,
                    isDeleted: sqlite3_column_int(stmt, 5) == 1,
                    createdAt: readDate(stmt, 6),
                    modifiedAt: readDate(stmt, 7)
                ))
            }
        }
        sqlite3_finalize(stmt)
        return results
    }

    // MARK: - Import Record CRUD

    func insertImportRecord(_ r: ImportRecord) {
        let sql = "INSERT OR IGNORE INTO import_records (id, file_name, import_date, record_count, mapping_json) VALUES (?,?,?,?,?);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, 1, r.id)
            bindText(stmt, 2, r.fileName)
            bindDate(stmt, 3, r.importDate)
            sqlite3_bind_int(stmt, 4, Int32(r.recordCount))
            bindText(stmt, 5, r.mappingJSON)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func fetchImportRecords() -> [ImportRecord] {
        let sql = "SELECT id, file_name, import_date, record_count, mapping_json FROM import_records ORDER BY import_date DESC;"
        var results: [ImportRecord] = []
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                results.append(ImportRecord(
                    id: readText(stmt, 0),
                    fileName: readText(stmt, 1),
                    importDate: readDate(stmt, 2),
                    recordCount: Int(sqlite3_column_int(stmt, 3)),
                    mappingJSON: readText(stmt, 4)
                ))
            }
        }
        sqlite3_finalize(stmt)
        return results
    }
}

// ============================================================================
// MARK: - CORE DATA PERSISTENCE (CloudKit Auto-Sync)
// ============================================================================

class PersistenceController {
    static let shared = PersistenceController()
    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentCloudKitContainer(name: "CloudlessCRM")

        if let description = container.persistentStoreDescriptions.first {
            description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(
                containerIdentifier: "iCloud.com.wheelbarrowindustries.cloudlesscrm"
            )
            description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
            description.setOption(true as NSNumber, forKey: NSMigratePersistentStoresAutomaticallyOption)
            description.setOption(true as NSNumber, forKey: NSInferMappingModelAutomaticallyOption)
        }

        container.loadPersistentStores { description, error in
            if let error = error as NSError? {
                print("[coredata] Load error: \(error), \(error.userInfo)")
                if let url = description.url {
                    print("[coredata] Deleting incompatible store at \(url)")
                    try? FileManager.default.removeItem(at: url)
                    try? FileManager.default.removeItem(at: url.appendingPathExtension("wal"))
                    try? FileManager.default.removeItem(at: url.appendingPathExtension("shm"))
                }
                self.container.loadPersistentStores { _, retryError in
                    if let retryError = retryError {
                        print("[coredata] Retry load error: \(retryError)")
                    } else {
                        print("[coredata] Store recreated successfully")
                    }
                }
            } else {
                print("[coredata] Store loaded: \(description.url?.lastPathComponent ?? "unknown")")
            }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    var context: NSManagedObjectContext { container.viewContext }

    func save() {
        guard context.hasChanges else { return }
        do { try context.save() } catch { print("[coredata] Save error: \(error)") }
    }
}

// ============================================================================
// MARK: - CLOUDKIT SYNC ENGINE (Core Data Bridge)
// ============================================================================

@MainActor
extension Notification.Name {
    static let cloudlessCRMSyncPullComplete = Notification.Name("cloudlessCRMSyncPullComplete")
}

@Observable
class CloudKitSyncEngine {
    static let shared = CloudKitSyncEngine()
    private let persistence = PersistenceController.shared
    private var pushDebounceTimer: Timer?
    private var isPulling = false

    var isSyncing = false
    var lastSyncDate: Date?
    var syncStatus: SyncStatus = .idle

    enum SyncStatus: Equatable {
        case idle, syncing, synced, offline, error(String)

        var displayText: String {
            switch self {
            case .idle:           return "Ready"
            case .syncing:        return "Syncing..."
            case .synced:         return "Synced"
            case .offline:        return "Local Only"
            case .error(let msg): return "Error: \(msg)"
            }
        }
    }

    init() {}

    var isSyncEnabled: Bool {
        if UserDefaults.standard.object(forKey: "iCloudSyncEnabled") == nil { return true }
        return UserDefaults.standard.bool(forKey: "iCloudSyncEnabled")
    }

    func scheduleBulkPush() {
        guard isSyncEnabled else { return }
        pushDebounceTimer?.invalidate()
        pushDebounceTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
            self?.pushAllToCoreData()
        }
    }

    // MARK: - Push SQLite -> Core Data

    func pushAllToCoreData() {
        guard isSyncEnabled else {
            syncStatus = .offline
            return
        }
        guard !isSyncing else { return }
        DispatchQueue.main.async { self.isSyncing = true }
        syncStatus = .syncing

        let contacts = DatabaseManager.shared.fetchAllContacts()
        let activities = DatabaseManager.shared.fetchAllActivities()
        let outlooks = DatabaseManager.shared.fetchAllOutlooks()
        let reminders = DatabaseManager.shared.fetchAllReminders()
        let products = DatabaseManager.shared.fetchAllProducts()

        print("[sync] Pushing \(contacts.count) contacts, \(activities.count) activities, \(outlooks.count) outlooks, \(reminders.count) reminders, \(products.count) products")

        persistence.container.performBackgroundTask { bgContext in
            bgContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy

            for c in contacts { Self.bgUpsertCDContact(c, context: bgContext) }
            for a in activities { Self.bgUpsertCDActivity(a, context: bgContext) }
            for o in outlooks { Self.bgUpsertCDOutlook(o, context: bgContext) }
            for r in reminders { Self.bgUpsertCDReminder(r, context: bgContext) }
            for p in products { Self.bgUpsertCDProduct(p, context: bgContext) }

            do {
                if bgContext.hasChanges { try bgContext.save() }
                print("[sync] Push complete")
            } catch {
                print("[sync] Push save error: \(error)")
            }

            DispatchQueue.main.async {
                self.lastSyncDate = Date()
                self.isSyncing = false
                self.syncStatus = .synced
            }
        }
    }

    // MARK: - Pull Core Data -> SQLite

    func pullFromCoreData() {
        guard isSyncEnabled else {
            syncStatus = .offline
            return
        }
        guard !isPulling else { return }
        isPulling = true
        syncStatus = .syncing

        let sqliteContacts = DatabaseManager.shared.fetchAllContacts()
        let sqliteActivities = DatabaseManager.shared.fetchAllActivities()
        let sqliteOutlooks = DatabaseManager.shared.fetchAllOutlooks()
        let sqliteReminders = DatabaseManager.shared.fetchAllReminders()
        let sqliteProducts = DatabaseManager.shared.fetchAllProducts()

        let sqliteContactById = Dictionary(sqliteContacts.map { ($0.id, $0) }, uniquingKeysWith: { a, b in a.modifiedAt > b.modifiedAt ? a : b })
        let sqliteActivityById = Dictionary(sqliteActivities.map { ($0.id, $0) }, uniquingKeysWith: { a, b in a.modifiedAt > b.modifiedAt ? a : b })
        let sqliteOutlookById = Dictionary(sqliteOutlooks.map { ($0.id, $0) }, uniquingKeysWith: { a, b in a.modifiedAt > b.modifiedAt ? a : b })
        let sqliteReminderById = Dictionary(sqliteReminders.map { ($0.id, $0) }, uniquingKeysWith: { a, b in a.modifiedAt > b.modifiedAt ? a : b })
        let sqliteProductById = Dictionary(sqliteProducts.map { ($0.id, $0) }, uniquingKeysWith: { a, b in a.modifiedAt > b.modifiedAt ? a : b })

        persistence.container.performBackgroundTask { bgContext in
            bgContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
            var needsPush = false

            // --- CONTACTS ---
            let cdContacts = (try? bgContext.fetch(CDContact.fetchRequest())) ?? []
            if cdContacts.isEmpty && !sqliteContacts.isEmpty {
                DispatchQueue.main.async { self.isPulling = false; self.pushAllToCoreData() }
                return
            }
            let cdContactById = Dictionary(cdContacts.compactMap { cd -> (String, CDContact)? in
                guard let id = cd.id, !id.isEmpty else { return nil }
                return (id, cd)
            }, uniquingKeysWith: { a, b in Self.dateFromString(a.modifiedAt ?? "") > Self.dateFromString(b.modifiedAt ?? "") ? a : b })

            let allContactIds = Set(cdContactById.keys).union(Set(sqliteContactById.keys))
            for id in allContactIds {
                if let cd = cdContactById[id], sqliteContactById[id] == nil {
                    DatabaseManager.shared.upsertContact(Self.contactFromCD(cd))
                } else if cdContactById[id] == nil, sqliteContactById[id] != nil {
                    needsPush = true
                } else if let cd = cdContactById[id], let local = sqliteContactById[id] {
                    let cdMod = Self.dateFromString(cd.modifiedAt ?? "")
                    if cdMod > local.modifiedAt {
                        DatabaseManager.shared.upsertContact(Self.contactFromCD(cd))
                    } else if local.modifiedAt > cdMod {
                        needsPush = true
                    }
                }
            }

            // --- ACTIVITIES ---
            let cdActivities = (try? bgContext.fetch(CDActivity.fetchRequest())) ?? []
            let cdActivityById = Dictionary(cdActivities.compactMap { cd -> (String, CDActivity)? in
                guard let id = cd.id, !id.isEmpty else { return nil }
                return (id, cd)
            }, uniquingKeysWith: { a, b in Self.dateFromString(a.modifiedAt ?? "") > Self.dateFromString(b.modifiedAt ?? "") ? a : b })
            let allActivityIds = Set(cdActivityById.keys).union(Set(sqliteActivityById.keys))
            for id in allActivityIds {
                if let cd = cdActivityById[id], sqliteActivityById[id] == nil {
                    DatabaseManager.shared.upsertActivity(Self.activityFromCD(cd))
                } else if cdActivityById[id] == nil, sqliteActivityById[id] != nil {
                    needsPush = true
                } else if let cd = cdActivityById[id], let local = sqliteActivityById[id] {
                    let cdMod = Self.dateFromString(cd.modifiedAt ?? "")
                    if cdMod > local.modifiedAt { DatabaseManager.shared.upsertActivity(Self.activityFromCD(cd)) }
                    else if local.modifiedAt > cdMod { needsPush = true }
                }
            }

            // --- OUTLOOKS ---
            let cdOutlooks = (try? bgContext.fetch(CDSalesOutlook.fetchRequest())) ?? []
            let cdOutlookById = Dictionary(cdOutlooks.compactMap { cd -> (String, CDSalesOutlook)? in
                guard let id = cd.id, !id.isEmpty else { return nil }
                return (id, cd)
            }, uniquingKeysWith: { a, b in Self.dateFromString(a.modifiedAt ?? "") > Self.dateFromString(b.modifiedAt ?? "") ? a : b })
            let allOutlookIds = Set(cdOutlookById.keys).union(Set(sqliteOutlookById.keys))
            for id in allOutlookIds {
                if let cd = cdOutlookById[id], sqliteOutlookById[id] == nil {
                    DatabaseManager.shared.upsertOutlook(Self.outlookFromCD(cd))
                } else if cdOutlookById[id] == nil, sqliteOutlookById[id] != nil {
                    needsPush = true
                } else if let cd = cdOutlookById[id], let local = sqliteOutlookById[id] {
                    let cdMod = Self.dateFromString(cd.modifiedAt ?? "")
                    if cdMod > local.modifiedAt { DatabaseManager.shared.upsertOutlook(Self.outlookFromCD(cd)) }
                    else if local.modifiedAt > cdMod { needsPush = true }
                }
            }

            // --- REMINDERS ---
            let cdReminders = (try? bgContext.fetch(CDReminder.fetchRequest())) ?? []
            let cdReminderById = Dictionary(cdReminders.compactMap { cd -> (String, CDReminder)? in
                guard let id = cd.id, !id.isEmpty else { return nil }
                return (id, cd)
            }, uniquingKeysWith: { a, b in Self.dateFromString(a.modifiedAt ?? "") > Self.dateFromString(b.modifiedAt ?? "") ? a : b })
            let allReminderIds = Set(cdReminderById.keys).union(Set(sqliteReminderById.keys))
            for id in allReminderIds {
                if let cd = cdReminderById[id], sqliteReminderById[id] == nil {
                    DatabaseManager.shared.upsertReminder(Self.reminderFromCD(cd))
                } else if cdReminderById[id] == nil, sqliteReminderById[id] != nil {
                    needsPush = true
                } else if let cd = cdReminderById[id], let local = sqliteReminderById[id] {
                    let cdMod = Self.dateFromString(cd.modifiedAt ?? "")
                    if cdMod > local.modifiedAt { DatabaseManager.shared.upsertReminder(Self.reminderFromCD(cd)) }
                    else if local.modifiedAt > cdMod { needsPush = true }
                }
            }

            // --- PRODUCTS ---
            let cdProducts = (try? bgContext.fetch(CDProduct.fetchRequest())) ?? []
            let cdProductById = Dictionary(cdProducts.compactMap { cd -> (String, CDProduct)? in
                guard let id = cd.id, !id.isEmpty else { return nil }
                return (id, cd)
            }, uniquingKeysWith: { a, b in Self.dateFromString(a.modifiedAt ?? "") > Self.dateFromString(b.modifiedAt ?? "") ? a : b })
            let allProductIds = Set(cdProductById.keys).union(Set(sqliteProductById.keys))
            for id in allProductIds {
                if let cd = cdProductById[id], sqliteProductById[id] == nil {
                    DatabaseManager.shared.upsertProduct(Self.productFromCD(cd))
                } else if cdProductById[id] == nil, sqliteProductById[id] != nil {
                    needsPush = true
                } else if let cd = cdProductById[id], let local = sqliteProductById[id] {
                    let cdMod = Self.dateFromString(cd.modifiedAt ?? "")
                    if cdMod > local.modifiedAt { DatabaseManager.shared.upsertProduct(Self.productFromCD(cd)) }
                    else if local.modifiedAt > cdMod { needsPush = true }
                }
            }

            DispatchQueue.main.async {
                self.isPulling = false
                self.lastSyncDate = Date()
                self.syncStatus = .synced
                NotificationCenter.default.post(name: .cloudlessCRMSyncPullComplete, object: nil)
                if needsPush { self.pushAllToCoreData() }
            }
        }
    }

    // MARK: - Full Sync

    @MainActor
    func performFullSync(appState: AppState) async {
        syncStatus = .syncing
        pushAllToCoreData()
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        pullFromCoreData()
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        appState.reloadContacts()
        appState.reloadAllOutlooks()
        appState.reloadReminders()
        appState.reloadProducts()
        syncStatus = .synced
    }

    // MARK: - CD -> Model Helpers

    private static func contactFromCD(_ cd: CDContact) -> Contact {
        Contact(
            id: cd.id ?? "", firstName: cd.firstName ?? "", lastName: cd.lastName ?? "",
            email: cd.email ?? "", email2: cd.email2 ?? "", email3: cd.email3 ?? "",
            phone: cd.phone ?? "", phone2: cd.phone2 ?? "", phone3: cd.phone3 ?? "",
            company: cd.company ?? "", jobTitle: cd.jobTitle ?? "",
            categoriesRaw: cd.category ?? "Prospect",
            industry: cd.industry ?? "", address: cd.address ?? "", address2: cd.address2 ?? "",
            city: cd.city ?? "", state: cd.state ?? "", zip: cd.zip ?? "", country: cd.country ?? "",
            website: cd.website ?? "", linkedIn: cd.linkedIn ?? "", notes: cd.notes ?? "",
            profilePhotoPath: cd.profilePhotoPath ?? "",
            importantDatesJSON: cd.importantDatesJSON ?? "[]", customFieldsJSON: cd.customFieldsJSON ?? "{}",
            isDeleted: cd.isSoftDeleted, createdAt: dateFromString(cd.createdAt ?? ""),
            modifiedAt: dateFromString(cd.modifiedAt ?? "")
        )
    }

    private static func activityFromCD(_ cd: CDActivity) -> Activity {
        Activity(
            id: cd.id ?? "", contactId: cd.contactId ?? "",
            type: ActivityType(rawValue: cd.type ?? "Other") ?? .other,
            subType: ActivitySubType(rawValue: cd.subType ?? "Other") ?? .other,
            subject: cd.subject ?? "", body: cd.body ?? "",
            date: dateFromString(cd.date ?? ""), duration: Int(cd.duration),
            resolution: cd.resolution ?? "", outlookId: cd.outlookId,
            isDeleted: cd.isSoftDeleted, createdAt: dateFromString(cd.createdAt ?? ""),
            modifiedAt: dateFromString(cd.modifiedAt ?? "")
        )
    }

    private static func outlookFromCD(_ cd: CDSalesOutlook) -> SalesOutlook {
        SalesOutlook(
            id: cd.id ?? "", contactId: cd.contactId ?? "", name: cd.name ?? "",
            productId: cd.productId, stage: SalesStage(rawValue: cd.stage ?? "First Contact") ?? .firstContact,
            value: cd.value, likelihoodRating: Int(cd.likelihoodRating),
            startDate: dateFromString(cd.startDate ?? ""),
            expectedCloseDate: cd.expectedCloseDate != nil ? dateFromString(cd.expectedCloseDate!) : nil,
            notes: cd.notes ?? "", isArchived: cd.isArchived, isDeleted: cd.isSoftDeleted,
            createdAt: dateFromString(cd.createdAt ?? ""), modifiedAt: dateFromString(cd.modifiedAt ?? "")
        )
    }

    private static func reminderFromCD(_ cd: CDReminder) -> Reminder {
        Reminder(
            id: cd.id ?? "", contactId: cd.contactId ?? "", title: cd.title ?? "",
            notes: cd.notes ?? "", dueDate: dateFromString(cd.dueDate ?? ""),
            isRecurring: cd.isRecurring, recurringIntervalDays: Int(cd.recurringIntervalDays),
            isCompleted: cd.isCompleted,
            completedAt: cd.completedAt != nil ? dateFromString(cd.completedAt!) : nil,
            isDeleted: cd.isSoftDeleted, createdAt: dateFromString(cd.createdAt ?? ""),
            modifiedAt: dateFromString(cd.modifiedAt ?? "")
        )
    }

    private static func productFromCD(_ cd: CDProduct) -> CRMProduct {
        CRMProduct(
            id: cd.id ?? "", name: cd.name ?? "", productDescription: cd.productDescription ?? "",
            price: cd.price, isActive: cd.isActive, isDeleted: cd.isSoftDeleted,
            createdAt: dateFromString(cd.createdAt ?? ""), modifiedAt: dateFromString(cd.modifiedAt ?? "")
        )
    }

    // MARK: - Model -> CD Upsert Helpers

    private static func bgUpsertCDContact(_ c: Contact, context: NSManagedObjectContext) {
        let request: NSFetchRequest<CDContact> = CDContact.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", c.id)
        let cd = (try? context.fetch(request))?.first ?? CDContact(context: context)
        cd.id = c.id; cd.firstName = c.firstName; cd.lastName = c.lastName
        cd.email = c.email; cd.email2 = c.email2; cd.email3 = c.email3
        cd.phone = c.phone; cd.phone2 = c.phone2; cd.phone3 = c.phone3
        cd.company = c.company; cd.jobTitle = c.jobTitle; cd.category = c.categoriesRaw
        cd.industry = c.industry; cd.address = c.address; cd.address2 = c.address2
        cd.city = c.city; cd.state = c.state; cd.zip = c.zip; cd.country = c.country
        cd.website = c.website; cd.linkedIn = c.linkedIn; cd.notes = c.notes
        cd.profilePhotoPath = c.profilePhotoPath
        cd.importantDatesJSON = c.importantDatesJSON; cd.customFieldsJSON = c.customFieldsJSON
        cd.isSoftDeleted = c.isDeleted
        cd.createdAt = stringFromDate(c.createdAt); cd.modifiedAt = stringFromDate(c.modifiedAt)
    }

    private static func bgUpsertCDActivity(_ a: Activity, context: NSManagedObjectContext) {
        let request: NSFetchRequest<CDActivity> = CDActivity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", a.id)
        let cd = (try? context.fetch(request))?.first ?? CDActivity(context: context)
        cd.id = a.id; cd.contactId = a.contactId; cd.type = a.type.rawValue; cd.subType = a.subType.rawValue
        cd.subject = a.subject; cd.body = a.body; cd.date = stringFromDate(a.date)
        cd.duration = Int32(a.duration); cd.resolution = a.resolution; cd.outlookId = a.outlookId
        cd.isSoftDeleted = a.isDeleted
        cd.createdAt = stringFromDate(a.createdAt); cd.modifiedAt = stringFromDate(a.modifiedAt)
    }

    private static func bgUpsertCDOutlook(_ o: SalesOutlook, context: NSManagedObjectContext) {
        let request: NSFetchRequest<CDSalesOutlook> = CDSalesOutlook.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", o.id)
        let cd = (try? context.fetch(request))?.first ?? CDSalesOutlook(context: context)
        cd.id = o.id; cd.contactId = o.contactId; cd.name = o.name; cd.productId = o.productId
        cd.stage = o.stage.rawValue; cd.value = o.value; cd.likelihoodRating = Int32(o.likelihoodRating)
        cd.startDate = stringFromDate(o.startDate)
        cd.expectedCloseDate = o.expectedCloseDate.map { stringFromDate($0) }
        cd.notes = o.notes; cd.isArchived = o.isArchived; cd.isSoftDeleted = o.isDeleted
        cd.createdAt = stringFromDate(o.createdAt); cd.modifiedAt = stringFromDate(o.modifiedAt)
    }

    private static func bgUpsertCDReminder(_ r: Reminder, context: NSManagedObjectContext) {
        let request: NSFetchRequest<CDReminder> = CDReminder.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", r.id)
        let cd = (try? context.fetch(request))?.first ?? CDReminder(context: context)
        cd.id = r.id; cd.contactId = r.contactId; cd.title = r.title; cd.notes = r.notes
        cd.dueDate = stringFromDate(r.dueDate); cd.isRecurring = r.isRecurring
        cd.recurringIntervalDays = Int32(r.recurringIntervalDays)
        cd.isCompleted = r.isCompleted; cd.completedAt = r.completedAt.map { stringFromDate($0) }
        cd.isSoftDeleted = r.isDeleted
        cd.createdAt = stringFromDate(r.createdAt); cd.modifiedAt = stringFromDate(r.modifiedAt)
    }

    private static func bgUpsertCDProduct(_ p: CRMProduct, context: NSManagedObjectContext) {
        let request: NSFetchRequest<CDProduct> = CDProduct.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", p.id)
        let cd = (try? context.fetch(request))?.first ?? CDProduct(context: context)
        cd.id = p.id; cd.name = p.name; cd.productDescription = p.productDescription
        cd.price = p.price; cd.isActive = p.isActive; cd.isSoftDeleted = p.isDeleted
        cd.createdAt = stringFromDate(p.createdAt); cd.modifiedAt = stringFromDate(p.modifiedAt)
    }

    // MARK: - Date Helpers

    private static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static func stringFromDate(_ date: Date) -> String { iso8601.string(from: date) }
    private static func dateFromString(_ str: String) -> Date { iso8601.date(from: str) ?? Date() }
}

// ============================================================================
// MARK: - HELPER UTILITIES
// ============================================================================

struct CRMUtilities {
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        return f
    }()

    private static let displayDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    private static let displayDateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    private static let relativeDateFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f
    }()

    static func dateString(from date: Date) -> String { dateFormatter.string(from: date) }
    static func date(from string: String) -> Date? { dateFormatter.date(from: string) }
    static func displayString(from date: Date) -> String { displayDateFormatter.string(from: date) }
    static func displayDateTimeString(from date: Date) -> String { displayDateTimeFormatter.string(from: date) }
    static func relativeString(from date: Date) -> String { relativeDateFormatter.localizedString(for: date, relativeTo: Date()) }

    static func isToday(_ date: Date) -> Bool { Calendar.current.isDateInToday(date) }
    static func isPast(_ date: Date) -> Bool { date < Date() }

    static func startOfWeek(for date: Date) -> Date {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return calendar.date(from: components) ?? date
    }

    static func datesInWeek(for date: Date) -> [Date] {
        let start = startOfWeek(for: date)
        return (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: start) }
    }

    static func startOfMonth(for date: Date) -> Date {
        let components = Calendar.current.dateComponents([.year, .month], from: date)
        return Calendar.current.date(from: components) ?? date
    }

    static func daysInMonth(for date: Date) -> [Date] {
        let start = startOfMonth(for: date)
        let range = Calendar.current.range(of: .day, in: .month, for: date)!
        return range.compactMap { Calendar.current.date(byAdding: .day, value: $0 - 1, to: start) }
    }

    static func formatCurrency(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        return formatter.string(from: NSNumber(value: value)) ?? "$\(value)"
    }
}

// ============================================================================
// MARK: - PLATFORM UTILITIES
// ============================================================================

struct PlatformUtilities {
    static var isMacOS: Bool {
        #if os(macOS)
        return true
        #else
        return false
        #endif
    }

    static var isIPad: Bool {
        #if os(iOS)
        return UIDevice.current.userInterfaceIdiom == .pad
        #else
        return false
        #endif
    }

    static var sidebarWidth: CGFloat {
        #if os(macOS)
        return 240
        #else
        return 300
        #endif
    }

    static var contentPadding: CGFloat {
        #if os(macOS)
        return 16
        #else
        return 20
        #endif
    }

    static func hapticFeedback(_ style: HapticStyle = .medium) {
        #if os(iOS)
        let generator: UIImpactFeedbackGenerator
        switch style {
        case .light:  generator = UIImpactFeedbackGenerator(style: .light)
        case .medium: generator = UIImpactFeedbackGenerator(style: .medium)
        case .heavy:  generator = UIImpactFeedbackGenerator(style: .heavy)
        }
        generator.impactOccurred()
        #endif
    }

    static func hapticNotification(_ type: NotificationHapticType = .success) {
        #if os(iOS)
        let generator = UINotificationFeedbackGenerator()
        switch type {
        case .success: generator.notificationOccurred(.success)
        case .warning: generator.notificationOccurred(.warning)
        case .error:   generator.notificationOccurred(.error)
        }
        #endif
    }

    enum HapticStyle { case light, medium, heavy }
    enum NotificationHapticType { case success, warning, error }
}

// ============================================================================
// MARK: - USER DEFAULTS KEYS
// ============================================================================

struct AppDefaults {
    static let iCloudSyncEnabled = "iCloudSyncEnabled"
    static let hasCompletedOnboarding = "crm_has_completed_onboarding"
    static let defaultCategoryFilter = "crm_default_category_filter"
    static let calendarDefaultView = "crm_calendar_default_view"
}

// ============================================================================
// MARK: - APP LANGUAGE
// ============================================================================

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case system, en, es, de, ptBR = "pt-BR", ptPT = "pt-PT", ja, it, fr, nl, da, cs, hu, sv, nb, pl, el, tr, id, th, zhHans = "zh-Hans", zhHant = "zh-Hant", ko

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "System Default"
        case .en: return "English"
        case .es: return "Espanol"
        case .de: return "Deutsch"
        case .ptBR: return "Portugues (Brasil)"
        case .ptPT: return "Portugues (Portugal)"
        case .ja: return "Japanese"
        case .it: return "Italiano"
        case .fr: return "Francais"
        case .nl: return "Nederlands"
        case .da: return "Dansk"
        case .cs: return "Cestina"
        case .hu: return "Magyar"
        case .sv: return "Svenska"
        case .nb: return "Norsk"
        case .pl: return "Polski"
        case .el: return "Greek"
        case .tr: return "Turkce"
        case .id: return "Bahasa Indonesia"
        case .th: return "Thai"
        case .zhHans: return "Chinese (Simplified)"
        case .zhHant: return "Chinese (Traditional)"
        case .ko: return "Korean"
        }
    }

    var localeIdentifier: String? {
        switch self {
        case .system: return nil
        default: return rawValue
        }
    }
}

// ============================================================================
// MARK: - LANGUAGE MANAGER
// ============================================================================

class LanguageManager: ObservableObject {
    static let shared = LanguageManager()
    @Published var currentLocale: Locale = .current
    private(set) var localizedBundle: Bundle = .main

    private init() { applyStoredLanguage() }

    func applyStoredLanguage() {
        let lang = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "appLanguage") ?? "system") ?? .system
        if let localeId = lang.localeIdentifier {
            currentLocale = Locale(identifier: localeId)
            UserDefaults.standard.set([localeId], forKey: "AppleLanguages")
            loadBundle(for: localeId)
        } else {
            currentLocale = .current
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            localizedBundle = .main
        }
        UserDefaults.standard.synchronize()
    }

    func setLanguage(_ language: AppLanguage) {
        UserDefaults.standard.set(language.rawValue, forKey: "appLanguage")
        if let localeId = language.localeIdentifier {
            currentLocale = Locale(identifier: localeId)
            UserDefaults.standard.set([localeId], forKey: "AppleLanguages")
            loadBundle(for: localeId)
        } else {
            currentLocale = .current
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            localizedBundle = .main
        }
        UserDefaults.standard.synchronize()
        NotificationCenter.default.post(name: .languageDidChange, object: nil)
    }

    private func loadBundle(for localeId: String) {
        let candidates = [localeId, String(localeId.prefix(2))]
        for candidate in candidates {
            if let path = Bundle.main.path(forResource: candidate, ofType: "lproj"),
               let bundle = Bundle(path: path) {
                localizedBundle = bundle
                return
            }
        }
        localizedBundle = .main
    }
}

func L(_ key: String, comment: String = "") -> String {
    NSLocalizedString(key, bundle: LanguageManager.shared.localizedBundle, comment: comment)
}

@MainActor
extension Notification.Name {
    static let languageDidChange = Notification.Name("languageDidChange")
}
