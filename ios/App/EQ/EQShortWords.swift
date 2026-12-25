import DeadwaxCore

extension EQWords {
    /// (Title Case, 2 Dec - notes/ios.md) An output's short setting as a row reports it (shortSetting): the choices' own
    /// words titled - Off, Flat, From a File, Your Filters - and a preset's name, alone or after the "+", as it is.
    static func shortShown(_ setting: EQOutputSetting, in settings: EQSettings) -> String {
        let words = shortSetting(setting, in: settings)
        guard setting.on, let tone = toneName(setting.tone, in: settings) else { return words.titled }
        guard words.hasSuffix(tone) else { return words }
        return TitleCase.named(tone) { String(words.dropLast(tone.count)) + $0 }
    }
}
