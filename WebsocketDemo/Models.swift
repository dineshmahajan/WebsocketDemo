import Foundation

struct ChatMessage {
    enum Role { case incoming, outgoing, system }
    let id = UUID().uuidString
    let role: Role
    let text: String
    let date = Date()

    init(role: Role, text: String) {
        self.role = role
        self.text = text
    }
}
