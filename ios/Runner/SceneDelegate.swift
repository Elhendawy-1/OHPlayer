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
      if let urlContext = connectionOptions.urlContexts.first {
        _ = appDelegate.handleIncomingUrl(urlContext.url)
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

  override func scene(
    _ scene: UIScene,
    openURLContexts URLContexts: Set<UIOpenURLContext>
  ) {
    super.scene(scene, openURLContexts: URLContexts)
    if let urlContext = URLContexts.first,
       let appDelegate = UIApplication.shared.delegate as? AppDelegate {
      _ = appDelegate.handleIncomingUrl(urlContext.url)
    }
  }
}
