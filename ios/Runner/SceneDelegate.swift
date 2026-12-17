import Flutter
import UIKit
import WidgetKit

class SceneDelegate: FlutterSceneDelegate {
  // Scene 방식에서는 AppDelegate.applicationDidBecomeActive가 호출되지 않는다.
  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    WidgetCenter.shared.reloadAllTimelines()
  }
}
