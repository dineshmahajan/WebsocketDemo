# WebSocketVoiceTextDemo

This bundle contains source files for the **WebSocket Voice & Text Demo** iOS app.
It is *not* a fully generated `.xcodeproj`. To run it:

1. Open Xcode and create a new project: **App** -> iOS -> *App* (UIKit App Delegate) with Swift and Storyboards or SwiftUI disabled.
2. Use the project identifier `com.example.WebSocketVoiceTextDemo` or change `Info.plist` accordingly.
3. Delete the default `ViewController` files and add the Swift files included in this zip into your project.
4. Add `NSMicrophoneUsageDescription` and `NSContactsUsageDescription` keys into your project's Info.plist if not present.
5. In `SceneDelegate` or `AppDelegate` set `window.rootViewController = UINavigationController(rootViewController: ChatViewController())` to start with the chat UI.
6. Update `WebSocketManager.shared.url` to point to your WS server (e.g. `ws://localhost:8080`).

Files included:
- WebSocketManager.swift
- AudioRecorder.swift
- AudioPlayer.swift
- ChatViewController.swift
- CalendarViewController.swift
- ContactPickerHandler.swift
- Models.swift
- Info.plist
- README.md

Notes:
- This demo sends **1-second PCM16LE audio chunks (16000 samples)** as binary frames.
- Server protocol: text messages are JSON strings; control events use `type` field like `contact_show` or `calender_show`.
- For production: use `wss://`, authentication, jitter buffering, and audio codec (e.g., Opus) for bandwidth efficiency.
