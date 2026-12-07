import Foundation
import Testing
@testable import TurmCore

struct ActiveEnvironmentTests {
    @Test func noVariablesMeansNoEnvironment() {
        #expect(ActiveEnvironment.detect(in: ["PATH": "/usr/bin"]) == nil)
        #expect(ActiveEnvironment.detect(in: ["VIRTUAL_ENV": "", "CONDA_DEFAULT_ENV": ""]) == nil)
    }

    @Test func venvNameFallsBackToTheFolderName() {
        let found = ActiveEnvironment.detect(in: ["VIRTUAL_ENV": "/work/app/.venv"])
        #expect(found == ActiveEnvironment(kind: .venv, name: ".venv", path: "/work/app/.venv"))
    }

    @Test func venvPromptWinsAndLosesItsBrackets() {
        let plain = ActiveEnvironment.detect(in: ["VIRTUAL_ENV": "/work/app/.venv", "VIRTUAL_ENV_PROMPT": "app"])
        #expect(plain?.name == "app")
        let bracketed = ActiveEnvironment.detect(in: ["VIRTUAL_ENV": "/work/app/.venv", "VIRTUAL_ENV_PROMPT": "(app) "])
        #expect(bracketed?.name == "app")
        let blank = ActiveEnvironment.detect(in: ["VIRTUAL_ENV": "/work/app/venv", "VIRTUAL_ENV_PROMPT": "  "])
        #expect(blank?.name == "venv")
    }

    @Test func condaUsesTheEnvironmentNameOrFolder() {
        let named = ActiveEnvironment.detect(in: ["CONDA_DEFAULT_ENV": "ml", "CONDA_PREFIX": "/opt/conda/envs/ml"])
        #expect(named == ActiveEnvironment(kind: .conda, name: "ml", path: "/opt/conda/envs/ml"))
        let prefixed = ActiveEnvironment.detect(in: ["CONDA_DEFAULT_ENV": "/work/app/env"])
        #expect(prefixed == ActiveEnvironment(kind: .conda, name: "env", path: "/work/app/env"))
    }

    @Test func venvWinsOverCondaBase() {
        let found = ActiveEnvironment.detect(in: ["VIRTUAL_ENV": "/work/app/.venv", "CONDA_DEFAULT_ENV": "base", "CONDA_PREFIX": "/opt/conda"])
        #expect(found?.kind == .venv)
    }

    @Test func deactivateCommandMatchesTheKind() {
        #expect(ActiveEnvironment(kind: .venv, name: "a", path: "/a").deactivateCommand == "deactivate")
        #expect(ActiveEnvironment(kind: .conda, name: "a", path: "/a").deactivateCommand == "conda deactivate")
    }

    @Test func summaryCarriesTheEnvironmentAndOldSummariesStillDecode() throws {
        let environment = ActiveEnvironment(kind: .venv, name: ".venv", path: "/work/app/.venv")
        let summary = SessionSummary(id: UUID(), title: "t", location: "l", phase: .ready, environment: environment)
        let decoded = try JSONDecoder().decode(SessionSummary.self, from: JSONEncoder().encode(summary))
        #expect(decoded.environment == environment)
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(summary)) as? [String: Any])
        object.removeValue(forKey: "environment")
        let old = try JSONDecoder().decode(SessionSummary.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.environment == nil)
    }
}
