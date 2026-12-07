import Foundation

public nonisolated struct ActiveEnvironment: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable {
        case venv
        case conda
    }

    public var kind: Kind
    public var name: String
    public var path: String

    public init(kind: Kind, name: String, path: String) {
        self.kind = kind
        self.name = name
        self.path = path
    }

    public var deactivateCommand: String {
        kind == .conda ? "conda deactivate" : "deactivate"
    }

    public var kindLabel: String {
        kind == .conda ? "conda environment" : "Python virtual environment"
    }

    public static func detect(in variables: [String: String]) -> ActiveEnvironment? {
        if let path = variables["VIRTUAL_ENV"], !path.isEmpty {
            return ActiveEnvironment(kind: .venv, name: venvName(path: path, prompt: variables["VIRTUAL_ENV_PROMPT"]), path: path)
        }
        if let current = variables["CONDA_DEFAULT_ENV"], !current.isEmpty {
            let name = current.contains("/") ? (current as NSString).lastPathComponent : current
            return ActiveEnvironment(kind: .conda, name: name, path: variables["CONDA_PREFIX"] ?? current)
        }
        return nil
    }

    private static func venvName(path: String, prompt: String?) -> String {
        let trimmed = prompt?.trimmingCharacters(in: CharacterSet(charactersIn: "() ").union(.whitespacesAndNewlines)) ?? ""
        if !trimmed.isEmpty { return trimmed }
        let base = (path as NSString).lastPathComponent
        return base.isEmpty ? path : base
    }
}
