import AirDeckProtocol
import CoreGraphics
import Foundation

public enum MappedKey: Equatable, Sendable {
    case virtualKey(CGKeyCode)
    case mediaKey(Int32)
}

public enum KeyCodeMap {
    public static func map(_ code: String) -> MappedKey? {
        if let media = mediaKeyMap[code] {
            return .mediaKey(media)
        }
        if let special = specialKeyMap[code] {
            return .virtualKey(special)
        }
        let lower = code.lowercased()
        if let key = asciiKeyMap[lower] {
            return .virtualKey(key)
        }
        return nil
    }

    public static func flags(for modifiers: [KeyModifier]) -> CGEventFlags {
        var result: CGEventFlags = []
        for mod in modifiers {
            switch mod {
            case .cmd: result.insert(.maskCommand)
            case .ctrl: result.insert(.maskControl)
            case .opt: result.insert(.maskAlternate)
            case .shift: result.insert(.maskShift)
            }
        }
        return result
    }

    private static let mediaKeyMap: [String: Int32] = [
        SpecialKey.volumeUp.rawValue: 0,       // NX_KEYTYPE_SOUND_UP
        SpecialKey.volumeDown.rawValue: 1,     // NX_KEYTYPE_SOUND_DOWN
        SpecialKey.brightnessUp.rawValue: 2,   // NX_KEYTYPE_BRIGHTNESS_UP
        SpecialKey.brightnessDown.rawValue: 3, // NX_KEYTYPE_BRIGHTNESS_DOWN
        SpecialKey.mute.rawValue: 7,           // NX_KEYTYPE_MUTE
        SpecialKey.playPause.rawValue: 16,     // NX_KEYTYPE_PLAY
        SpecialKey.nextTrack.rawValue: 17,     // NX_KEYTYPE_NEXT
        SpecialKey.prevTrack.rawValue: 18      // NX_KEYTYPE_PREVIOUS
    ]

    private static let specialKeyMap: [String: CGKeyCode] = [
        SpecialKey.return.rawValue: 0x24,
        SpecialKey.tab.rawValue: 0x30,
        SpecialKey.space.rawValue: 0x31,
        SpecialKey.backspace.rawValue: 0x33,
        SpecialKey.escape.rawValue: 0x35,
        SpecialKey.forwardDelete.rawValue: 0x75,
        SpecialKey.home.rawValue: 0x73,
        SpecialKey.pageUp.rawValue: 0x74,
        SpecialKey.end.rawValue: 0x77,
        SpecialKey.pageDown.rawValue: 0x79,
        SpecialKey.left.rawValue: 0x7B,
        SpecialKey.right.rawValue: 0x7C,
        SpecialKey.down.rawValue: 0x7D,
        SpecialKey.up.rawValue: 0x7E,
        SpecialKey.f1.rawValue: 0x7A,
        SpecialKey.f2.rawValue: 0x78,
        SpecialKey.f3.rawValue: 0x63,
        SpecialKey.f4.rawValue: 0x76,
        SpecialKey.f5.rawValue: 0x60,
        SpecialKey.f6.rawValue: 0x61,
        SpecialKey.f7.rawValue: 0x62,
        SpecialKey.f8.rawValue: 0x64,
        SpecialKey.f9.rawValue: 0x65,
        SpecialKey.f10.rawValue: 0x6D,
        SpecialKey.f11.rawValue: 0x67,
        SpecialKey.f12.rawValue: 0x6F
    ]

    private static let asciiKeyMap: [String: CGKeyCode] = [
        "a": 0x00, "s": 0x01, "d": 0x02, "f": 0x03, "h": 0x04, "g": 0x05,
        "z": 0x06, "x": 0x07, "c": 0x08, "v": 0x09, "b": 0x0B, "q": 0x0C,
        "w": 0x0D, "e": 0x0E, "r": 0x0F, "y": 0x10, "t": 0x11,
        "1": 0x12, "2": 0x13, "3": 0x14, "4": 0x15, "6": 0x16, "5": 0x17,
        "=": 0x18, "9": 0x19, "7": 0x1A, "-": 0x1B, "8": 0x1C, "0": 0x1D,
        "]": 0x1E, "o": 0x1F, "u": 0x20, "[": 0x21, "i": 0x22, "p": 0x23,
        "l": 0x25, "j": 0x26, "'": 0x27, "k": 0x28, ";": 0x29, "\\": 0x2A,
        ",": 0x2B, "/": 0x2C, "n": 0x2D, "m": 0x2E, ".": 0x2F, "`": 0x32
    ]
}
