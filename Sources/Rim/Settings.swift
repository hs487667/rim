import Foundation

enum EdgeAction: String, CaseIterable {
    case volume, brightness, off

    var title: String {
        switch self {
        case .volume: "Volume"
        case .brightness: "Brightness"
        case .off: "Off"
        }
    }
}

final class Settings {
    private let defaults = UserDefaults.standard

    init() {
        defaults.register(defaults: [
            "enabled": true,
            "leftEdge": EdgeAction.brightness.rawValue,
            "rightEdge": EdgeAction.volume.rawValue,
            "edgeWidth": 0.08,
            "sensitivity": 1.2,
            "cornerMute": true,
            "haptics": true,
            "requirePress": true,
        ])
    }

    var enabled: Bool {
        get { defaults.bool(forKey: "enabled") }
        set { defaults.set(newValue, forKey: "enabled") }
    }

    var leftEdge: EdgeAction {
        get { EdgeAction(rawValue: defaults.string(forKey: "leftEdge") ?? "") ?? .brightness }
        set { defaults.set(newValue.rawValue, forKey: "leftEdge") }
    }

    var rightEdge: EdgeAction {
        get { EdgeAction(rawValue: defaults.string(forKey: "rightEdge") ?? "") ?? .volume }
        set { defaults.set(newValue.rawValue, forKey: "rightEdge") }
    }

    var edgeWidth: Float {
        get { defaults.float(forKey: "edgeWidth") }
        set { defaults.set(newValue, forKey: "edgeWidth") }
    }

    var sensitivity: Float {
        get { defaults.float(forKey: "sensitivity") }
        set { defaults.set(newValue, forKey: "sensitivity") }
    }

    var cornerMute: Bool {
        get { defaults.bool(forKey: "cornerMute") }
        set { defaults.set(newValue, forKey: "cornerMute") }
    }

    var requirePress: Bool {
        get { defaults.bool(forKey: "requirePress") }
        set { defaults.set(newValue, forKey: "requirePress") }
    }

    var haptics: Bool {
        get { defaults.bool(forKey: "haptics") }
        set { defaults.set(newValue, forKey: "haptics") }
    }
}
