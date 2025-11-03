import Foundation
import ContactsUI
import UIKit

final class ContactPickerHandler: NSObject, CNContactPickerDelegate {
    private weak var presenter: UIViewController?
    var onContactPicked: (([String:Any])->Void)?

    init(presenter: UIViewController) {
        self.presenter = presenter
        super.init()
    }

    func showPicker() {
        let picker = CNContactPickerViewController()
        picker.delegate = self
        presenter?.present(picker, animated: true, completion: nil)
    }

    func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
        let name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
        let phone = contact.phoneNumbers.first?.value.stringValue ?? ""
        let email = contact.emailAddresses.first?.value as String? ?? ""
        let payload: [String:Any] = [
            "type": "contact_selected",
            "name": name,
            "phone": phone,
            "email": email
        ]
        onContactPicked?(payload)
    }

    func contactPickerDidCancel(_ picker: CNContactPickerViewController) { }
}
