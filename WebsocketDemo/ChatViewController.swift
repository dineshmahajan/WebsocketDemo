import UIKit
import AVFoundation
import ContactsUI

final class ChatViewController: UIViewController, UITableViewDataSource {
//    private let tableView = UITableView()
//    private let inputBar = UIView()
//    private let textField = UITextField()
//    private let sendButton = UIButton(type: .system)
//    private let audioButton = UIButton(type: .system)

    @IBOutlet weak var inputBar: UIView!
    
    @IBOutlet weak var textField: UITextField!
    
    @IBOutlet weak var contactButton: UIButton!
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var audioButton: UIButton!
    @IBOutlet weak var sendButton: UIButton!
    private var messages: [ChatMessage] = []

    private let ws = WebSocketManager.shared
    private let recorder = AudioRecorder()
    private let player = AudioPlayer()
    private var contactHandler: ContactPickerHandler?

    private var isRecording = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Chat"
        view.backgroundColor = .systemBackground
//        setupTable()
//        setupInputBar()
        setupWebSocket()
        try? player.start()
        contactHandler = ContactPickerHandler(presenter: self)
        contactHandler?.onContactPicked = { [weak self] payload in
            self?.ws.sendJSON(payload)
            self?.appendSystem("Sent contact to server")
        }
    }

    private func setupTable() {
        var frame = view.bounds
        frame.size.height -= 150
        tableView.frame = frame
        tableView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tableView.dataSource = self
        view.addSubview(tableView)
    }

    private func setupInputBar() {
        inputBar.translatesAutoresizingMaskIntoConstraints = false
        textField.borderStyle = .roundedRect
        textField.placeholder = "Type message..."
        sendButton.setTitle("Send", for: .normal)
        sendButton.addTarget(self, action: #selector(sendText), for: .touchUpInside)
        audioButton.setTitle("Start Mic", for: .normal)
        audioButton.addTarget(self, action: #selector(toggleMic), for: .touchUpInside)

        inputBar.addSubview(textField)
        inputBar.addSubview(sendButton)
        inputBar.addSubview(audioButton)
        let frame = CGRect(x: 0, y: view.bounds.size.height - 150, width: view.bounds.size.width, height: 150)
        inputBar.frame = frame
        view.addSubview(inputBar)
        

//        NSLayoutConstraint.activate([
//            inputBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
//            inputBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
//            inputBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
//            inputBar.heightAnchor.constraint(equalToConstant: 56),
//
//            textField.leadingAnchor.constraint(equalTo: inputBar.leadingAnchor, constant: 8),
//            textField.centerYAnchor.constraint(equalTo: inputBar.centerYAnchor),
//            sendButton.leadingAnchor.constraint(equalTo: textField.trailingAnchor, constant: 8),
//            sendButton.trailingAnchor.constraint(equalTo: audioButton.leadingAnchor, constant: -8),
//            audioButton.trailingAnchor.constraint(equalTo: inputBar.trailingAnchor, constant: -8),
//            textField.heightAnchor.constraint(equalToConstant: 36),
//            sendButton.widthAnchor.constraint(equalToConstant: 60),
//            audioButton.widthAnchor.constraint(equalToConstant: 90)
//        ])
    }

    private func setupWebSocket() {
        ws.onConnect = { [weak self] in self?.appendSystem("Connected") }
        ws.onDisconnect = { [weak self] err in self?.appendSystem("Disconnected: \(err?.localizedDescription ?? "")") }
        ws.onText = { [weak self] t in self?.appendIncoming(t) }
        ws.onJSON = { [weak self] json in self?.handleJSON(json) }
        ws.onBinary = { [weak self] data in
            self?.appendSystem("Audio in: \(data.count) bytes")
            self?.player.playChunk(data)
        }
        ws.connect()
    }

    // MARK: actions
    @IBAction func sendText(_ sender: Any) {
   
        guard let txt = textField.text, !txt.isEmpty else { return }
        ws.sendText(txt)
        appendOutgoing(txt)
        textField.text = ""
    }
    @IBAction func openContact(_ sender: Any) {
        self.contactHandler?.showPicker()
    }
    @IBAction func toggleMic(_ sender: Any) {
        if !isRecording {
            AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
                guard granted else { self?.appendSystem("Mic permission denied"); return }
                do {
                    try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker])
                    try AVAudioSession.sharedInstance().setActive(true)
                    try self?.recorder.start()
                    self?.recorder.onChunkCaptured = { [weak self] data in
                        self?.ws.sendBinary(data)
                        self?.appendSystem("Sent audio chunk: \(data.count) bytes")
                    }
                    DispatchQueue.main.async {
                        self?.isRecording = true
                        self?.audioButton.setTitle("Stop Mic", for: .normal)
                    }
                } catch {
                    self?.appendSystem("Audio start error: \(error)")
                }
            }
        } else {
            recorder.stop()
            try? AVAudioSession.sharedInstance().setActive(false)
            isRecording = false
            audioButton.setTitle("Start Mic", for: .normal)
            appendSystem("Stopped mic")
        }
    }

    // MARK: WebSocket JSON handling
    private func handleJSON(_ json: [String: Any]) {
        
        print("JSON:", json)
        // Get the ui_flags dictionary
        guard let uiFlags = json["ui_flags"] as? [String: Any] else { return }
        
        // Check for contact_show
        if let contactShow = uiFlags["contact_show"] as? Int, contactShow == 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                self?.contactButton.isHidden = false
            }
        }
        
        // Check for calendar_show (handle different spellings)
        if let calendarShow = uiFlags["calendar_show"] as? Int, calendarShow == 1 || uiFlags["calender_show"] as? Int == 1 {
            if let arr = json["data"] as? [[String: Any]] {
                let events = arr.compactMap { item -> (String, String)? in
                    guard let t = item["title"] as? String, let d = item["date"] as? String else { return nil }
                    return (t, d)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0){ [weak self] in
                    let vc = CalendarViewController(events: events)
                    self?.navigationController?.pushViewController(vc, animated: true)
                }
            }
        }
    }


    // MARK: table datasource
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { messages.count }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let msg = messages[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "m") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "m")
        cell.textLabel?.text = msg.text
        cell.detailTextLabel?.text = DateFormatter.localizedString(from: msg.date, dateStyle: .none, timeStyle: .short)
        switch msg.role {
        case .incoming: cell.textLabel?.textAlignment = .left
        case .outgoing: cell.textLabel?.textAlignment = .right
        case .system: cell.textLabel?.textAlignment = .center
        }
        return cell
    }

    // MARK: helpers
    private func appendIncoming(_ text: String) {
        messages.append(ChatMessage(role: .incoming, text: text))
        tableView.reloadData()
        scrollToBottom()
    }
    private func appendOutgoing(_ text: String) {
        messages.append(ChatMessage(role: .outgoing, text: text))
        tableView.reloadData()
        scrollToBottom()
    }
    private func appendSystem(_ text: String) {
        messages.append(ChatMessage(role: .system, text: text))
        tableView.reloadData()
        scrollToBottom()
    }
    private func scrollToBottom() {
        guard messages.count > 0 else { return }
        let ip = IndexPath(row: messages.count-1, section: 0)
        tableView.scrollToRow(at: ip, at: .bottom, animated: true)
    }
}
