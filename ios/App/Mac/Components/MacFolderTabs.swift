import DeadwaxCore
import SwiftUI

/// Folder tabs (dw.css's .tabs and .tab - the Mac redesign, slice R1, notes/ios.md "The Mac redesign, slice R1: the frame
/// and the shared pieces"): the side panel's Queue | Lyrics | Info and Edit an album's Release | Tags | Artwork | Lyrics |
/// Delete. A strip 35 tall with the line along its foot; each tab 26 tall with a box's corners at its top, the one chosen
/// 29 tall in the ground below it (`ground`: the panel's, or the page's - .tabs.onbg) with the accent along its top, its
/// foot over the strip's line so it opens into what is under it.
///
/// Each tab is a button VoiceOver reads as selected when chosen (`.isSelected`).
///
/// (Mac Sources on the page, S1 - MacSourcesPage.dc.html) The album you don't have's Tracklist | Sources: a number after
/// a tab's word (`count`, `.mono.xs.q` 7 after it), the strip's tabs in from its edge as the page's words are (`inset`),
/// and a control at its right end, centred in it (`trailing`, Search Again). The editor's and Server Settings' are as
/// they were.
struct MacFolderTabs<Tab: Hashable>: View {
    let tabs: [Tab]
    let words: (Tab) -> String
    @Binding var chosen: Tab
    /// What VoiceOver calls the strip.
    let spoken: String
    /// The chosen tab's ground: the panel's, else the page's (.tabs.onbg .tab.on).
    var ground: Color = DWPalette.panel
    /// (S1) A tab's number after its word - nil for none.
    var count: ((Tab) -> Int?)? = nil
    /// (S1) The tabs in from the strip's edges: .tabs' padding 0 10px, unless said.
    var inset: CGFloat = 10
    /// (S1) A control at the strip's right end.
    var trailing: AnyView? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(tabs, id: \.self) { (tab: Tab) in
                    folder(tab)
                }
                Spacer(minLength: 0)
                if let trailing {
                    // align-self: center, in the strip over its line
                    trailing
                        .frame(maxHeight: .infinity)
                }
            }
            .padding(.horizontal, inset)
            .frame(height: CGFloat(MacLook.tabStripHeight) - 1, alignment: .bottom)
            // the chosen tab's foot lies over the line under the strip
            .zIndex(1)
            DWRule(colour: DWPalette.line)
        }
        .background(MacPalette.tabStripFace)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(spoken)
    }

    private func folder(_ tab: Tab) -> some View {
        let on = tab == chosen
        return Button {
            chosen = tab
        } label: {
            face(tab, on: on)
                // .tab: padding 0 13px
                .padding(.horizontal, 13)
                .frame(height: CGFloat(on ? MacLook.chosenTabHeight : MacLook.tabHeight))
                .background {
                    if on {
                        DWCorners.tabShape.fill(ground)
                    } else {
                        DWCorners.tabShape.fill(MacPalette.tabFace)
                    }
                }
                // .tab.on: box-shadow inset 0 2px 0 var(--acc) - 2 pt of the accent inside its top edge
                .overlay(alignment: .top) {
                    if on {
                        DWPalette.acc
                            .frame(height: 2)
                            .padding(.top, 1)
                            .clipShape(DWCorners.tabShape)
                    }
                }
                // its edge on three sides: no edge along its foot (border-bottom: 0)
                .overlay {
                    DWCorners.tabShape
                        .strokeBorder(on ? MacPalette.chosenTabEdge : DWPalette.line, lineWidth: 1)
                        .padding(.bottom, -1)
                        .clipped()
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // .tab.on: margin-bottom -1px
        .offset(y: on ? 1 : 0)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// A tab's word - and (S1) its number after it, `.mono.xs.q`, 7 from the word, on its baseline.
    private func face(_ tab: Tab, on: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(words(tab).titled)
                .font(Typeface.Mac.text(.control).weight(on ? .semibold : .regular))
                .foregroundStyle(on ? MacPalette.chosenTabText : DWPalette.t2)
                .lineLimit(1)
            if let number = count?(tab) {
                Text(String(number))
                    .font(Typeface.Mac.mono(.label))
                    .foregroundStyle(DWPalette.t2)
                    .padding(.leading, 7)
            }
        }
    }
}
