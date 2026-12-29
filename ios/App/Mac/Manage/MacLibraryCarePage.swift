import DeadwaxCore
import SwiftUI

/// Library care on the Mac (the redesign, slice R13 - LibraryCare.dc.html; notes/ios.md "The redesign, slice R13: Library
/// care and the Event log"): the sidebar's Library care, drawn as the Mac's own page - its toolbar, its boxes and its
/// status bar - over the very model the phone's page is drawn from (CareRunModel, every decision Core's CareRuns).
///
/// - The toolbar: Rescan the library, then a Get for each kind with how many albums it would take ("Get CD art · 37") -
///   the one running lit, saying where it is ("Getting covers · 4 of 14") - and, while a run goes, Stop after this album
///   at its end. Narrower, the three Gets fold into one pop-up (the lit one stays); narrower still, everything is one
///   pop-up, Library care ▾ - reachable at the smallest window and beside the side panel.
/// - The boxes, two columns where there is room, one under another where there isn't: Rescan (why, and the scan's facts
///   in the readout face, moving on); Covers, CD art and lyrics (Narrow to, what the runs act on, and a row for each -
///   its meter and the album out while it runs, with Stop after this album; else what Get would take, with Get), one
///   album at a time and what quitting does; and with logins on, In nobody's library (Album and Artist, the folder as
///   its help, Show all) and Flagged downloads (who asked, where it already was, Add for them and Dismiss) - the phone's
///   pushed page, here in its boxes.
/// - The status bar: the album folders the runs act on and what each kind would take - the counts the Gets carry - and
///   the run under way.
/// - (F3a - notes/ios.md "Fake FLACs in the apps' Library care (F3a)") The fake FLAC check, Look after the library's on a
///   server that has it: a fourth row in the runs' box (its heading `runsTitle(bulk:audio:)`), the names' column 76 for
///   its name; its button last in the toolbar (hidden while a Get runs), lit while it runs; in the status bar "212 to
///   check" while no Get runs and nothing is typed in Narrow to, "Run: 4 of 14" while it runs; under the runs then, what
///   ⌘Q does. What its last run found is a Fake FLACs box under the runs, each row opening Edit album on its folder,
///   pushed over this page.
///
/// Every gate is the phone's: Rescan with Look after the library, the runs with Edit albums, the collection with logins on
/// as well; nothing pressed out of reach or before a read to trust; Stop lands after the album under way, never before
/// (CareRuns' `next`). The runs outlive the page. Rows are View > Row Size's height at least; a row's buttons are its
/// VoiceOver actions; nothing opens on a double-click and nothing is offered on a right-click (the page has no •••).
struct MacLibraryCarePage: View {
    @Environment(CareRunModel.self) private var care
    @Environment(ServerModel.self) private var server
    @Environment(Reachability.self) private var reachability
    @Environment(AppNavigation.self) private var navigation
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var held = HeldModel()
    @State private var visible = false

    var body: some View {
        let parts = care.parts
        // (R13's review) the scan narrowed once a render, each kind's targets and Start from it - for the status bar,
        // the toolbar's three ways and the rows alike
        let snapshot = LibraryCare.Snapshot(care.runs, care.scan.albums, allowed: parts.bulk, online: reachability.online,
                                            checkAllowed: parts.audio, cannot: care.cannotCheck)
        MacPage {
            if parts.shown {
                MacCareTools(online: reachability.online, snapshot: snapshot)
            }
        } content: {
            if !parts.shown {
                MacCareNote(words: EditWords.noPermission)
            } else if !reachability.online && !care.scan.loaded && held.answer == nil {
                MacCareNote(words: EditWords.needsDeadwax)
            } else {
                page(parts, snapshot: snapshot)
            }
        }
        .macStatus(status(snapshot))
        // (F4c) a found row's Find Another Copy opens its sources on a page over this one
        .modifier(FindAnotherHost())
        .onAppear {
            care.shows()
            visible = true
        }
        .onDisappear {
            care.hides()
            visible = false
        }
        // a part given while the page is up: read now
        .onChange(of: parts.shown) { _, shown in
            if shown { care.shows() }
        }
        // signed in again over the app: what failed under it is read again
        .onChange(of: server.signInOver == nil) { _, clear in
            if clear { care.sessionBack() }
            guard clear, visible, care.heldShown else { return }
            Task { await held.read() }
        }
        .task(id: care.heldShown) {
            held.attach(server: server, navigation: navigation, reachability: reachability)
            guard care.heldShown else { return }
            await held.read()
        }
        .onChange(of: reachability.online) { _, now in
            if !now {
                held.outOfReach()
            } else if visible, care.heldShown {
                Task { await held.read() }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, visible, care.heldShown else { return }
            Task { await held.read() }
        }
    }

    /// The status bar's facts (LibraryCare.status): the folders, each kind's count, the run under way.
    private func status(_ snapshot: LibraryCare.Snapshot) -> MacStatusItems.Items {
        guard care.parts.shown else { return MacStatusItems.Items(leading: []) }
        // (F3a) the check's count only where it can check (none to say on a server that can't)
        let said = LibraryCare.status(folders: snapshot.all, inScope: snapshot.inScope, typed: care.runs.narrow,
                                      loaded: care.scan.loaded, counts: snapshot.counts, under: care.runs.under,
                                      check: (shown: care.checkShown && !care.cannotCheck, count: snapshot.checkTargets?.count),
                                      checkRun: care.runs.checking?.run)
        // (care-fixes) the bar's facts go whole, the last first, when they don't fit - the folders' count and the run never
        return MacStatusItems.Items(leading: said.leading, trailing: said.trailing, steps: LibraryCare.statusSteps(said.leading))
    }

    // MARK: the page

    @ViewBuilder private func page(_ parts: Managing.CareParts, snapshot: LibraryCare.Snapshot) -> some View {
        let online = reachability.online
        GeometryReader { (room: GeometryProxy) in
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: MacCareLook.boxGap) {
                    ladder(online: online)
                    // two columns only where every row fits its column (MacCareLook.twoColumns), else one
                    if room.size.width >= MacCareLook.twoColumns && care.heldShown {
                        HStack(alignment: .top, spacing: MacCareLook.columnGap) {
                            left(parts, online: online, snapshot: snapshot)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            right(online: online)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else {
                        left(parts, online: online, snapshot: snapshot)
                        if care.heldShown {
                            right(online: online)
                        }
                    }
                }
                // .page.pad, padding-top 26px: room above the first box's legend
                .padding(EdgeInsets(top: MacCareLook.pageTop, leading: MacCareLook.pageSide,
                                    bottom: MacCareLook.pageSide, trailing: MacCareLook.pageSide))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .transaction { (transaction: inout Transaction) -> Void in
            if reduceMotion { transaction.animation = nil }
        }
        .editOutOfReach(!online && care.scan.loaded)
    }

    /// The web's ladder over the boxes: LIBRARY_PATH's problem, Reading the library, a first read failed.
    @ViewBuilder private func ladder(online: Bool) -> some View {
        switch care.state {
        case .problem(let problem):
            Text(problem)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.amberText)
                .fixedSize(horizontal: false, vertical: true)
        case .reading:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text(LibraryCare.reading)
                    .foregroundStyle(DWPalette.t2)
            }
            .font(Typeface.Mac.text(.base))
            .accessibilityElement(children: .combine)
        case .failed:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                ErrorNote(text: care.failure ?? LibraryCare.readFailed)
                    .font(Typeface.Mac.text(.base))
                Button(LibraryCare.tryAgain.titled) {
                    care.retry()
                }
                .buttonStyle(DWButtonStyle(size: .small))
                .disabled(care.scan.reading || care.runs.rescanning || !online)
            }
        case .list:
            EmptyView()
        }
    }

    /// Rescan, and the runs - while the library is read to show.
    @ViewBuilder private func left(_ parts: Managing.CareParts, online: Bool,
                                   snapshot: LibraryCare.Snapshot) -> some View {
        if care.state == .list {
            VStack(alignment: .leading, spacing: MacCareLook.boxGap) {
                if parts.rescan {
                    MacRescanBox(online: online)
                }
                if parts.bulk || care.checkShown {
                    MacRunsBox(online: online, rescanShown: parts.rescan, bulk: parts.bulk, snapshot: snapshot)
                }
                // (F3a) what the last check found, under the runs
                if care.checkShown, let found = care.runs.checkFound, AudioCheck.listed(found) > 0 {
                    MacFoundBox(found: found)
                }
            }
        }
    }

    /// The collection: In nobody's library and Flagged downloads.
    private func right(online: Bool) -> some View {
        MacHeldBoxes(model: held, online: online)
    }
}

// MARK: the toolbar

/// Library care's toolbar (LibraryCare.dc.html's `.bar`): Rescan the library, the groove, the three Gets (the running
/// one lit), Stop after this album at its end while a run goes - folded as the window narrows. (F3a) The fake FLAC
/// check's button after the Gets, lit in the Gets' pop-up's place while it runs, short at the next fold, in the last
/// pop-up; hidden while a Get runs (it couldn't start), in L1 too (the fix round, bending ruling 6: no mid-run jump).
private struct MacCareTools: View {
    let online: Bool
    let snapshot: LibraryCare.Snapshot

    @Environment(CareRunModel.self) private var care

    var body: some View {
        let parts = care.parts
        let check = care.checkShown
        ViewThatFits(in: .horizontal) {
            // the drawing's: every button
            HStack(spacing: 6) {
                if parts.rescan { rescan }
                if parts.rescan && (parts.bulk || check) { MacGroove() }
                if parts.bulk {
                    ForEach(BulkTargets.kinds, id: \.self) { (kind: BulkTargets.Kind) in
                        get(kind)
                    }
                }
                if check && care.runs.under == nil { checkButton(short: false) }
                Spacer(minLength: 8)
                stop
            }
            // narrower: the Gets in one pop-up, the lit one beside it
            folded(short: false)
            // (F3a) narrower again, while the check runs: its lit words short
            folded(short: true)
            // narrowest: everything the page does, in one pop-up
            HStack(spacing: 6) {
                DWPopUp(words: LibraryCare.menuLabel.titled) {
                    if parts.rescan {
                        Button((care.runs.rescanning ? LibraryCare.rescanning : LibraryCare.rescanLibrary).titled) {
                            care.rescan()
                        }
                        .disabled(!care.rescanOpen(online: online))
                    }
                    if parts.bulk {
                        Divider()
                        ForEach(BulkTargets.kinds, id: \.self) { (kind: BulkTargets.Kind) in
                            getItem(kind)
                        }
                        if let under = care.runs.under {
                            Divider()
                            Button(LibraryCare.toolbarStop(under.run, stopping: care.runs.stopping(under.kind)).titled) {
                                care.stop(under.kind)
                            }
                            .disabled(care.runs.stopping(under.kind))
                        }
                    }
                    if check && !care.cannotCheck {
                        Divider()
                        Button(Self.checkWords(snapshot.checkTargets).titled) {
                            care.startCheck()
                        }
                        .disabled(!snapshot.checkOpen)
                        if let stop = Self.checkStop(care.runs) {
                            Button(stop.titled) {
                                care.stopCheck()
                            }
                            .disabled(care.runs.checkStopping)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    /// The bar folded: Rescan, the Gets in one pop-up - the lit one in its place while a Get runs, nothing while the
    /// check runs - and the check's button, unless a Get runs (lit while it runs, its words short when `short`).
    private func folded(short: Bool) -> some View {
        let parts = care.parts
        let check = care.checkShown
        return HStack(spacing: 6) {
            if parts.rescan { rescan }
            if parts.rescan && (parts.bulk || check) { MacGroove() }
            if parts.bulk {
                if let under = care.runs.under {
                    lit(under.kind, under.run)
                } else if care.runs.checking == nil {
                    DWPopUp(words: LibraryCare.getMenu.titled) {
                        ForEach(BulkTargets.kinds, id: \.self) { (kind: BulkTargets.Kind) in
                            getItem(kind)
                        }
                    }
                }
            }
            if check && care.runs.under == nil { checkButton(short: short) }
            Spacer(minLength: 8)
            stop
        }
    }

    private var rescan: some View {
        Button((care.runs.rescanning ? LibraryCare.rescanning : LibraryCare.rescanLibrary).titled) {
            care.rescan()
        }
        .buttonStyle(DWButtonStyle())
        .disabled(!care.rescanOpen(online: online))
        .help(LibraryCare.rescanWords)
    }

    /// A kind's Get - lit while its run goes, else Get with how many it would take (none to take, dimmed).
    @ViewBuilder private func get(_ kind: BulkTargets.Kind) -> some View {
        if let under = care.runs.under, under.kind == kind {
            lit(kind, under.run)
        } else {
            let targets = snapshot.targets(kind)
            Button(Self.getWords(kind, targets: targets).titled) {
                care.start(kind)
            }
            .buttonStyle(DWButtonStyle())
            .disabled(targets?.isEmpty != false || !snapshot.startOpen(kind))
            .help(Self.getHelp(kind, care: care, targets: targets))
        }
    }

    /// The running kind's button, lit (`.btn.on`), saying where the run is - it presses nothing: Stop ends the run.
    private func lit(_ kind: BulkTargets.Kind, _ run: BulkTargets.Run) -> some View {
        Button(LibraryCare.getting(kind, run).titled) {}
            .buttonStyle(DWButtonStyle(kind: .on))
            .allowsHitTesting(false)
            .accessibilityRemoveTraits(.isButton)
    }

    /// A kind's Get in a pop-up.
    private func getItem(_ kind: BulkTargets.Kind) -> some View {
        let targets = snapshot.targets(kind)
        return Button(Self.getWords(kind, targets: targets).titled) {
            care.start(kind)
        }
        .disabled(targets?.isEmpty != false || !snapshot.startOpen(kind))
    }

    /// Stop after this album, while a run goes: the album under way finishes first (Stopping after 4 of 14, once pressed).
    @ViewBuilder private var stop: some View {
        if let under = care.runs.under {
            Button(LibraryCare.toolbarStop(under.run, stopping: care.runs.stopping(under.kind)).titled) {
                care.stop(under.kind)
            }
            .buttonStyle(DWButtonStyle())
            .disabled(care.runs.stopping(under.kind))
            .help(LibraryCare.stopLabel(under.run, stopping: care.runs.stopping(under.kind)))
        } else if let stop = Self.checkStop(care.runs) {
            Button(stop.titled) {
                care.stopCheck()
            }
            .buttonStyle(DWButtonStyle())
            .disabled(care.runs.checkStopping)
            .help(care.runs.checkStopLabel ?? stop)
        }
    }

    /// (F3a) The check's button: lit while it runs (it presses nothing: Stop ends the run - VoiceOver hears the whole
    /// words when they are short), else Check for Fake FLACs with how many it would take (none to take, or while it may
    /// not start, dimmed) - none on a server that can check nothing.
    @ViewBuilder private func checkButton(short: Bool) -> some View {
        if let checking = care.runs.checking {
            Button((short ? AudioCheck.checkingShort(checking.run) : AudioCheck.checking(checking.run)).titled) {}
                .buttonStyle(DWButtonStyle(kind: .on))
                .allowsHitTesting(false)
                .accessibilityRemoveTraits(.isButton)
                .accessibilityLabel(AudioCheck.checking(checking.run))
        } else if !care.cannotCheck {
            let targets = snapshot.checkTargets
            Button(Self.checkWords(targets).titled) {
                care.startCheck()
            }
            .buttonStyle(DWButtonStyle())
            .disabled(!snapshot.checkOpen)
            .help(checkHelp(targets))
        }
    }

    /// What Check will do - or why it can't, while a Get runs.
    private func checkHelp(_ targets: [ScanAlbum]?) -> String {
        if let other = care.runs.under?.kind { return LibraryCare.waiting(for: other) }
        return care.checkNote(targets: targets, withFlacs: snapshot.withFlacs)
    }

    /// Check with its count - "Check for fake FLACs · 212" - or its name alone while there is none to say.
    static func checkWords(_ targets: [ScanAlbum]?) -> String {
        guard let targets, !targets.isEmpty else { return AudioCheck.label }
        return AudioCheck.startLabel(count: targets.count)
    }

    /// (F3a) The check's Stop in the toolbar's words for its counts - nil while it isn't running.
    @MainActor static func checkStop(_ runs: CareRuns) -> String? {
        guard let now = runs.checking else { return nil }
        return LibraryCare.toolbarStop(BulkTargets.Run(total: now.run.total, done: now.run.done), stopping: runs.checkStopping)
    }

    /// Get with its count - "Get CD art · 37" - or its name alone while there is none to say.
    static func getWords(_ kind: BulkTargets.Kind, targets: [ScanAlbum]?) -> String {
        guard let targets, !targets.isEmpty else { return LibraryCare.label(kind) }
        return LibraryCare.startLabel(kind, count: targets.count)
    }

    /// What a Get will do - or why it can't, while another run goes.
    @MainActor static func getHelp(_ kind: BulkTargets.Kind, care: CareRunModel, targets: [ScanAlbum]?) -> String {
        if let other = care.runs.under?.kind, other != kind { return LibraryCare.waiting(for: other) }
        return LibraryCare.note(kind, targets: targets, typed: care.runs.narrow)
    }
}

// MARK: Rescan

/// Rescan's box (`.group.onbg`): why it is there, the scan's facts as `.kv` - Last read, in the readout face, its age
/// moving on - and a read again that failed, with Try again.
private struct MacRescanBox: View {
    let online: Bool

    @Environment(CareRunModel.self) private var care

    var body: some View {
        MacGroupBox(legend: LibraryCare.rescanTitle, ground: DWPalette.bg) {
            VStack(alignment: .leading, spacing: 8) {
                Text(LibraryCare.rescanWords)
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(LibraryCare.lastRead)
                        .font(Typeface.Mac.text(.small))
                        .foregroundStyle(DWPalette.t2)
                    Spacer(minLength: 8)
                    TimelineView(.periodic(from: .now, by: 30)) { (context: TimelineViewDefaultContext) in
                        Text(care.facts(now: context.date.timeIntervalSince1970 * 1000))
                            .font(Typeface.Mac.mono(.label))
                            .foregroundStyle(DWPalette.head)
                            .multilineTextAlignment(.trailing)
                    }
                }
                .accessibilityElement(children: .combine)
                MacRereadFailure(online: online)
            }
        }
    }
}

/// A rescan that may have finished; and a read again that failed over the scan on screen, with Try again.
private struct MacRereadFailure: View {
    let online: Bool

    @Environment(CareRunModel.self) private var care

    var body: some View {
        if care.runs.rescanMaybe {
            MayHaveFinished(reading: care.scan.reading).font(Typeface.Mac.text(.small))
        }
        if let failure = care.failure, care.scan.loaded {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(failure)
                    .foregroundStyle(DWPalette.redChipText)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(LibraryCare.tryAgain.titled) {
                    care.retry()
                }
                .buttonStyle(DWButtonStyle(size: .small))
                .disabled(care.scan.reading || care.runs.rescanning || !online)
            }
            .font(Typeface.Mac.text(.small))
        }
    }
}

// MARK: the runs

/// Covers, CD art and lyrics' box: Narrow to and what the runs act on, a row for each kind, and under them one album at
/// a time - with, while a run goes, what quitting does.
private struct MacRunsBox: View {
    let online: Bool
    let rescanShown: Bool
    /// The Gets' rows (Edit albums); the check's is drawn by its own part (CareRunModel.checkShown).
    let bulk: Bool
    let snapshot: LibraryCare.Snapshot

    @Environment(CareRunModel.self) private var care

    var body: some View {
        MacGroupBox(legend: LibraryCare.runsTitle(bulk: bulk, audio: care.checkShown), ground: DWPalette.bg) {
            VStack(alignment: .leading, spacing: 10) {
                DWFieldRow(label: LibraryCare.narrowTo) {
                    // (U6a) the page's Find: ⌘F's here, its words selected - with no list under it, Return and ↓ leave
                    // the cursor where it is
                    DWField(prompt: LibraryCare.narrowPrompt, text: Binding(
                        get: { care.narrow },
                        set: { (typed: String) -> Void in care.narrow = typed }
                    ), spoken: LibraryCare.narrowTo, find: FindHooks { false })
                    .frame(maxWidth: MacCareLook.narrowWidth)
                }
                Text(LibraryCare.scopeNote(real: care.runs.real, inScope: snapshot.inScope, all: snapshot.all,
                                           typed: care.runs.narrow))
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.t2)
                    .fixedSize(horizontal: false, vertical: true)
                if !rescanShown {
                    MacRereadFailure(online: online)
                }
                if bulk {
                    ForEach(BulkTargets.kinds, id: \.self) { (kind: BulkTargets.Kind) in
                        MacKindRow(kind: kind, online: online, snapshot: snapshot)
                    }
                }
                if care.checkShown {
                    MacCheckRow(online: online, snapshot: snapshot)
                }
                Text(LibraryCare.runsNote)
                    .font(Typeface.Mac.text(.label))
                    .foregroundStyle(DWPalette.t3)
                    .fixedSize(horizontal: false, vertical: true)
                // (the Mac app, slice 7) what ⌘Q does to a run - nothing keeps it going past a quit
                if let quit = quitNote {
                    Text(quit)
                        .font(Typeface.Mac.text(.label))
                        .foregroundStyle(DWPalette.t3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// What ⌘Q does to the run under way: a Get's, or the check's (ruling B) - none on the phone, none with no run.
    private var quitNote: String? {
        if let under = care.runs.under { return LibraryCare.quitNote(Platform.device, kind: under.kind) }
        return care.runs.checking == nil ? nil : LibraryCare.quitNote(Platform.device, label: AudioCheck.label)
    }
}

/// A kind's row (LibraryCare.dc.html's `.f` in the runs' box): its name, 60 wide; while it runs its meter with the count
/// beside it and the album out under it, and Stop after this album; else what Get would take and Get with its count.
/// Under it its last run's result, or that one run goes at a time. One VoiceOver element: its name and line, its button
/// its action in the whole words.
private struct MacKindRow: View {
    let kind: BulkTargets.Kind
    let online: Bool
    let snapshot: LibraryCare.Snapshot

    @Environment(CareRunModel.self) private var care

    var body: some View {
        let runs = care.runs
        let targets = snapshot.targets(kind)
        let under = runs.under?.kind == kind ? runs.under : nil
        let line = under.map(LibraryCare.runLine) ?? LibraryCare.rowLine(kind, count: targets?.count)
        let result = runs.result(kind)
        let behindCheck: String? = runs.checking != nil && targets?.isEmpty == false
            ? LibraryCare.waiting(behind: AudioCheck.title) : nil
        let waiting: String? = runs.under.map { (other: CareRuns.Under) -> String? in
            other.kind != kind && targets?.isEmpty == false ? LibraryCare.waiting(for: other.kind) : nil
        } ?? behindCheck
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 10) {
                Text(LibraryCare.heading(kind))
                    .font(Typeface.Mac.text(.base).weight(.semibold))
                    .foregroundStyle(DWPalette.text)
                    .frame(width: MacCareLook.nameWidth, alignment: .leading)
                standing(under: under, line: line)
                button(under: under, targets: targets)
            }
            if let waiting {
                Text(waiting)
                    .font(Typeface.Mac.text(.label))
                    .foregroundStyle(DWPalette.t3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !result.isEmpty {
                Text(result)
                    .font(Typeface.Mac.text(.small).weight(.semibold))
                    .foregroundStyle(DWPalette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([LibraryCare.spokenRow(kind, line: line), waiting, result.isEmpty ? nil : result]
            .compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint(LibraryCare.note(kind, targets: targets, typed: runs.narrow))
        .accessibilityActions {
            if let stop = runs.stopLabel(kind) {
                if !runs.stopping(kind) {
                    Button(stop) { care.stop(kind) }
                }
            } else if let targets, !targets.isEmpty, snapshot.startOpen(kind) {
                Button(LibraryCare.startLabel(kind, count: targets.count)) { care.start(kind) }
            }
        }
    }

    @ViewBuilder private func standing(under: CareRuns.Under?, line: String) -> some View {
        if let under {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    DWMeter(fraction: LibraryCare.runFraction(under.run))
                        .centredOnWords(CGFloat(Typeface.Mac.Size.label.rawValue))
                    Text(LibraryCare.runCount(under.run))
                        .font(Typeface.Mac.mono(.label))
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize()
                }
                if let album = LibraryCare.runAlbum(under) {
                    // (R13's review) cut to the row: the whole name its help
                    Text(album)
                        .font(Typeface.Mac.text(.label))
                        .foregroundStyle(DWPalette.t2)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(album)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text(line)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.t2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func button(under: CareRuns.Under?, targets: [ScanAlbum]?) -> some View {
        let runs = care.runs
        if let under {
            Button(LibraryCare.toolbarStop(under.run, stopping: runs.stopping(kind)).titled) {
                care.stop(kind)
            }
            .buttonStyle(DWButtonStyle(size: .small))
            .disabled(runs.stopping(kind))
        } else if let targets, !targets.isEmpty {
            Button(LibraryCare.startLabel(kind, count: targets.count).titled) {
                care.start(kind)
            }
            .buttonStyle(DWButtonStyle(size: .small))
            .disabled(!snapshot.startOpen(kind))
        }
    }
}

// MARK: the fake FLAC check (F3a)

/// The check's row, drawn as a kind's: its name in the same column; while it runs its meter with the count beside it and
/// the album out under it, and Stop after this album; else how many albums Check would take, and Check for Fake FLACs
/// with its count - none on a server that can check nothing, its line the first sentence of why and the rest a note
/// under it. Under it that one run goes at a time, and its last run's result. One VoiceOver element: its name and line,
/// its button its action in the whole words, what Check will do its hint.
private struct MacCheckRow: View {
    let online: Bool
    let snapshot: LibraryCare.Snapshot

    @Environment(CareRunModel.self) private var care

    var body: some View {
        let runs = care.runs
        let targets = snapshot.checkTargets
        let checking = runs.checking
        let line: String = checking.map { (now: CareRuns.Checking) -> String in
            LibraryCare.runLine(done: now.run.done, total: now.run.total, out: now.out)
        } ?? care.checkLine(targets: targets, withFlacs: snapshot.withFlacs)
        let result: String = runs.checkResult
        let waiting: String? = runs.under.map { (other: CareRuns.Under) -> String? in
            targets?.isEmpty == false ? LibraryCare.waiting(for: other.kind) : nil
        } ?? nil
        let note: String? = care.cannotNote
        // why it can't check, then why it waits: each in the third colour under the row
        let under: [String] = [note, waiting].compactMap { $0 }
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 10) {
                Text(AudioCheck.title.titled)
                    .font(Typeface.Mac.text(.base).weight(.semibold))
                    .foregroundStyle(DWPalette.text)
                    .frame(width: MacCareLook.nameWidth, alignment: .leading)
                standing(checking: checking, line: line)
                button(checking: checking, targets: targets)
            }
            ForEach(under, id: \.self) { (words: String) in
                Text(words)
                    .font(Typeface.Mac.text(.label))
                    .foregroundStyle(DWPalette.t3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !result.isEmpty {
                Text(result)
                    .font(Typeface.Mac.text(.small).weight(.semibold))
                    .foregroundStyle(DWPalette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(["\(AudioCheck.title), \(line)", note, waiting, result.isEmpty ? nil : result]
            .compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint(care.checkNote(targets: targets, withFlacs: snapshot.withFlacs))
        .accessibilityActions {
            if let stop = runs.checkStopLabel {
                if !runs.checkStopping {
                    Button(stop) { care.stopCheck() }
                }
            } else if let targets, !targets.isEmpty, snapshot.checkOpen {
                Button(AudioCheck.startLabel(count: targets.count)) { care.startCheck() }
            }
        }
    }

    @ViewBuilder private func standing(checking: CareRuns.Checking?, line: String) -> some View {
        if let checking {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    DWMeter(fraction: LibraryCare.runFraction(done: checking.run.done, total: checking.run.total))
                        .centredOnWords(CGFloat(Typeface.Mac.Size.label.rawValue))
                    Text(LibraryCare.runCount(done: checking.run.done, total: checking.run.total))
                        .font(Typeface.Mac.mono(.label))
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize()
                }
                if let album = LibraryCare.runAlbum(checking.out) {
                    Text(album)
                        .font(Typeface.Mac.text(.label))
                        .foregroundStyle(DWPalette.t2)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(album)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text(line)
                .font(Typeface.Mac.text(.base))
                .foregroundStyle(DWPalette.t2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func button(checking: CareRuns.Checking?, targets: [ScanAlbum]?) -> some View {
        let runs = care.runs
        if checking != nil, let stop = MacCareTools.checkStop(runs) {
            Button(stop.titled) {
                care.stopCheck()
            }
            .buttonStyle(DWButtonStyle(size: .small))
            .disabled(runs.checkStopping)
        } else if let targets, !targets.isEmpty {
            Button(AudioCheck.startLabel(count: targets.count).titled) {
                care.startCheck()
            }
            .buttonStyle(DWButtonStyle(size: .small))
            .disabled(!snapshot.checkOpen)
        }
    }
}

/// What the last check found (the web's lists under its fourth run; the phone's pushed Fake FLACs page, here in a box
/// under the runs): a table for each thing it found, its header the group and how many, each row the album with its
/// line of evidence under it - never cut - and the folder its help. A row opens Edit album on its folder, pushed over
/// this page so Back is this box again (MacSidebar.editMove), Library care told what became of the folder; a row Edit
/// album deleted since stays, dimmed and marked Deleted, and opens nothing.
private struct MacFoundBox: View {
    let found: AudioCheck.Run

    var body: some View {
        MacGroupBox(legend: AudioCheck.title, ground: DWPalette.bg) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(AudioCheck.Group.allCases, id: \.self) { (group: AudioCheck.Group) in
                    let listed: [AudioCheck.FoundRow] = found.rows(group)
                    if !listed.isEmpty {
                        // by their place, as the phone's: a rename can give two rows of a group one folder
                        MacCareTable(columns: ["\(group.title.titled) \u{b7} \(listed.count)"], widths: [nil]) {
                            ForEach(Array(listed.enumerated()), id: \.offset) { (at: Int, row: AudioCheck.FoundRow) in
                                MacFoundRow(row: row, striped: at % 2 == 1)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// An album the check found something about: its name (Deleted beside it once Edit album deleted it), its evidence. (F4c)
/// Find Another Copy under them, in the row and outside its press, by the album as the scan in hand has it.
private struct MacFoundRow: View {
    let row: AudioCheck.FoundRow
    let striped: Bool

    @Environment(\.macRowSize) private var rowSize
    @Environment(CareRunModel.self) private var care
    @Environment(ServerModel.self) private var server
    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            opens
            if let album = care.scanned(row),
               FindAnotherButton.offer(album, checks: care.scan.checksFLACs, server: server) != nil {
                MacCareCell(width: nil) {
                    FindAnotherButton(album: album, checks: care.scan.checksFLACs)
                        .padding(.bottom, 7)
                }
            }
        }
        .macCareRow(rowSize, striped: striped, least: MacCareLook.flagRow)
    }

    private var opens: some View {
        Button {
            guard !row.deleted else { return }
            navigation.editAlbum(AlbumEditRequest(target: .folder(row.path), care: care))
        } label: {
            MacCareCell(width: nil) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(row.name)
                            .font(Typeface.Mac.text(.base))
                            .foregroundStyle(DWPalette.head)
                        if row.deleted {
                            DWChip(words: NeedsLook.RowMark.deleted.words)
                        }
                    }
                    if !row.line.isEmpty {
                        Text(row.line)
                            .font(Typeface.Mac.text(.label))
                            .foregroundStyle(DWPalette.t2)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 5)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(row.deleted)
        .opacity(row.deleted ? DWPalette.off : 1)
        .help(row.path)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([row.name, row.deleted ? NeedsLook.RowMark.deleted.words : nil, row.line.isEmpty ? nil : row.line]
            .compactMap { $0 }.joined(separator: ". "))
        .accessibilityAddTraits(row.deleted ? [] : .isButton)
    }
}

// MARK: the collection

/// In nobody's library and Flagged downloads, each its box with its table (`.box`, `.cols`, `.row`) - the phone's pushed
/// page (HeldByNobodyScreen), drawn here over the same model and its one write at a time.
private struct MacHeldBoxes: View {
    let model: HeldModel
    let online: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: MacCareLook.boxGap) {
            MacGroupBox(legend: Held.title, ground: DWPalette.bg) {
                if let answer = model.answer {
                    VStack(alignment: .leading, spacing: 8) {
                        MacCareTable(columns: [Held.columnAlbum, Held.columnArtist],
                                     widths: [nil, MacCareLook.artistWidth]) {
                            ForEach(Array(Held.listedAlbums(answer.albums, all: model.all).enumerated()),
                                    id: \.element.id) { (at: Int, album: Held.UnheldAlbum) in
                                MacHeldAlbumRow(album: album, striped: at % 2 == 1)
                            }
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(Held.line(answer.count))
                                .font(Typeface.Mac.text(.label))
                                .foregroundStyle(DWPalette.t3)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            if let more = Held.showLabel(all: model.all, count: answer.albums.count) {
                                Button(more.titled) {
                                    model.all.toggle()
                                }
                                .buttonStyle(DWButtonStyle(size: .small))
                            }
                        }
                    }
                } else if let problem = model.problem {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        ErrorNote(text: problem)
                            .font(Typeface.Mac.text(.small))
                        Button(LibraryCare.tryAgain.titled) {
                            Task { await model.read() }
                        }
                        .buttonStyle(DWButtonStyle(size: .small))
                        .disabled(model.reading || !online)
                    }
                } else {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text(Held.loading)
                            .foregroundStyle(DWPalette.t2)
                    }
                    .font(Typeface.Mac.text(.small))
                    .accessibilityElement(children: .combine)
                }
            }
            if let answer = model.answer, !answer.flags.isEmpty {
                MacGroupBox(legend: Held.flagged, ground: DWPalette.bg) {
                    MacCareTable(columns: [Held.columnAlbum, Held.columnFlag, ""],
                                 widths: [nil, MacCareLook.flagWidth, MacCareLook.flagButtonsWidth]) {
                        ForEach(Array(answer.flags.enumerated()), id: \.element.id) { (at: Int, flag: Held.Flag) in
                            MacFlagRow(flag: flag, model: model, online: online, striped: at % 2 == 1)
                        }
                    }
                }
            }
            if model.flow.mayHaveFinished {
                MayHaveFinished(reading: model.reading).font(Typeface.Mac.text(.small))
            }
            if model.answer != nil, let words = model.refused ?? model.problem {
                ErrorNote(text: words)
                    .font(Typeface.Mac.text(.small))
            }
        }
    }
}

/// A box's small table (`.box`, its `.cols` and rows): the header strip as MacColumnList draws it, then the rows on the
/// row line's rules, the box's edge round them. A width nil grows.
private struct MacCareTable<Rows: View>: View {
    let columns: [String]
    let widths: [CGFloat?]
    @ViewBuilder let rows: Rows

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(columns.indices, id: \.self) { (index: Int) in
                    MacCareCell(width: widths[index]) {
                        Text(columns[index])
                            .lineLimit(1)
                    }
                    .frame(maxHeight: .infinity)
                    .overlay(alignment: .trailing) {
                        if index < columns.count - 1 {
                            DWRule(colour: MacPalette.columnsRule, vertical: true)
                        }
                    }
                }
            }
            .font(Typeface.Mac.text(.label).weight(.semibold))
            .foregroundStyle(DWPalette.label)
            .frame(height: CGFloat(MacLook.headerHeight))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MacPalette.columnsFace)
            .overlay(alignment: .bottom) { DWRule(colour: DWPalette.frame) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            // (R13's review) lazy, as the List it was: Show all can be hundreds of albums, inside the page's one scroll
            LazyVStack(spacing: 0) {
                rows
            }
        }
        .clipShape(DWCorners.boxShape)
        .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))
    }
}

/// A table's cell: 10 in from its edges (`.row > div: padding 0 10px`), its width or the room left - the Album's, never
/// under MacCareLook.albumLeast.
private struct MacCareCell<Content: View>: View {
    let width: CGFloat?
    @ViewBuilder let content: Content

    var body: some View {
        if let width {
            content
                .padding(.horizontal, 10)
                .frame(width: width, alignment: .leading)
        } else {
            content
                .padding(.horizontal, 10)
                .frame(minWidth: MacCareLook.albumLeast, maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension View {
    /// A box table's row: View > Row Size's height at least (`least` where the drawing's is taller), the stripe on every
    /// other one, the row line's rule under it.
    fileprivate func macCareRow(_ rowSize: MacRowSize, striped: Bool, least: CGFloat = 0) -> some View {
        frame(maxWidth: .infinity, minHeight: max(CGFloat(rowSize.rowHeight), least), alignment: .leading)
            .background {
                if striped { MacPalette.rowStripe }
            }
            .overlay(alignment: .bottom) { DWRule(colour: DWPalette.rowline) }
    }
}

/// An album nobody has: the album alone under Album (its artist is the next column's - an untagged one is "Unknown
/// album"), its artist - each cut to its column, its whole words and the folder its help - read once.
private struct MacHeldAlbumRow: View {
    let album: Held.UnheldAlbum
    let striped: Bool

    @Environment(\.macRowSize) private var rowSize

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            MacCareCell(width: nil) {
                Text(Held.albumCell(album))
                    .foregroundStyle(DWPalette.head)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(Held.albumHelp(album))
            }
            MacCareCell(width: MacCareLook.artistWidth) {
                Text(album.artist)
                    .foregroundStyle(DWPalette.t2)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(album.artist)
            }
        }
        .font(Typeface.Mac.text(.base))
        .macCareRow(rowSize, striped: striped)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Held.albumName(album)), \(album.path)")
    }
}

/// A flagged download (the drawing's 44 tall row): its name and who asked; where every file already was, short, in amber
/// (the whole sentence its help); Add for them and Dismiss - one write at a time, both off while it is read. One
/// VoiceOver element, its buttons its actions.
private struct MacFlagRow: View {
    let flag: Held.Flag
    let model: HeldModel
    let online: Bool
    let striped: Bool

    @Environment(\.macRowSize) private var rowSize

    var body: some View {
        let open = model.flow.open(online: online, reading: model.reading)
        HStack(alignment: .center, spacing: 0) {
            MacCareCell(width: nil) {
                VStack(alignment: .leading, spacing: 1) {
                    // (R13's review) each cut to the column: its whole words its help
                    Text(Held.flagName(flag))
                        .font(Typeface.Mac.text(.base))
                        .foregroundStyle(DWPalette.head)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(Held.flagName(flag))
                    Text(Held.askedBy(flag))
                        .font(Typeface.Mac.text(.label))
                        .foregroundStyle(DWPalette.t2)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(Held.askedBy(flag))
                }
            }
            MacCareCell(width: MacCareLook.flagWidth) {
                Text(Held.flagShort(flag))
                    .font(Typeface.Mac.text(.small))
                    .foregroundStyle(DWPalette.amberText)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .help(Held.flagWords(flag))
            }
            MacCareCell(width: MacCareLook.flagButtonsWidth) {
                HStack(spacing: 6) {
                    Spacer(minLength: 0)
                    Button(Held.addForThem.titled) {
                        model.act(flag, .add, online: online)
                    }
                    .buttonStyle(DWButtonStyle(kind: .pri, size: .small))
                    Button(Held.dismiss.titled) {
                        model.act(flag, .dismiss, online: online)
                    }
                    .buttonStyle(DWButtonStyle(size: .small))
                }
                .disabled(!open)
            }
        }
        .macCareRow(rowSize, striped: striped, least: MacCareLook.flagRow)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Held.flagName(flag)), \(Held.askedBy(flag)), \(Held.flagWords(flag))")
        .accessibilityActions {
            if open {
                Button(Held.addForThem) { model.act(flag, .add, online: online) }
                Button(Held.dismiss) { model.act(flag, .dismiss, online: online) }
            }
        }
    }
}

// MARK: the page's own pieces

/// What the page says in place of its boxes - no permission, or out of reach before anything was read.
private struct MacCareNote: View {
    let words: String

    var body: some View {
        Text(words)
            .font(Typeface.Mac.text(.base))
            .foregroundStyle(DWPalette.t2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(MacCareLook.pageSide)
    }
}

/// (R13) Library care's sizes on the Mac, from LibraryCare.dc.html: the page's room (`.page.pad`, 26 above), its two
/// columns' gap (18) and the page they need - every row of a column in its column, Flagged downloads' the widest
/// (tests/test_ios_care_look.py adds it up), so the window as it opens has two and the smallest one - the window beside
/// a side panel - has one - the boxes' gap (22), a kind's name (76 since F3a: Fake FLACs, 74.35 at 13 semibold, on one
/// line - App Design's ruling 5), Narrow to's field, and the tables' columns: the Album's least, Artist 130, The flag,
/// the flag's buttons - and a flag's row (44; a found album's too).
enum MacCareLook {
    static let pageSide: CGFloat = 22
    static let pageTop: CGFloat = 26
    static let columnGap: CGFloat = 18
    static let twoColumns: CGFloat = 1014
    static let boxGap: CGFloat = 22
    static let albumLeast: CGFloat = 120
    static let nameWidth: CGFloat = 76
    static let narrowWidth: CGFloat = 300
    static let artistWidth: CGFloat = 130
    static let flagWidth: CGFloat = 150
    static let flagButtonsWidth: CGFloat = 180
    static let flagRow: CGFloat = 44
}
