import Foundation

public struct MLXChatExample: Codable, Sendable {
    public struct Message: Codable, Sendable {
        public let role: String
        public let content: String

        public init(role: String, content: String) {
            self.role = role
            self.content = content
        }
    }

    public let messages: [Message]

    public init(messages: [Message]) {
        self.messages = messages
    }
}
