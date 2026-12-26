import DeadwaxCore
import Foundation

/// Where the songs begun and the plays counted here are kept until deadwax has them, and the newest page of the person's play
/// history with them: what PlayerModel and HistoryModel ask of it, and no more. The iPhone's and the Mac's is DownloadModel,
/// in the person's download store; the Apple TV, which has no downloads, has TVKeeper (ios/TV).
@MainActor
protocol PlaysKept: AnyObject {
    /// The person's store is open: what it kept can be read.
    var isOpen: Bool { get }
    /// A song begun: kept, and sent as soon as it can be.
    func keepStart(_ played: Played)
    /// A play counted: its start, wherever it waits, goes counted.
    func countStart(songID: String, at: Int64)
    /// The starts not sent yet, oldest first.
    func keptStarts() -> [Played]
    /// A play that couldn't be sent.
    func keepPlay(songID: String, timeMs: Int64)
    func keptHistoryPage() -> HistoryPage?
    func keepHistoryPage(_ page: HistoryPage)
}

extension DownloadModel: PlaysKept {}
