import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    configureMenuBarTaskChannel(flutterViewController: flutterViewController)

    super.awakeFromNib()
  }

  private func configureMenuBarTaskChannel(flutterViewController: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "taskflow/menu_bar_tasks",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )

    if let appDelegate = NSApp.delegate as? AppDelegate {
      appDelegate.menuBarChannel = channel
    }

    channel.setMethodCallHandler { call, result in
      guard call.method == "setUpcomingTasks" else {
        result(FlutterMethodNotImplemented)
        return
      }

      let rawTasks = call.arguments as? [[String: Any]] ?? []
      let tasks = rawTasks.map { item in
        MenuBarTask(
          id: item["id"] as? String ?? "",
          title: item["title"] as? String ?? "Untitled task",
          deadline: item["deadline"] as? String ?? "No deadline",
          status: item["status"] as? String ?? "",
          priority: item["priority"] as? String ?? "moderate"
        )
      }

      if let appDelegate = NSApp.delegate as? AppDelegate {
        appDelegate.updateMenuBarTasks(tasks)
      }
      result(nil)
    }
  }
}
