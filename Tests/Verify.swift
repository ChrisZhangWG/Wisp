import PDFKit

@main struct Verify {
    static func main() {
        let text = "A repeated phrase.\nA repeated phrase.\nA hyphen-\nated word.\nThe result was 3.57%."
        let index = Fold(text)
        precondition(index.hits("A repeated phrase").count == 2)
        precondition(index.hits("A hyphenated word").count == 1)
        precondition(index.hits("The result was 3.58%").isEmpty)
        precondition(delta(#"{"choices":[{"delta":{"content":"hello"}}]}"#) == "hello")
        precondition(delta("invalid") == nil)
        let legacy = Data(#"{"marks":[]}"#.utf8)
        precondition((try? JSONDecoder().decode(Record.self, from: legacy)) != nil)
        print("Quote matching, SSE parsing and legacy note decoding passed.")
    }
}
