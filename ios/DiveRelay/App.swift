import UIKit

@main
final class App: UIResponder, UIApplicationDelegate {}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private let controller = RelayController()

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
        controller.disconnect("已停止接收画面。请在 Mac 确认 Skydive 已停止监听。")
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        controller.resume()
    }
}
