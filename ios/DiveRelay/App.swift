import UIKit

@main
final class App: UIResponder, UIApplicationDelegate {}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var controller = RelayController()

    func useLanguage(_ code:String) {
        guard code != AppLanguage.selection, let window else {return}
        AppLanguage.choose(code)
        controller=RelayController()
        window.rootViewController=controller
        controller.resume()
    }

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = controller
        self.window = window
        window.makeKeyAndVisible()
    }

    func sceneWillResignActive(_ scene: UIScene) {
        controller.suspend()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        controller.background()
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        controller.disconnect(tr("会话已停止。"))
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        controller.resume()
    }
}
