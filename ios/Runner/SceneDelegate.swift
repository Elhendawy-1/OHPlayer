import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    if let appDelegate = UIApplication.shared.delegate as? AppDelegate {
      appDelegate.registerSceneWindow(window)
      if let controller = window?.rootViewController as? FlutterViewController {
        appDelegate.configureChannels(for: controller)
      }
      if let shortcutItem = connectionOptions.shortcutItem {
        appDelegate.handleQuickAction(shortcutItem.type)
      }
      if !connectionOptions.urlContexts.isEmpty {
        appDelegate.handleIncomingUrls(connectionOptions.urlContexts.map { $0.url })
      }
    }
  }

  override func sceneWillResignActive(_ scene: UIScene) {
    super.sceneWillResignActive(scene)
    (UIApplication.shared.delegate as? AppDelegate)?
      .handleSceneWillResignActive(window: window)
  }

  override func sceneDidEnterBackground(_ scene: UIScene) {
    super.sceneDidEnterBackground(scene)
    (UIApplication.shared.delegate as? AppDelegate)?
      .handleSceneWillResignActive(window: window)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    (UIApplication.shared.delegate as? AppDelegate)?
      .handleSceneDidBecomeActive(window: window)
  }

  func windowScene(
    _ windowScene: UIWindowScene,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) {
    (UIApplication.shared.delegate as? AppDelegate)?.handleQuickAction(shortcutItem.type)
    completionHandler(true)
  }

  override func scene(
    _ scene: UIScene,
    openURLContexts URLContexts: Set<UIOpenURLContext>
  ) {
    super.scene(scene, openURLContexts: URLContexts)
    if !URLContexts.isEmpty,
       let appDelegate = UIApplication.shared.delegate as? AppDelegate {
      appDelegate.handleIncomingUrls(URLContexts.map { $0.url })
    }
  }
}
