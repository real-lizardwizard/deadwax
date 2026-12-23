import DeadwaxCore
import SwiftUI

/// Find Another Copy's sources on the Mac (F4c - notes/ios.md "Find Another Copy, the ask (F4c)"; App Design's ruling 1 of
/// 23 Dec: a small page of its own, put over the page its button is on - Needs a look, Edit an album or Library care).
///
/// - What it is, and the album and its pressing; then the sources as every Mac page draws them (MacGetSources): that only
///   FLAC copies are shown and the server's own sentence, the filters, the table. Search Again is the toolbar's.
/// - Nothing here gets the album otherwise: no Get the Album, no Pressing to change - the search is for the very release
///   the folder holds - and no store line, since the album being in the library is the point.
/// - It is there only while its Get is (AppNavigation.findAnother, `leaveAnother`): a copy asked for, Back, another page
///   or tab in front, or a person changing ends the Get, and the page the button was on is in front again as it was left.
///   Left by hand, nothing is sent.
struct MacAnotherCopyPage: View {
    let route: AnotherCopyRoute

    @Environment(AppNavigation.self) private var navigation
    @Environment(ServerModel.self) private var server
    @Environment(GetSettingsModel.self) private var settings
    /// The Get as last drawn: what the page shows while it slides away, its Get over.
    @State private var last: MacSourcesGet?

    /// The album you don't have's page's numbers (MacGetPage).
    private enum Drawn {
        static let top: CGFloat = 20            // drawn: Get .page.pad padding-top
        static let side: CGFloat = 22           // drawn: Get .page.pad padding-left
        static let bottom: CGFloat = 16         // own: the page's foot, as an album's
        static let gap: CGFloat = 4             // own: between the title and what it is about
        static let under: CGFloat = 12          // drawn: MacSourcesPage filters row margin-top
    }

    private var getHere: MacSourcesGet? {
        guard let get = navigation.macSources, get.from == .page(.anotherCopy(route)) else { return nil }
        return get
    }

    var body: some View {
        let get = getHere ?? last
        MacPage {
            Spacer(minLength: 0)
            if let get, MacGet.searchesAgain(get.foldersFound(floor: settings.floorNow, joins: server.access.can(.request))) {
                MacSearchAgain(get: get)
            }
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: Drawn.gap) {
                    Text(ReplaceCopy.sourcesTitle.titled)
                        .font(Typeface.Mac.text(.h1).weight(.bold))
                        .foregroundStyle(DWPalette.head)
                        .accessibilityAddTraits(.isHeader)
                    Text(route.subtitle)
                        .font(Typeface.Mac.text(.base))
                        .foregroundStyle(DWPalette.t2)
                }
                .fixedSize(horizontal: false, vertical: true)
                if let get {
                    MacGetSources(get: get)
                        .padding(.top, Drawn.under)
                }
            }
            .padding(EdgeInsets(top: Drawn.top, leading: Drawn.side, bottom: Drawn.bottom, trailing: Drawn.side))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .onChange(of: getHere?.request.id, initial: true) { (_: Int?, now: Int?) -> Void in
            if now != nil { last = getHere }
        }
    }
}
