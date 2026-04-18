import CarPlay
import Foundation

class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var interfaceController: CPInterfaceController?
    private let carPlayWidget = CarPlayWidgetTemplate()

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        self.interfaceController = interfaceController
        let template = carPlayWidget.buildTemplate()
        interfaceController.setRootTemplate(template, animated: true, completion: nil)

        // Listen for toll detection updates
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(tollDetected),
            name: .tollEventDetected,
            object: nil
        )
    }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnect interfaceController: CPInterfaceController
    ) {
        self.interfaceController = nil
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func tollDetected() {
        guard let interfaceController else { return }
        let template = carPlayWidget.buildTemplate()
        interfaceController.setRootTemplate(template, animated: false, completion: nil)
    }
}

extension Notification.Name {
    static let tollEventDetected = Notification.Name("tollEventDetected")
}
