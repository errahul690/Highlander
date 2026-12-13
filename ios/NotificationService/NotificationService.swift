import Foundation
import Security
import UserNotifications

// Acknowledge receipt without starting Flutter. Credentials remain in the
// Keychain group shared with Runner; every acknowledgement is authenticated.
final class NotificationService: UNNotificationServiceExtension {
  private let lock = NSLock()
  private var handler: ((UNNotificationContent) -> Void)?
  private var content: UNNotificationContent?
  private var task: URLSessionDataTask?

  override func didReceive(
    _ request: UNNotificationRequest,
    withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
  ) {
    handler = contentHandler
    content = request.content
    guard let raw = request.content.userInfo["payload"] as? String,
          let data = raw.data(using: .utf8),
          let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          ["chat", "room"].contains(payload["kind"] as? String ?? ""),
          let messageID = payload["messageId"] as? String,
          let recipient = payload["recipientEmail"] as? String else {
      finish()
      return
    }
    guard let sessionData = keychain("highlanders.session.v1"),
          let session = try? JSONSerialization.jsonObject(with: sessionData) as? [String: Any],
          let token = session["token"] as? String, !token.isEmpty,
          let email = session["email"] as? String,
          email.lowercased() == recipient.lowercased() else {
      if let redacted = request.content.mutableCopy() as? UNMutableNotificationContent {
        redacted.title = "Highlanders"
        redacted.subtitle = ""
        redacted.body = "Open the app to check your messages."
        redacted.categoryIdentifier = ""
        redacted.userInfo = [:]
        redacted.attachments = []
        content = redacted
      }
      finish()
      return
    }
    guard let baseData = keychain("highlanders.push.api-base.v1"),
          let base = String(data: baseData, encoding: .utf8),
          let url = URL(string: base + "/api/community/notification-actions"),
          url.scheme == "https", url.host?.isEmpty == false, url.user == nil else {
      finish()
      return
    }
    var receipt = URLRequest(url: url)
    receipt.httpMethod = "POST"
    receipt.timeoutInterval = 8
    receipt.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    receipt.setValue("application/json", forHTTPHeaderField: "Content-Type")
    receipt.httpBody = try? JSONSerialization.data(withJSONObject: [
      "messageId": messageID, "action": "delivered",
    ])
    task = URLSession.shared.dataTask(with: receipt) { [weak self] _, _, _ in
      self?.finish()
    }
    task?.resume()
  }

  private func keychain(_ key: String) -> Data? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "flutter_secure_storage_service",
      kSecAttrAccount as String: key,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var result: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
    return result as? Data
  }

  private func finish() {
    lock.lock()
    let completion = handler
    let deliveredContent = content
    handler = nil
    lock.unlock()
    guard let completion = completion, let deliveredContent = deliveredContent else { return }
    task?.cancel()
    completion(deliveredContent)
  }

  override func serviceExtensionTimeWillExpire() {
    finish()
  }
}
