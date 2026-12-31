import Foundation
import Testing
@testable import Home

struct SetupAnswerTests {
    private static let words = SetupWords(kind: "jvc_projector", texts: [
        "component.jvc_projector.title": "JVC Projector",
        "component.jvc_projector.config.error.cannot_connect": "Failed to connect",
        "component.jvc_projector.config.abort.already_configured": "Device is already configured",
    ])
    private static let form = """
    {"type": "form", "flow_id": "f", "handler": "jvc_projector", "step_id": "user", "errors": {"base": "cannot_connect"},
     "data_schema": [
       {"type": "string", "name": "host", "required": true},
       {"type": "integer", "name": "port", "required": true, "default": 20554},
       {"type": "string", "name": "password", "required": false, "optional": true, "secret": true}
     ]}
    """

    private func step(_ json: String) throws -> SetupStep {
        try JSONDecoder().decode(SetupAnswer.self, from: Data(json.utf8)).step(in: Self.words)
    }

    @Test func `a form has plain names, and keeps the port out of the way`() throws {
        let step = try step(Self.form)
        let form = try #require(step.form)
        #expect(step.title == "JVC Projector")
        #expect(form.fields.map(\.name) == ["Address", "Port", "Password"])
        #expect(form.fields.map(\.isDetail) == [false, true, false])
        #expect(form.fields[2].kind == .text(isSecret: true))
        #expect(form.problems == ["base": "Failed to connect"])
    }

    @Test func `answers leave out what is empty and turn typed numbers into numbers`() throws {
        let fields = try #require(try step(Self.form).form).fields
        var answers = SetupAnswers(fields)
        #expect(!answers.isComplete(for: fields))
        answers[fields[0]] = " 192.0.2.7 "
        answers[fields[1]] = "20555"
        answers[fields[2]] = ""
        #expect(answers.isComplete(for: fields))
        #expect(answers.message(for: fields) == ["host": "192.0.2.7", "port": .number(20555)])
        answers[fields[1]] = "abc"
        #expect(!answers.isComplete(for: fields))
    }

    @Test func `fields in a section go back in that section`() {
        let field = SetupField(path: ["advanced", "name"], name: "Name", kind: .text(isSecret: false), isRequired: false)
        var answers = SetupAnswers([field])
        #expect(answers.message(for: [field]) == ["advanced": .object([:])])
        answers[field] = "Den"
        #expect(answers.message(for: [field]) == ["advanced": .object(["name": "Den"])])
    }

    @Test func `a setup can end well, or say why it stopped`() throws {
        func end(_ rest: String) throws -> SetupStep.Content {
            try step(#"{"flow_id": "f", "handler": "jvc_projector", \#(rest)}"#).content
        }
        #expect(try end(#""type": "create_entry", "result": {"entry_id": "e"}"#) == .done(entry: "e"))
        #expect(try end(#""type": "abort", "reason": "reconfigure_successful""#) == .done(entry: nil))
        #expect(try end(#""type": "abort", "reason": "already_configured""#) == .known("Device is already configured"))
        #expect(try end(#""type": "abort", "reason": "no_devices""#) == .stopped("No devices"))
        #expect(try end(#""type": "progress""#) == .busy)
        #expect(try end(#""type": "external", "url": "file:///etc/hosts""#) == .stopped("Its sign-in page has no address."))
    }
}
