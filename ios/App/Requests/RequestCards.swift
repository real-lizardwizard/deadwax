import DeadwaxCore
import SwiftUI

// The Requests board's cards on the phone (Phase 6, slice 1 - phase6-get-requests.md 3.2; the web's app/JobCard.tsx),
// in the redesign's look since slice R8 (notes/ios.md "The redesign, slice R8: Requests"; iRequests.dc.html): a card
// (PhoneCard, square) for a download on its way or needing attention, a plain row for one done. Every word comes from
// the row (Core's RequestsView); these only lay it out and hand a tap to the screen. A line that changes as answers land
// - the data line, "3 of 11 files · 244 KB/s" in mono - is drawn whether or not a speed is in it ((U2c) the time left
// last, wrapping to a second line rather than cut); the meter's height is DWLook's, grown with the text. (U2c) A card
// says what happened too: its quality and size, who it came from before, the server's notice across the card, and on a
// refused one the next source before Another source (notes/ios.md "Requests say what happened (U2c)"). The covers (the
// cards' 48, a done row's 44 - the drawing's) are fixed, as the app's rows' covers are; (R1c - notes/ios.md "The
// redesign, slice R1c: the phone is flat (2026-11-25)")
// the ✕ and the ▶ are bare glyphs in the accent with no face - the ✕ a flat small button's (`.btn.sm`), the ▶ a row's
// key (`.dw.ph .row .key`, 18) - each in a 44-point target, their glyphs growing to the largest standard size and
// holding there: at the accessibility sizes the words take the room - a title on up to 3 lines, and a card's two buttons
// one over the other when they don't fit side by side (slice 1's review, finding 4), each then across the card on up to
// 3 lines (R8's review: ButtonWords). Everything is square. Each card is one element for VoiceOver (R8's review):
// everything it shows (RequestSpoken.card), and its actions named as its buttons are (RequestAction) - a cancel's
// question, while it asks, its own group under it. (F4c) A download that replaces a copy says what it is for, or the
// sentence of a copy that waits with its counts, and its answers are its buttons (notes/ios.md "Find Another Copy in the
// apps' Requests (F4c, 23 Dec)") - Replace anyway asking in the card first, as a cancel does.

/// The pressing's front through deadwax's relay (question 9), or the plain tile without one.
struct RequestCover: View {
    let release: String?
    let size: CGFloat

    var body: some View {
        // the relay takes MusicBrainz's ids as MusicBrainz gives them - lowercase
        let addresses = release.map { [ArchiveCoverID(.release, $0.lowercased())] } ?? []
        ArchiveCover(addresses: addresses, size: ArchiveCoverSize.row)
            .frame(width: size, height: size)
            .clipShape(Corners.artShape)
    }
}

/// The cards' fixed sizes.
private enum CardSizes {
    /// A card's cover (iRequests' .card .cover).
    static let cover: CGFloat = 48
    /// A done row's (iRequests' .row.tall .cover).
    static let doneCover: CGFloat = 44
    /// A title's lines at the accessibility sizes (one otherwise).
    static let titleLines = 3
    /// A card's words, one under the other (.col's gap 3), and the meter's room above it (its margin-top 5).
    static let lines: CGFloat = 3
    static let aboveMeter: CGFloat = 5
}

/// Two buttons side by side, each at its own words' width, or - when they don't fit (the accessibility sizes, a long
/// label) - one over the other, each across the card: `buttons(stacked)` draws them either way, a stacked button filling
/// (DWButtonStyle's `fills`) so its words can take more than one line (ButtonWords).
private struct ButtonPair<Buttons: View>: View {
    let buttons: (_ stacked: Bool) -> Buttons

    init(@ViewBuilder buttons: @escaping (_ stacked: Bool) -> Buttons) {
        self.buttons = buttons
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { buttons(false) }
            VStack(alignment: .leading, spacing: 8) { buttons(true) }
        }
    }
}

/// A card's button's words (R8's review - slice 1's fix, kept in the new look): one line, up to 3 at the accessibility
/// sizes. The limit is the words' own, inside the button - the innermost limit is the one that holds, so DWButtonStyle's
/// one line round the label never cuts "Another source · 2 left" at AX5 - and side by side each keeps its whole width.
private struct ButtonWords: View {
    let words: String
    let stacked: Bool

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Text(words.titled)
            .lineLimit(typeSize.isAccessibilitySize ? CardSizes.titleLines : 1)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: !stacked, vertical: stacked)
            .padding(.vertical, typeSize.isAccessibilitySize ? CardSizes.lines : 0)
    }
}

/// A line's colour by its tone: the second colour, the warning amber, the failure red.
private func toneColour(_ tone: RequestTone) -> Color {
    switch tone {
    case .plain: return DWPalette.t2
    case .warning: return DWPalette.amberText
    case .danger: return DWPalette.redChipText
    }
}

/// A card's title (.b, 16): one line, up to 3 at the accessibility sizes.
private struct CardTitle: View {
    let words: String

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Text(words)
            .font(Typeface.Phone.text(.row).weight(.semibold))
            .foregroundStyle(DWPalette.text)
            .lineLimit(typeSize.isAccessibilitySize ? CardSizes.titleLines : 1)
    }
}

/// A card's small line (.s .q): the second colour, or its tone's.
private struct CardLine: View {
    let words: String
    var colour: Color = DWPalette.t2

    var body: some View {
        Text(words)
            .font(Typeface.Phone.text(.small))
            .foregroundStyle(colour)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// (U2c - notes/ios.md "Requests say what happened (U2c)") A card's facts (iRequestsSaid's `.mono.xs.q`, "FLAC 16/44.1 ·
/// 318 MB") in the readout face, then who it came from before (`.s.q`, "Earlier: glassbeads, blueberry_jam") in the
/// words' - each only where the row says it, wrapped whole.
private struct CardFacts: View {
    let row: RequestRow

    var body: some View {
        if let facts = row.facts {
            Text(facts)
                .font(Typeface.Phone.mono(.extraSmall))
                .foregroundStyle(DWPalette.t2)
                .fixedSize(horizontal: false, vertical: true)
        }
        if let earlier = row.earlier {
            CardLine(words: earlier)
        }
    }
}

/// (U2c) What happened, under a card's cover and words, across the card (`.s.q`): the notice as the server sent it,
/// never titled, in the second colour - never where it is, or begins with, the row's error: the red reason line is
/// then the notice, said once.
private struct CardNotice: View {
    let row: RequestRow

    var body: some View {
        if let notice = row.notice, !row.noticeIsReason {
            CardLine(words: notice)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// (U2c) The source Another source would move a refused download to, between its reason and its buttons: the lead
/// (`.s`, the first text colour) and the summary under it (`.s.q`), as sent - no colour for better or worse. Only with
/// Get albums, where Another source is offered (RequestWords.nextLine).
private struct CardNext: View {
    let row: RequestRow
    let gets: Bool

    var body: some View {
        if let next = RequestWords.nextLine(row, gets: gets) {
            VStack(alignment: .leading, spacing: CardSizes.lines) {
                if let lead = next.lead {
                    CardLine(words: lead, colour: DWPalette.text)
                }
                if let summary = next.summary {
                    CardLine(words: summary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Downloading's card (the meter and "3 of 11 files · 244 KB/s") and Waiting's (its place in the queue): the ✕, and
/// the card's question under its words while it asks.
struct JobCardView: View {
    let row: RequestRow
    /// Downloading's: the meter and the data line.
    let downloading: Bool
    /// This card is asking "cancel it?".
    let asking: Bool
    let onCancel: () -> Void
    let onKeep: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        PhoneCard {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: downloading ? .top : .center, spacing: 12) {
                        RequestCover(release: row.cover, size: CardSizes.cover)
                            .opacity(row.dimmed ? DWPalette.off : 1)
                        VStack(alignment: .leading, spacing: CardSizes.lines) {
                            CardTitle(words: row.title)
                                .opacity(row.dimmed ? DWPalette.off : 1)
                            CardLine(words: row.line, colour: toneColour(row.lineTone))
                                .opacity(row.dimmed && downloading ? DWPalette.off : 1)
                            // (U2c) its quality and size, then who it came from before
                            CardFacts(row: row)
                                .opacity(row.dimmed && downloading ? DWPalette.off : 1)
                            if let askedBy = row.askedBy {
                                CardLine(words: askedBy)
                            }
                            // (F4c) what it is for: it replaces the copy in the library
                            if let purpose = row.replace?.purpose {
                                CardLine(words: purpose)
                            }
                            if downloading {
                                DWMeter(fraction: row.progress / 100)
                                    .padding(.top, CardSizes.aboveMeter - CardSizes.lines)
                                    .opacity(row.dimmed ? DWPalette.off : 1)
                                // always drawn, its height kept whether or not a speed is in it; (U2c) the time left
                                // last, wrapping to a second line rather than cut
                                Text(row.dataLine ?? " ")
                                    .font(Typeface.Phone.mono(.extraSmall))
                                    .foregroundStyle(DWPalette.t2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if row.cancel != nil {
                            CancelButton(row: row, action: onCancel)
                        }
                    }
                    // (U2c) what happened, under the cover and the words, across the card
                    CardNotice(row: row)
                }
                // one element: what the card shows, and its ✕ as an action
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(RequestSpoken.card(row, runs: false, gets: true))
                .accessibilityActions {
                    ForEach(RequestAction.offered(row, gets: true, online: true), id: \.self) { (action: RequestAction) in
                        Button(action.words(row), action: onCancel)
                    }
                }
                if asking {
                    CardQuestion(question: row.cancelWords.question, keep: RequestWords.keepIt,
                                 action: row.cancelWords.action, spoken: "\(RequestWords.cancelLabel(row))?",
                                 onKeep: onKeep, onConfirm: onConfirm)
                }
            }
        }
    }
}

/// ✕ - a tap target 44 points square, (R1c) its glyph bare in the accent at its middle, as every button but the purple
/// and the red is on the phone (iRequests' `.btn.sm` ✕). It opens the card's question (a second tap closes it); while
/// its cancel is on its way it waits. Named for what it does: "Leave …" on a download somebody else waits for too.
private struct CancelButton: View {
    let row: RequestRow
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(Typeface.symbol(.footnote).weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(DWPalette.acc)
                .frame(minWidth: CGFloat(DWLook.here.target), minHeight: CGFloat(DWLook.here.target))
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(row.cancel == .cancelling)
        .opacity(row.cancel == .cancelling ? DWPalette.off : 1)
        .accessibilityLabel(RequestWords.cancelLabel(row))
        .accessibilityShowsLargeContentViewer {
            Label(RequestWords.cancelLabel(row), systemImage: "xmark")
        }
    }
}

/// A card's question, under its words, and its two answers, the red one doing it: what a cancel costs - the row's own words
/// ("Leave it", "Cancel for everyone" with logins on) - and (F4c) Replace anyway's.
private struct CardQuestion: View {
    let question: String
    let keep: String
    let action: String
    /// What VoiceOver calls the question: "Cancel Dummy?", "Replace Dummy?".
    let spoken: String
    let onKeep: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(question)
                .font(Typeface.Phone.text(.small))
                .foregroundStyle(DWPalette.head)
                .fixedSize(horizontal: false, vertical: true)
            ButtonPair { (stacked: Bool) in
                Button(action: onKeep) {
                    ButtonWords(words: keep, stacked: stacked)
                }
                .buttonStyle(DWButtonStyle(size: .small, fills: stacked))
                Button(action: onConfirm) {
                    ButtonWords(words: action, stacked: stacked)
                }
                .buttonStyle(DWButtonStyle(kind: .danger, size: .small, fills: stacked))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(spoken)
    }
}

/// Needs attention's card: why it stopped, in red, and the two ways on - "Another source · N left" (the purple button
/// only on the first such card) and "Same source again", side by side across the card. While one runs both wait, the one
/// tapped saying what it does; a refusal is the red line under the reason. Without Get albums neither is drawn, and the
/// line saying so is.
///
/// (F4c) A download that replaces a copy (JobCard.tsx AttentionCard): the server's sentence for a copy that waits, in the
/// warning amber, with its counts - and every answer the server lists a button, in its order, each only for someone who
/// may (RequestRow.ways), the main one purple where it is the screen's one solid button. Replace anyway asks here first:
/// its question takes the buttons' place.
struct AttentionCardView: View {
    let row: RequestRow
    /// Get albums (Access `.request`).
    let gets: Bool
    /// (F4c) Look after the library (Access `.library`): who may answer a download that replaces a copy.
    let looksAfter: Bool
    /// Whoever runs deadwax (Access.seesDetail): the error's own words under the reason, never "Tell whoever…".
    let runs: Bool
    /// (F4c) This card is asking before Replace anyway.
    let asking: Bool
    let onRetry: (_ same: Bool) -> Void
    /// (F4c) An answer pressed - Replace anyway among them, which the screen asks about first.
    let onAnswer: (ReplaceCopy.Button) -> Void
    /// (F4c) The question's two answers.
    let onNotNow: () -> Void
    let onReplace: () -> Void

    var body: some View {
        let ways = row.ways(gets: gets, looksAfter: looksAfter)
        PhoneCard {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 12) {
                        RequestCover(release: row.cover, size: CardSizes.cover)
                        VStack(alignment: .leading, spacing: CardSizes.lines) {
                            CardTitle(words: row.title)
                            if !row.line.isEmpty {
                                CardLine(words: row.line)
                            }
                            // (U2c) its quality and size where they were sent, then who it came from before
                            CardFacts(row: row)
                            if let askedBy = row.askedBy {
                                CardLine(words: askedBy)
                            }
                            // (F4c) a copy that waits for an answer, or what the download is for
                            if let replace = row.replace {
                                CardReplace(replace: replace, runs: runs)
                            }
                            // a notice that is the error, or begins with it, is this line, as sent: drawn once
                            // (CardNotice draws no copy)
                            if let reason = row.reason {
                                ReasonLine(text: row.reasonTell && !runs ? "\(reason) \(ErrorWords.tell)" : reason,
                                           detail: runs ? row.reasonDetail : nil)
                            }
                            if let problem = row.problem {
                                ReasonLine(text: problem, detail: runs ? row.problemDetail : nil)
                            }
                            // (F4c) refused, and the next source being asked: nothing to press meanwhile
                            if let next = row.replace?.asking {
                                CardLine(words: next)
                            }
                            if ways.getOff {
                                CardLine(words: RequestWords.getOff)
                            }
                            if ways.replaceOff {
                                CardLine(words: ReplaceCopy.replaceOff)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    // (U2c) what happened, then the source Another source would move it to, before the buttons
                    CardNotice(row: row)
                    CardNext(row: row, gets: gets)
                    if !ways.none && !asking {
                        ButtonPair { (stacked: Bool) in
                            // (F4c) a replace's answers, in the server's order
                            ForEach(ways.answers) { (button: ReplaceCopy.Button) in
                                Button {
                                    onAnswer(button)
                                } label: {
                                    ButtonWords(words: answerWords(button), stacked: stacked)
                                }
                                .buttonStyle(DWButtonStyle(kind: answerKind(button), fills: true))
                            }
                            if ways.nextPeer, let next = row.nextPeer {
                                Button {
                                    onRetry(false)
                                } label: {
                                    ButtonWords(words: next.label, stacked: stacked)
                                }
                                .buttonStyle(DWButtonStyle(kind: next.primary ? .pri : .normal, fills: true))
                            }
                            if ways.askAgain, let again = row.askAgain {
                                Button {
                                    onRetry(true)
                                } label: {
                                    ButtonWords(words: again.label, stacked: stacked)
                                }
                                .buttonStyle(DWButtonStyle(fills: true))
                            }
                        }
                        .disabled(row.busy)
                    }
                }
                // one element: everything the card shows - for whoever runs deadwax the errors' own words after it - and
                // its ways on as actions, but while its question stands in their place
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(RequestSpoken.card(row, runs: runs, gets: gets, looksAfter: looksAfter))
                .accessibilityHint(runs ? details : "")
                .accessibilityActions {
                    if !asking {
                        ForEach(RequestAction.offered(row, gets: gets, online: true, looksAfter: looksAfter),
                                id: \.self) { (action: RequestAction) in
                            Button(action.words(row)) { act(action, ways) }
                        }
                    }
                }
                if asking, let button = ways.asks {
                    CardQuestion(question: ReplaceCopy.replaceAnywayQuestion, keep: ReplaceCopy.notNow,
                                 action: button.label, spoken: ReplaceCopy.questionLabel(row.title),
                                 onKeep: onNotNow, onConfirm: onReplace)
                }
            }
        }
    }

    /// The errors' own words, and (F4c) the plan's, for whoever runs deadwax.
    private var details: String {
        let said: [String?] = [row.replace?.waitingDetail, row.reasonDetail, row.problemDetail]
        return said.compactMap { $0 }.joined(separator: " ")
    }

    /// An answer's words: what it is doing, while it is on its way.
    private func answerWords(_ button: ReplaceCopy.Button) -> String {
        row.replace?.answering == button.answer ? button.busy : button.label
    }

    /// The main answer purple on the row that has the screen's one solid button (RequestRow.replacePrimary).
    private func answerKind(_ button: ReplaceCopy.Button) -> DWButtonStyle.Kind {
        guard button.kind == .main, row.replacePrimary else { return .normal }
        return .pri
    }

    /// VoiceOver's action: the button's own.
    private func act(_ action: RequestAction, _ ways: RequestWays) {
        if let button = ways.answers.first(where: { $0.answer == action.answer }) {
            onAnswer(button)
        } else {
            onRetry(action == .askAgain)
        }
    }
}

/// (F4c) What a download that replaces a copy says before what became of it: the sentence of a copy that waits for an
/// answer in the warning amber, as the server sent it, its counts, and the plan's own words to open for whoever runs
/// deadwax - or that the download is to replace the copy in the library.
private struct CardReplace: View {
    let replace: ReplaceRow
    let runs: Bool

    var body: some View {
        if let waiting = replace.waiting {
            CardLine(words: waiting, colour: DWPalette.amberText)
        }
        if let counts = replace.counts {
            CardLine(words: counts)
        }
        if runs, let detail = replace.waitingDetail {
            DetailLine(detail: detail)
        }
        if let purpose = replace.purpose {
            CardLine(words: purpose)
        }
    }
}

/// What went wrong, in red - and, for whoever runs deadwax, the error's own words under it to open.
private struct ReasonLine: View {
    let text: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            CardLine(words: text, colour: DWPalette.redChipText)
            if let detail, !detail.isEmpty {
                DetailLine(detail: detail)
            }
        }
    }
}

/// An error's own words - (F4c) or a replace's plan's - folded, for whoever runs deadwax.
private struct DetailLine: View {
    let detail: String

    var body: some View {
        DisclosureGroup {
            Text(detail)
                .font(Typeface.Phone.mono(.extraSmall))
                .foregroundStyle(DWPalette.t2)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Text(ErrorWords.forWhoever.titled)
                .font(Typeface.Phone.text(.small))
                .foregroundStyle(DWPalette.t2)
        }
        .tint(DWPalette.t2)
    }
}

/// Done (.row.tall): how it ended and how long ago, on the row's hairline. A download whose album is in the library
/// opens it - the row is a button - and one this download filed has the ▶ (R1c: a bare accent glyph), which plays it
/// (the screen decides, in the tap, whether its songs are in hand). `note`: why a tapped row couldn't open; `opening`
/// while it looks, faded so the tap shows it was taken. `filed`: (manual search) how a manual search's download was
/// filed, quietly under how it ended.
struct DoneRowView: View {
    let row: RequestRow
    let opening: Bool
    let note: String?
    let filed: String?
    let runs: Bool
    let onOpen: () -> Void
    let onPlay: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            if row.opens != nil {
                Button(action: onOpen) { face }
                    .buttonStyle(.plain)
                    .opacity(opening ? DWPalette.off : 1)
            } else {
                face
            }
            if row.opens != nil && row.plays {
                Button(action: onPlay) {
                    // (R1c) a bare accent play glyph, 18 (`.dw.ph .row .key:not(.bare) svg`): the text style nearest it
                    SharpSymbol(.play)
                        .font(Typeface.symbol(.body).weight(.semibold))
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(DWPalette.acc)
                        .frame(minWidth: CGFloat(DWLook.here.target), minHeight: CGFloat(DWLook.here.target))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(RequestWords.playLabel(row))
                .accessibilityShowsLargeContentViewer {
                    Label {
                        Text(RequestWords.playLabel(row))
                    } icon: {
                        Image(uiImage: SharpGlyph.play.image)
                    }
                }
            }
        }
        .padding(.vertical, 6)
        .lookHeight(DWLook.here.tallRowHeight)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.rowRule) }
        // one element: everything the row shows, its tap opening its album, Play and Open its actions
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(RequestSpoken.card(row, runs: runs, gets: true, filed: filed, note: note))
        .accessibilityHint(runs ? row.reasonDetail ?? "" : "")
        .accessibilityAddTraits(row.opens != nil ? .isButton : [])
        .accessibilityAction {
            if row.opens != nil { onOpen() }
        }
        .accessibilityActions {
            ForEach(RequestAction.offered(row, gets: true, online: true), id: \.self) { (action: RequestAction) in
                Button(action.words(row)) {
                    if action == .play { onPlay() } else { onOpen() }
                }
            }
        }
    }

    private var face: some View {
        HStack(alignment: .center, spacing: 12) {
            RequestCover(release: row.cover, size: CardSizes.doneCover)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .font(Typeface.Phone.text(.row))
                    .foregroundStyle(DWPalette.head)
                    .lineLimit(typeSize.isAccessibilitySize ? CardSizes.titleLines : 1)
                CardLine(words: row.line, colour: toneColour(row.lineTone))
                if let filed {
                    CardLine(words: filed)
                }
                if runs, let detail = row.reasonDetail, !detail.isEmpty {
                    Text(detail)
                        .font(Typeface.Phone.mono(.extraSmall))
                        .foregroundStyle(DWPalette.t2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !runs && row.reasonTell {
                    CardLine(words: ErrorWords.tell)
                }
                if let askedBy = row.askedBy {
                    CardLine(words: askedBy)
                }
                if let note {
                    CardLine(words: note, colour: DWPalette.amberText)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
    }
}
