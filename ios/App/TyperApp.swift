import StoreKit
import SwiftUI

@main
struct TyperApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
    }
}

/// Typer's palette: the app icon's ink and cream, and the yellow of the mode key and macOS badge.
private extension Color {
    static let yellow = Color(red: 0xf5 / 255, green: 0xc8 / 255, blue: 0x42 / 255)
    static let ink = Color(red: 0x1a / 255, green: 0x1a / 255, blue: 0x1a / 255)
    static let cream = Color(red: 0xed / 255, green: 0xea / 255, blue: 0xe3 / 255)
    /// Page and card colours that follow light and dark mode.
    static let page = dynamic(light: (0xf7, 0xf5, 0xf0), dark: (0x1d, 0x1c, 0x1a))
    static let card = dynamic(light: (0xff, 0xff, 0xff), dark: (0x2a, 0x29, 0x26))
    static let darkCard = dynamic(light: (0x1a, 0x1a, 0x1a), dark: (0x2a, 0x29, 0x26))
    static let muted = dynamic(light: (0x5f, 0x5b, 0x53), dark: (0xa8, 0xa2, 0x94))

    static func dynamic(light: (Int, Int, Int), dark: (Int, Int, Int)) -> Color {
        func ui(_ c: (Int, Int, Int)) -> UIColor {
            UIColor(red: CGFloat(c.0) / 255, green: CGFloat(c.1) / 255, blue: CGFloat(c.2) / 255, alpha: 1)
        }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }
}

/// The Companion app's copy in Khmer and English. iOS has no Khmer system language, so the app has its
/// own switch instead of following the phone's language. iOS menu names stay in English, as on the phone.
private struct Copy {
    let tagline: String
    let setup: String
    let featuresTitle: String
    let steps: [(title: String, detail: String)]
    let clipTitle: String
    let clipDetail: String
    let hapticTitle: String
    let hapticLevels: [String]
    let doubleSpaceTitle: String
    let doubleSpaceDetail: String
    let numberRowTitle: String
    let numberRowDetail: String
    let typingTitle: String
    /// Auto-Capitalization, Auto-Correction, Caps Lock, Predictive, "." Shortcut: title and a line each.
    let typing: [(title: String, detail: String)]
    let aboutTitle: String
    let about: String
    let madeBy: String
    let openSettings: String
    let tryTitle: String
    let tryHere: String
    let welcome: String
    let addKeyboard: String
    let tryDetail: String
    /// Onboarding tour pages, in order: type, double space, suggestions, layout, english.
    let tour: [(title: String, detail: String)]
    let next: String
    let start: String
    let done: String
    /// The one-time rating question, after a few days of typing (RatePrompt).
    let rateAsk: String
    let rateDetail: String
    let rateYes: String
    let rateNo: String

    static let khmer = Copy(
        tagline: "វាយខ្មែរ ដូចពេលអ្នកឆាត។",
        setup: "ការរៀបចំ",
        featuresTitle: "មុខងារ",
        steps: [
            ("បើក Keyboards", "Settings › General › Keyboard › Keyboards"),
            ("បន្ថែម Typer", "ចុច Add New Keyboard ហើយជ្រើស Typer (សរសេរ)"),
            ("Allow Full Access", "ស្រេចចិត្ត៖ ចុច Typer (សរសេរ) ហើយបើកវា ដើម្បីមានការញ័រ សំឡេង និងប្រវត្តិចម្លង"),
            ("ចាប់ផ្តើមវាយ", "ចុចជាប់គ្រាប់ចុចរូបផែនដី ហើយជ្រើស Typer (សរសេរ)"),
        ],
        clipTitle: "ប្រវត្តិចម្លង",
        clipDetail: "ចងចាំអ្វីដែលអ្នកចម្លង។ បិទវា នឹងលុបចោលទាំងអស់។",
        hapticTitle: "ញ័រពេលចុច",
        hapticLevels: ["បិទ", "ស្រាល", "មធ្យម", "ខ្លាំងបន្តិច", "ខ្លាំង"],
        doubleSpaceTitle: "ដកឃ្លាពីរដង ដើម្បីជ្រើសពាក្យ",
        doubleSpaceDetail: "ដកឃ្លាពីរដង ជ្រើសពាក្យទីមួយ ហើយ Typer ចងចាំវា",
        numberRowTitle: "ជួរលេខ",
        numberRowDetail: "បង្ហាញលេខ 1–0 មួយជួរ នៅលើអក្សរ",
        typingTitle: "ការវាយអង់គ្លេស",
        typing: [
            ("អក្សរធំស្វ័យប្រវត្តិ", "អក្សរធំនៅដើមប្រយោគ"),
            ("កែពាក្យស្វ័យប្រវត្តិ", "កែពាក្យខុស ពេលចុច space"),
            ("ចាក់សោអក្សរធំ", "ចុច shift ពីរដង"),
            ("ពាក្យណែនាំ", "បង្ហាញពាក្យអង់គ្លេស ពេលវាយ"),
            ("ផ្លូវកាត់ \".\"", "ចុច space ពីរដង ដើម្បីដាក់ចំណុច"),
        ],
        aboutTitle: "ទូរស័ព្ទរបស់អ្នក ទិន្នន័យរបស់អ្នក",
        about: "Full Access សម្រាប់តែការញ័រ សំឡេងចុច និងប្រវត្តិចម្លងប៉ុណ្ណោះ។ Typer មិនប្រើអ៊ីនធឺណិតទេ ហើយអ្វីដែលអ្នកវាយ មិនចេញពីទូរស័ព្ទរបស់អ្នកឡើយ។ ក្តារចុចនៅតែដំណើរការពេញលេញ ទោះបីអ្នកមិនបើកក៏ដោយ។",
        madeBy: "បង្កើតដោយ Sokchhunly Nel · Bayon Labs",
        openSettings: "បើក Settings",
        tryTitle: "សាកវាយ",
        tryHere: "knhom tov sala rean",
        welcome: "សូមស្វាគមន៍",
        addKeyboard: "បន្ថែមក្តារចុច",
        tryDetail: "ចុចក្នុងប្រអប់ខាងក្រោម ហើយវាយ knhom tov។ បើមិនឃើញ Typer សូមចុចជាប់គ្រាប់ចុចរូបផែនដី។",
        tour: [
            ("វាយដូចពេលឆាត", "វាយ knhom tov ជាអក្សរឡាតាំង ហើយចុចពាក្យដែលបានណែនាំ ដើម្បីបានជា ខ្ញុំទៅ។"),
            ("ដកឃ្លាពីរដង", "ចុចដកឃ្លាពីរដង ដើម្បីជ្រើសពាក្យទីមួយ។ Typer ចងចាំពាក្យដែលអ្នកជ្រើស។"),
            ("មើលជម្រើសទាំងអស់", "ចុចលេខ ដើម្បីបើកបញ្ជី ហើយជ្រើសពាក្យដែលអ្នកចង់បាន។"),
            ("វាយអក្សរខ្មែរផ្ទាល់", "ចុច កខគ ដើម្បីបើកក្ដារចុចខ្មែរ។ ចុច abc ដើម្បីត្រឡប់វិញ។"),
            ("ប្ដូរទៅអង់គ្លេស", "ចុចគ្រាប់ ខ ដើម្បីវាយអង់គ្លេសធម្មតា។ ចុចម្ដងទៀត ដើម្បីត្រឡប់មកខ្មែរ។"),
        ],
        next: "បន្ទាប់",
        start: "ចាប់ផ្តើម",
        done: "រួចរាល់",
        rateAsk: "អ្នកចូលចិត្ត Typer ទេ?",
        rateDetail: "បើ Typer ជួយឲ្យអ្នកវាយខ្មែរបានស្រួល សូមដាក់ផ្កាយឲ្យផង ដើម្បីឲ្យអ្នកផ្សេងស្គាល់វាដែរ។",
        rateYes: "ដាក់ផ្កាយ",
        rateNo: "ទេ អរគុណ")

    static let english = Copy(
        tagline: "Type Khmer the way you chat.",
        setup: "Setup",
        featuresTitle: "Features",
        steps: [
            ("Open Keyboards", "Settings › General › Keyboard › Keyboards"),
            ("Add Typer", "Tap Add New Keyboard and pick Typer (សរសេរ)"),
            ("Allow Full Access", "Optional: tap Typer (សរសេរ) and turn it on for haptics, key sounds and clipboard history"),
            ("Start typing", "Hold the globe key and choose Typer (សរសេរ)"),
        ],
        clipTitle: "Clipboard history",
        clipDetail: "Keeps what you copy. Turning it off clears it.",
        hapticTitle: "Haptic feedback",
        hapticLevels: ["Off", "Light", "Medium", "Firm", "Strong"],
        doubleSpaceTitle: "Double space to pick",
        doubleSpaceDetail: "Two spaces pick the first suggestion, and Typer learns it",
        numberRowTitle: "Number row",
        numberRowDetail: "Shows 1–0 above the letters",
        typingTitle: "English typing",
        typing: [
            ("Auto-Capitalization", "Capitals at the start of a sentence"),
            ("Auto-Correction", "Fixes misspelled words when you tap space"),
            ("Caps Lock", "Double-tap shift"),
            ("Predictive", "Shows English words as you type"),
            ("\".\" Shortcut", "Double-tap space for a period"),
        ],
        aboutTitle: "Your phone, your words",
        about: "Full Access is only for haptics, key clicks and clipboard history. Typer has no internet access, and nothing you type leaves your phone. The keyboard works fully without it.",
        madeBy: "Made by Sokchhunly Nel · Bayon Labs",
        openSettings: "Open Settings",
        tryTitle: "Try it",
        tryHere: "knhom tov sala rean",
        welcome: "Welcome",
        addKeyboard: "Add the keyboard",
        tryDetail: "Tap the box below and type knhom tov. If you don't see Typer, hold the globe key.",
        tour: [
            ("Type like you chat", "Type knhom tov in Latin letters, then tap the suggestion to get ខ្ញុំទៅ."),
            ("Double space to pick", "Tap space twice to pick the first suggestion. Typer remembers what you pick."),
            ("See every suggestion", "Tap the number to open the list, then pick the one you want."),
            ("Type Khmer letters directly", "Tap កខគ for the Khmer letter keyboard. Tap abc to come back."),
            ("Switch to English", "Tap the ខ key to type plain English. Tap it again to go back to Khmer."),
        ],
        next: "Next",
        start: "Start",
        done: "Done",
        rateAsk: "Enjoying Typer?",
        rateDetail: "If Typer makes Khmer easier to type, a quick rating helps others find it.",
        rateYes: "Rate Typer",
        rateNo: "No thanks")
}

struct SetupView: View {
    @State private var text = ""
    @FocusState private var typing: Bool
    @AppStorage("khmer", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var khmer = true  // shared: the keyboard's tips follow it
    /// Shared with the Keyboard (settings only, same key as TyperCore's ClipSettings); on unless turned off.
    @AppStorage("clipboardHistory", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var clipOn = true
    @AppStorage("haptic", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var haptic = 2  // 0 off ... 4 strong; the keyboard reads it
    @AppStorage("numberRow", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var numberRow = false
    @AppStorage("doubleSpacePick", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var doubleSpacePick = true
    // English typing switches, all on by default; the keyboard reads them as it appears
    @AppStorage("autoCap", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var autoCap = false
    @AppStorage("autoCorrect", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var autoCorrect = false
    @AppStorage("capsLock", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var capsLock = true
    @AppStorage("predictive", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var predictive = true
    @AppStorage("periodShortcut", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var period = true
    @State private var sheet: HomeSheet?
    @State private var rateAsk = false
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    /// Khmer stacks vowels and subscripts above and below the line, so wrapped Khmer needs more air.
    private var lineGap: CGFloat { khmer ? 7 : 2 }

    var body: some View {
        let copy = khmer ? Copy.khmer : Copy.english
        ScrollViewReader { scroller in
        ScrollView {
            VStack(spacing: 0) {
                hero(copy)
                VStack(alignment: .leading, spacing: 28) {
                    links(copy)
                    settings(copy)
                    typing(copy)
                    privacy(copy)
                    tryIt(copy).padding(.bottom, 24).id("try")  // the gap stays above the keyboard
                    credit(copy)
                }
                .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 40)
                .background(Color.page)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28))
                .offset(y: -24)  // the sheet slides up over the yellow
            }
        }
        .background(alignment: .top) {
            VStack(spacing: 0) { Color.yellow; Color.page }.ignoresSafeArea()  // yellow under the top bounce
        }
        .scrollDismissesKeyboard(.never)
        .contentShape(Rectangle())
        .onTapGesture { typing = false }  // tap outside the field closes the keyboard
        .onChange(of: typing) { _, on in
            guard on else { return }
            // wait for the keyboard to take its space, then lift the field above it
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                withAnimation { scroller.scrollTo("try", anchor: .bottom) }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 0).background(.ultraThinMaterial) }
        .tint(.ink)
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active, RatePrompt.shouldAsk(UserDefaults(suiteName: RatePrompt.group)) { rateAsk = true }
        }
        .alert(copy.rateAsk, isPresented: $rateAsk) {
            // either answer is final: never ask again
            Button(copy.rateNo, role: .cancel) { RatePrompt.markAsked(UserDefaults(suiteName: RatePrompt.group)) }
            Button(copy.rateYes) {
                RatePrompt.markAsked(UserDefaults(suiteName: RatePrompt.group))
                requestReview()
            }
        } message: { Text(copy.rateDetail) }
        }
    }

    private func hero(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("ស").font(.system(size: 40)).foregroundColor(.cream)
                    .frame(width: 64, height: 64)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.ink))  // on yellow: ink in both modes
                Spacer()
                LanguageSwitch(onYellow: true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("សរសេរ").font(.system(size: 52, weight: .bold))
                Text("Typer").font(.system(size: 22, weight: .semibold)).opacity(0.6)
            }
            Text(copy.tagline).font(.system(size: 19, weight: .medium))
        }
        .foregroundColor(.ink)
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 48)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.yellow)
    }

    /// Features and Setup, each on its own sheet: the home screen stays short.
    private func links(_ copy: Copy) -> some View {
        VStack(spacing: 0) {
            linkRow(copy.featuresTitle, icon: "sparkles") { sheet = .features }
            Divider().padding(.leading, 58)
            linkRow(copy.setup, icon: "keyboard") { sheet = .setup }
        }
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.card))
        .sheet(item: $sheet) { which in
            Group {
                switch which {
                case .features: FeatureCarousel(copy: copy, lineGap: lineGap) { sheet = nil }
                case .setup: ScrollView { SetupSteps(copy: copy, lineGap: lineGap).padding(.vertical, 24) }
                }
            }
            .padding(.top, 36)  // under the close button
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.page)
            .overlay(alignment: .topTrailing) {
                Button { sheet = nil } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundColor(.primary)
                        .frame(width: 32, height: 32).background(Circle().fill(Color.card))
                }
                .accessibilityLabel(khmer ? "បិទ" : "Close")
                .padding(16)
            }
            .presentationDragIndicator(.visible)
            .presentationDetents(which == .features ? [.height(610)] : [.large])  // the carousel needs about this much
        }
    }

    private func linkRow(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundColor(.ink)
                    .frame(width: 30, height: 30).background(RoundedRectangle(cornerRadius: 8).fill(Color.yellow))
                Text(title).font(.system(size: 17, weight: .semibold)).foregroundColor(.primary)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundColor(.muted)
            }
            .padding(.horizontal, 14).frame(height: 56).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Who made Typer, and how to reach them.
    private func credit(_ copy: Copy) -> some View {
        VStack(spacing: 4) {
            Text(copy.madeBy).font(.system(size: 13)).foregroundColor(.muted)
            Text(verbatim: "sokchhunlynel@gmail.com")  // plain text, no mailto: the link drew spam
                .font(.system(size: 13)).foregroundColor(.muted).textSelection(.enabled)
            Link("nelsokchhunly.vercel.app", destination: URL(string: "https://nelsokchhunly.vercel.app/")!)
                .font(.system(size: 13, weight: .semibold)).tint(.yellow)
            Link("bayonlabs.pages.dev/typer", destination: URL(string: "https://bayonlabs.pages.dev/typer/")!)
                .font(.system(size: 13, weight: .semibold)).tint(.yellow)
        }
        .frame(maxWidth: .infinity)
    }

    /// Clipboard history, double space, the number row and haptics, one card.
    private func settings(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $clipOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(copy.clipTitle).font(.system(size: 16, weight: .semibold))
                    Text(copy.clipDetail).font(.system(size: 14)).foregroundColor(.muted)
                }
            }
            Divider()
            Toggle(isOn: $doubleSpacePick) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(copy.doubleSpaceTitle).font(.system(size: 16, weight: .semibold))
                    Text(copy.doubleSpaceDetail).font(.system(size: 14)).foregroundColor(.muted)
                }
            }
            Divider()
            Toggle(isOn: $numberRow) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(copy.numberRowTitle).font(.system(size: 16, weight: .semibold))
                    Text(copy.numberRowDetail).font(.system(size: 14)).foregroundColor(.muted)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(copy.hapticTitle).font(.system(size: 16, weight: .semibold))
                    Spacer()
                    Text(copy.hapticLevels[min(max(haptic, 0), 4)]).font(.system(size: 15)).foregroundColor(.muted)
                }
                HStack(spacing: 12) {
                    Image(systemName: "iphone.slash").foregroundColor(.muted)
                    StepSlider(value: $haptic, steps: copy.hapticLevels.count)
                    Image(systemName: "iphone.radiowaves.left.and.right").foregroundColor(.muted)
                }
                .padding(.top, 6)
                .accessibilityElement()
                .accessibilityLabel(copy.hapticTitle)
                .accessibilityAdjustableAction { dir in
                    haptic = dir == .increment ? min(haptic + 1, 4) : max(haptic - 1, 0)
                }
                .accessibilityValue(copy.hapticLevels[min(max(haptic, 0), 4)])
                .onChange(of: haptic) { _, level in  // feel the level picked, as the keyboard will play it
                    guard level > 0 else { return }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: [0, 0.3, 0.5, 0.7, 0.9][min(level, 4)])
                }
            }
        }
        .tint(.yellow).padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.card))
    }

    /// The English typing switches, named as in iOS's own keyboard settings.
    private func typing(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(copy.typingTitle).font(.system(size: 17, weight: .semibold))
            ForEach(Array(zip(copy.typing.indices, [$autoCap, $autoCorrect, $capsLock, $predictive, $period])), id: \.0) { i, on in
                Divider()
                Toggle(isOn: on) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(copy.typing[i].title).font(.system(size: 16, weight: .semibold))
                        Text(copy.typing[i].detail).font(.system(size: 14)).foregroundColor(.muted)
                    }
                }
            }
        }
        .tint(.yellow).padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.card))
    }

    private func privacy(_ copy: Copy) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "lock.fill").font(.system(size: 20)).foregroundColor(.yellow).padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(copy.aboutTitle).font(.system(size: 17, weight: .semibold)).foregroundColor(.yellow)
                Text(copy.about).font(.system(size: 15)).foregroundColor(.cream.opacity(0.85)).lineSpacing(lineGap)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.darkCard))
    }


    private func tryIt(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(copy.tryTitle.uppercased()).font(.system(size: 13, weight: .semibold)).tracking(1.2)
                .foregroundColor(.muted)
            TextField(copy.tryHere, text: $text, axis: .vertical)
                .font(.system(size: 20))
                .lineLimit(2...5)
                .focused($typing)
                .tint(.yellow)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.card))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(typing ? Color.yellow : .clear, lineWidth: 2.5))
        }
    }
}

private struct LanguageSwitch: View {
    @AppStorage("khmer", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var khmer = true  // shared: the keyboard's tips follow it
    /// On the yellow hero the switch is ink; on the page it is yellow-on-card so it shows in dark mode.
    var onYellow = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach([(true, "ខ្មែរ"), (false, "EN")], id: \.0) { isKhmer, label in
                Text(label).font(.system(size: 15, weight: .semibold))
                    .foregroundColor(khmer == isKhmer ? (onYellow ? .yellow : .ink) : (onYellow ? .ink : .primary))
                    .padding(.horizontal, 14).frame(height: 34)
                    .background(Capsule().fill(khmer == isKhmer ? (onYellow ? Color.ink : Color.yellow) : .clear))
                    .contentShape(Capsule())
                    .onTapGesture { withAnimation(.snappy) { khmer = isKhmer } }
            }
        }
        .padding(3)
        .background(Capsule().stroke(onYellow ? Color.ink : Color.muted, lineWidth: 1.5))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(khmer ? "ភាសា ខ្មែរ" : "Language, English")
    }
}

private struct SettingsButton: View {
    let label: String

    var body: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        } label: {
            HStack {
                Text(label).font(.system(size: 18, weight: .bold))
                Image(systemName: "arrow.up.right").font(.system(size: 16, weight: .bold))
            }
            .foregroundColor(.ink)
            .frame(maxWidth: .infinity).frame(height: 56)
            .background(Capsule().fill(Color.yellow))
            .overlay(Capsule().stroke(Color.ink, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}

/// First launch shows the onboarding; after that the setup screen is home.
private struct RootView: View {
    @AppStorage("onboarded") private var onboarded = false

    var body: some View {
        if onboarded { SetupView() } else { OnboardingView(done: { onboarded = true }) }
    }
}

/// Eight pages: welcome, add the keyboard, five one-feature pages, try it. iOS can't tell if the keyboard is enabled, so nothing is detected.
private struct OnboardingView: View {
    let done: () -> Void
    @State private var page = 0
    @State private var text = ""
    @FocusState private var typing: Bool
    @AppStorage("khmer", store: UserDefaults(suiteName: "group.com.bayonlabs.typer")) private var khmer = true  // shared: the keyboard's tips follow it
    private var lineGap: CGFloat { khmer ? 7 : 2 }
    private var last: Int { tour.count + 2 }  // welcome, the tour, setup, then try
    private let tour = tourShots

    var body: some View {
        let copy = khmer ? Copy.khmer : Copy.english
        VStack(spacing: 0) {
            HStack { Spacer(); LanguageSwitch() }.padding(.horizontal, 20).padding(.top, 12)
            TabView(selection: $page) {
                welcome(copy).tag(0)
                ForEach(Array(tour.enumerated()), id: \.offset) { i, item in
                    FeaturePage(image: item.image, ring: item.ring, title: copy.tour[i].title, detail: copy.tour[i].detail,
                                lineGap: lineGap, typed: i == 0 ? "knhom tov" : nil)
                        .tag(i + 1)
                }
                addKeyboard(copy).tag(tour.count + 1)  // after the features: seen what it does, then set it up, then try it
                tryPage(copy).tag(last)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .onAppear {  // dots must show on both the light and the dark page
                UIPageControl.appearance().currentPageIndicatorTintColor = UIColor(Color.yellow)
                UIPageControl.appearance().pageIndicatorTintColor = UIColor(Color.muted).withAlphaComponent(0.4)
            }
            Button {
                if page < last { withAnimation { page += 1 } } else { done() }
            } label: {
                Text(page < last ? copy.next : copy.start).font(.system(size: 18, weight: .bold))
                    .foregroundColor(.ink)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .background(Capsule().fill(Color.yellow))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20).padding(.bottom, 24)
        }
        .background(Color.page.ignoresSafeArea())
        .tint(.ink)
    }

    private func welcome(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("ស").font(.system(size: 56)).foregroundColor(.cream)
                .frame(width: 88, height: 88)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.ink))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.muted.opacity(0.5), lineWidth: 1))  // the ink logo, outlined off the dark page
            Text(copy.welcome).font(.system(size: 17, weight: .semibold)).foregroundColor(.muted)
            Text("សរសេរ").font(.system(size: 52, weight: .bold))
            Text(copy.tagline).font(.system(size: 22, weight: .medium)).lineSpacing(lineGap)
            HStack(spacing: 8) {
                Text("knhom tov").font(.system(size: 17, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 10).frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.08)))
                Image(systemName: "arrow.right").font(.system(size: 13, weight: .bold)).foregroundColor(.muted)
                Text("ខ្ញុំទៅ").font(.system(size: 20, weight: .bold)).foregroundColor(.ink)
                    .padding(.horizontal, 10).frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.yellow))
            }
            Spacer(); Spacer()
        }
        .padding(.horizontal, 28).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func addKeyboard(_ copy: Copy) -> some View {
        ScrollView { SetupSteps(copy: copy, lineGap: lineGap).padding(.vertical, 16).padding(.bottom, 30) }
    }

    private func tryPage(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.tryTitle).font(.system(size: 28, weight: .bold))
            Text(copy.tryDetail).font(.system(size: 15)).foregroundColor(.muted).lineSpacing(lineGap)
            TextField(copy.tryHere, text: $text, axis: .vertical)
                .font(.system(size: 20)).lineLimit(2...5)
                .focused($typing)
                .tint(.yellow)  // the caret: the default ink one vanishes on the dark card
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.card))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(typing ? Color.yellow : .clear, lineWidth: 2.5))
            Spacer()
        }
        .padding(.horizontal, 20).padding(.top, 16)
        .background(Color.page.opacity(0.001))  // hit-testable, so a tap outside the field closes the keyboard
        .onTapGesture { typing = false }
    }
}

/// One feature: title, a line or two, and the keyboard screenshot as a card with a pulsing ring on what to look at.
private struct ShotBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>?
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

private struct FeaturePage: View {
    let image: String
    let ring: CGRect
    let title: String
    let detail: String
    let lineGap: CGFloat
    var typed: String? = nil
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.system(size: 28, weight: .bold))
            Text(detail).font(.system(size: 17)).foregroundColor(.muted).lineSpacing(lineGap)
            VStack(spacing: 0) {
                if let typed {  // the field above the keyboard: what was typed, marked as it is while composing
                    HStack(spacing: 1) {
                        Text(typed).font(.system(size: 17)).foregroundColor(.white).underline()
                        Rectangle().fill(Color.yellow).frame(width: 2, height: 22)
                        Spacer()
                    }
                    .padding(.horizontal, 14).frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(white: 0.24)))
                    .padding([.horizontal, .top], 10)
                }
                Image(image).resizable().aspectRatio(1179.0 / 770.0, contentMode: .fit)
                    .anchorPreference(key: ShotBounds.self, value: .bounds) { $0 }
                    .padding(.vertical, 6)
            }
            // the keyboard's own grey round the shot: the rounded corners cut that, never the edge keys
            .background(Color(red: 0x33 / 255, green: 0x33 / 255, blue: 0x31 / 255))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.muted.opacity(0.4), lineWidth: 1))
            .shadow(color: .black.opacity(0.25), radius: 14, y: 6)
            .overlayPreferenceValue(ShotBounds.self) { anchor in  // after the clip, so the pulsing ring is never cut
                GeometryReader { g in if let anchor { ringView(g[anchor]) } }
            }
            .padding(.top, 10)
            Spacer()
        }
        .padding(.horizontal, 20).padding(.top, 16).frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
    }

    private func ringView(_ shot: CGRect) -> some View {
        let r = CGRect(x: shot.minX + ring.minX * shot.width, y: shot.minY + ring.minY * shot.height,
                       width: ring.width * shot.width, height: ring.height * shot.height).insetBy(dx: -4, dy: -4)
        return RoundedRectangle(cornerRadius: 10, style: .continuous)
            .stroke(Color.yellow, lineWidth: 3)
            .shadow(color: Color.yellow.opacity(0.8), radius: 6)
            .frame(width: r.width, height: r.height)
            .scaleEffect(pulse ? 1.05 : 1).opacity(pulse ? 0.65 : 1)
            .position(x: r.midX, y: r.midY)
            .accessibilityHidden(true)
    }
}

/// Keyboard screenshot and the ring around what to look at (x, y, w, h as fractions of the image), per feature.
private let tourShots: [(image: String, ring: CGRect)] = [
    ("onboard-type", CGRect(x: 0.015, y: 0.045, width: 0.675, height: 0.14)),
    ("onboard-type", CGRect(x: 0.356, y: 0.814, width: 0.439, height: 0.166)),  // the space bar
    ("onboard-suggestions", CGRect(x: 0.705, y: 0.045, width: 0.132, height: 0.14)),
    ("onboard-layout", CGRect(x: 0.852, y: 0.045, width: 0.132, height: 0.14)),
    ("onboard-english", CGRect(x: 0.249, y: 0.814, width: 0.091, height: 0.166)),
]

private enum HomeSheet: Identifiable {
    case features, setup
    var id: Self { self }
}

/// The onboarding's feature pages as a swipeable carousel, with Next (Done on the last): the home screen's Features.
private struct FeatureCarousel: View {
    let copy: Copy
    let lineGap: CGFloat
    let close: () -> Void
    @State private var page = 0

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(Array(tourShots.enumerated()), id: \.offset) { i, item in
                    FeaturePage(image: item.image, ring: item.ring, title: copy.tour[i].title, detail: copy.tour[i].detail,
                                lineGap: lineGap, typed: i == 0 ? "knhom tov" : nil)
                        .padding(.bottom, 36)  // room for the page dots
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            Button {
                if page < tourShots.count - 1 { withAnimation { page += 1 } } else { close() }
            } label: {
                Text(page < tourShots.count - 1 ? copy.next : copy.done).font(.system(size: 18, weight: .bold))
                    .foregroundColor(.ink)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .background(Capsule().fill(Color.yellow))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20).padding(.bottom, 12)
        }
        .onAppear {  // dots must show on both the light and the dark page
            UIPageControl.appearance().currentPageIndicatorTintColor = UIColor(Color.yellow)
            UIPageControl.appearance().pageIndicatorTintColor = UIColor(Color.muted).withAlphaComponent(0.4)
        }
    }
}

/// How to add the keyboard, and the button to Settings: onboarding's setup page and the home screen's Setup.
private struct SetupSteps: View {
    let copy: Copy
    let lineGap: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.addKeyboard).font(.system(size: 28, weight: .bold)).padding(.bottom, 4)
            ForEach(Array(copy.steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .top, spacing: 14) {
                    Text("\(i + 1)").font(.system(size: 17, weight: .bold)).foregroundColor(.ink)
                        .frame(width: 34, height: 34).background(Circle().fill(Color.yellow))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(step.title).font(.system(size: 17, weight: .semibold))
                        Text(step.detail).font(.system(size: 15)).foregroundColor(.muted).lineSpacing(lineGap)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.card))
            }
            SettingsButton(label: copy.openSettings).padding(.top, 6)
        }
        .padding(.horizontal, 20)
    }
}

/// A slider that rests only on its ticks: the knob follows the finger, then settles on the nearest tick.
private struct StepSlider: View {
    @Binding var value: Int
    let steps: Int
    @State private var drag: CGFloat?  // the knob's x while dragging

    var body: some View {
        GeometryReader { g in
            let knob: CGFloat = 26
            let span = g.size.width - knob
            let x = drag ?? CGFloat(value) / CGFloat(steps - 1) * span
            ZStack(alignment: .leading) {
                Capsule().fill(Color.muted.opacity(0.3)).frame(height: 4).padding(.horizontal, knob / 2)
                Capsule().fill(Color.yellow).frame(width: x, height: 4).padding(.leading, knob / 2)
                ForEach(0..<steps, id: \.self) { i in
                    Circle().fill(CGFloat(i) / CGFloat(steps - 1) * span <= x + 0.5 ? Color.yellow : Color.muted.opacity(0.5))
                        .frame(width: 8, height: 8)
                        .offset(x: CGFloat(i) / CGFloat(steps - 1) * span + knob / 2 - 4)
                }
                Circle().fill(.white).frame(width: knob, height: knob).shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                    .offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { d in
                    let nx = min(max(d.location.x - knob / 2, 0), span)
                    drag = nx
                    let step = Int((nx / span * CGFloat(steps - 1)).rounded())
                    if step != value { value = step }  // pick (and feel) each tick as it is passed
                }
                .onEnded { _ in withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { drag = nil } })
        }
        .frame(height: 30)
    }
}
