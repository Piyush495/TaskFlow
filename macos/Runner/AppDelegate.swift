import Cocoa
import FlutterMacOS

struct MenuBarTask {
  let id: String
  let title: String
  let deadline: String
  let status: String
  let priority: String
}

@main
class AppDelegate: FlutterAppDelegate {
  private var statusItem: NSStatusItem?
  private let popover = NSPopover()
  private let popoverController = TaskPopoverViewController()
  private var stickyWindows: [String: StickyNoteWindow] = [:]
  var menuBarChannel: FlutterMethodChannel?

  override func applicationDidFinishLaunching(_ notification: Notification) {
    super.applicationDidFinishLaunching(notification)
    NSLog("[TaskFlow] applicationDidFinishLaunching — setting up status item")
    configurePopover()
    configureStatusItem()
    NSLog("[TaskFlow] status item created: \(statusItem != nil), button: \(statusItem?.button != nil)")
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  @objc private func openMainWindow() {
    NSApp.activate(ignoringOtherApps: true)

    if let window = mainFlutterWindow {
      window.makeKeyAndOrderFront(nil)
      return
    }

    NSApp.windows.first?.makeKeyAndOrderFront(nil)
  }

  @objc private func quitFromStatusItem() {
    NSApp.terminate(nil)
  }

  private func configureStatusItem() {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    statusItem = item

    if let button = item.button {
      let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
      let image = NSImage(
        systemSymbolName: "checkmark.circle.fill",
        accessibilityDescription: "TaskFlow"
      )?.withSymbolConfiguration(config)

      if let image = image {
        image.isTemplate = true
        button.image = image
        button.imagePosition = .imageOnly
      } else {
        button.title = "TaskFlow"
      }
      button.toolTip = "TaskFlow"
      button.target = self
      button.action = #selector(togglePopover)
    }
  }

  private func configurePopover() {
    popover.behavior = .transient
    popover.contentSize = NSSize(width: 340, height: 420)
    popover.contentViewController = popoverController
    popoverController.onOpenApp = { [weak self] in
      self?.popover.close()
      self?.openMainWindow()
    }
    popoverController.onQuit = { [weak self] in
      self?.quitFromStatusItem()
    }
    popoverController.onFloatOnTop = { [weak self] tasks in
      self?.popover.close()
      self?.showStickyNotes(tasks)
    }
  }

  private func showStickyNotes(_ tasks: [MenuBarTask]) {
    for (_, window) in stickyWindows {
      window.close()
    }
    stickyWindows.removeAll()

    guard !tasks.isEmpty, let screen = NSScreen.main else { return }
    let visibleFrame = screen.visibleFrame
    let noteWidth: CGFloat = 240
    let noteHeight: CGFloat = 150
    var origin = NSPoint(
      x: visibleFrame.maxX - noteWidth - 24,
      y: visibleFrame.maxY - noteHeight - 24
    )

    for task in tasks {
      let window = StickyNoteWindow(task: task, origin: origin) { [weak self] taskId in
        self?.menuBarChannel?.invokeMethod("markTaskDone", arguments: ["id": taskId])
      }
      let key = task.id
      NotificationCenter.default.addObserver(
        forName: NSWindow.willCloseNotification,
        object: window,
        queue: .main
      ) { [weak self] _ in
        self?.stickyWindows.removeValue(forKey: key)
      }
      window.orderFrontRegardless()
      stickyWindows[key] = window
      origin.x -= 24
      origin.y -= 28
      if origin.x < visibleFrame.minX + 24 ||
         origin.y < visibleFrame.minY + noteHeight {
        origin.x = visibleFrame.maxX - noteWidth - 24
        origin.y = visibleFrame.maxY - noteHeight - 24
      }
    }
  }

  private func syncStickyNotes(_ tasks: [MenuBarTask]) {
    guard !stickyWindows.isEmpty else { return }
    let byId = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
    for (id, window) in stickyWindows {
      if let task = byId[id] {
        window.update(with: task)
      } else {
        window.close()
      }
    }
  }

  func updateMenuBarTasks(_ tasks: [MenuBarTask]) {
    popoverController.updateTasks(tasks)
    syncStickyNotes(tasks)
  }

  @objc private func togglePopover() {
    guard let button = statusItem?.button else { return }

    if popover.isShown {
      popover.close()
    } else {
      popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
      popover.contentViewController?.view.window?.makeKey()
    }
  }
}

class TaskPopoverViewController: NSViewController {
  var onOpenApp: (() -> Void)?
  var onQuit: (() -> Void)?
  var onFloatOnTop: (([MenuBarTask]) -> Void)?

  private let stack = NSStackView()
  private let tasksStack = NSStackView()
  private let emptyLabel = NSTextField(labelWithString: "No upcoming deadlines")
  private var floatButton: NSButton?
  private var currentTasks: [MenuBarTask] = []

  override func loadView() {
    view = NSView(frame: NSRect(x: 0, y: 0, width: 340, height: 420))
    view.wantsLayer = true
    view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    buildLayout()
  }

  func updateTasks(_ tasks: [MenuBarTask]) {
    currentTasks = tasks
    tasksStack.arrangedSubviews.forEach { view in
      tasksStack.removeArrangedSubview(view)
      view.removeFromSuperview()
    }

    emptyLabel.isHidden = !tasks.isEmpty
    floatButton?.isEnabled = !tasks.isEmpty

    for task in tasks {
      tasksStack.addArrangedSubview(TaskPopoverRow(task: task))
    }
  }

  private func buildLayout() {
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 14
    stack.translatesAutoresizingMaskIntoConstraints = false

    let title = NSTextField(labelWithString: "Upcoming Tasks")
    title.font = .systemFont(ofSize: 18, weight: .bold)
    title.textColor = .labelColor

    let subtitle = NSTextField(labelWithString: "Deadlines you still need to finish")
    subtitle.font = .systemFont(ofSize: 12, weight: .regular)
    subtitle.textColor = .secondaryLabelColor

    tasksStack.orientation = .vertical
    tasksStack.alignment = .leading
    tasksStack.spacing = 8
    tasksStack.translatesAutoresizingMaskIntoConstraints = false

    emptyLabel.font = .systemFont(ofSize: 14, weight: .medium)
    emptyLabel.textColor = .secondaryLabelColor

    let openButton = NSButton(title: "Open TaskFlow", target: self, action: #selector(openApp))
    openButton.bezelStyle = .rounded

    let quitButton = NSButton(title: "Quit", target: self, action: #selector(quitApp))
    quitButton.bezelStyle = .rounded

    let actions = NSStackView(views: [openButton, quitButton])
    actions.orientation = .horizontal
    actions.alignment = .centerY
    actions.spacing = 8

    let float = NSButton(title: "Float on top", target: self, action: #selector(floatOnTop))
    float.bezelStyle = .rounded
    float.controlSize = .large
    float.keyEquivalent = "\r"
    float.translatesAutoresizingMaskIntoConstraints = false
    floatButton = float

    view.addSubview(stack)
    stack.addArrangedSubview(title)
    stack.addArrangedSubview(subtitle)
    stack.addArrangedSubview(tasksStack)
    stack.addArrangedSubview(emptyLabel)
    stack.addArrangedSubview(NSView())
    stack.addArrangedSubview(float)
    stack.addArrangedSubview(actions)

    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
      stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
      stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 18),
      stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -16),
      tasksStack.widthAnchor.constraint(equalTo: stack.widthAnchor),
      float.widthAnchor.constraint(equalTo: stack.widthAnchor),
    ])
  }

  @objc private func openApp() {
    onOpenApp?()
  }

  @objc private func quitApp() {
    onQuit?()
  }

  @objc private func floatOnTop() {
    onFloatOnTop?(currentTasks)
  }
}

class TaskPopoverRow: NSView {
  init(task: MenuBarTask) {
    super.init(frame: .zero)
    wantsLayer = true
    layer?.cornerRadius = 8
    layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor

    let title = NSTextField(labelWithString: task.title)
    title.font = .systemFont(ofSize: 13, weight: .semibold)
    title.textColor = .labelColor
    title.lineBreakMode = .byTruncatingTail
    title.maximumNumberOfLines = 1

    let priorityChip = TaskPopoverRow.makePriorityChip(priority: task.priority)

    let topRow = NSStackView(views: [title, priorityChip])
    topRow.orientation = .horizontal
    topRow.alignment = .centerY
    topRow.spacing = 8
    topRow.distribution = .fill
    title.setContentHuggingPriority(.defaultLow, for: .horizontal)
    priorityChip.setContentHuggingPriority(.required, for: .horizontal)
    priorityChip.setContentCompressionResistancePriority(.required, for: .horizontal)

    let time = NSTextField(labelWithString: task.deadline)
    time.font = .systemFont(ofSize: 12, weight: .regular)
    time.textColor = .secondaryLabelColor

    let content = NSStackView(views: [topRow, time])
    content.orientation = .vertical
    content.alignment = .leading
    content.spacing = 4
    content.translatesAutoresizingMaskIntoConstraints = false

    addSubview(content)

    NSLayoutConstraint.activate([
      heightAnchor.constraint(greaterThanOrEqualToConstant: 58),
      content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
      content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
      content.topAnchor.constraint(equalTo: topAnchor, constant: 9),
      content.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -9),
      widthAnchor.constraint(equalToConstant: 304),
      topRow.widthAnchor.constraint(equalTo: content.widthAnchor),
    ])
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  static func makePriorityChip(priority: String) -> NSView {
    let label: String
    let bg: NSColor
    let fg: NSColor
    switch priority.lowercased() {
    case "extreme":
      label = "Extreme"
      bg = NSColor.systemRed.withAlphaComponent(0.18)
      fg = NSColor.systemRed
    case "low":
      label = "Low"
      bg = NSColor.systemGreen.withAlphaComponent(0.18)
      fg = NSColor.systemGreen
    default:
      label = "Moderate"
      bg = NSColor.systemBlue.withAlphaComponent(0.18)
      fg = NSColor.systemBlue
    }

    let text = NSTextField(labelWithString: label)
    text.font = .systemFont(ofSize: 11, weight: .semibold)
    text.textColor = fg
    text.translatesAutoresizingMaskIntoConstraints = false

    let chip = NSView()
    chip.wantsLayer = true
    chip.layer?.backgroundColor = bg.cgColor
    chip.layer?.cornerRadius = 6
    chip.translatesAutoresizingMaskIntoConstraints = false
    chip.addSubview(text)

    NSLayoutConstraint.activate([
      text.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 8),
      text.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -8),
      text.topAnchor.constraint(equalTo: chip.topAnchor, constant: 3),
      text.bottomAnchor.constraint(equalTo: chip.bottomAnchor, constant: -3),
    ])

    return chip
  }
}

class WrappingLabel: NSTextField {
  override func layout() {
    super.layout()
    if preferredMaxLayoutWidth != bounds.width {
      preferredMaxLayoutWidth = bounds.width
      super.layout()
    }
  }
}

class StickyNoteWindow: NSPanel {
  private let titleLabel = WrappingLabel(labelWithString: "")
  private let deadlineLabel = NSTextField(labelWithString: "")
  private let statusLabel = NSTextField(labelWithString: "")
  private let metaRow = NSStackView()
  private var priorityChip: NSView
  private let doneButton = NSButton()
  private let taskId: String
  private let onMarkDone: ((String) -> Void)?

  init(task: MenuBarTask, origin: NSPoint, onMarkDone: ((String) -> Void)? = nil) {
    self.priorityChip = TaskPopoverRow.makePriorityChip(priority: task.priority)
    self.taskId = task.id
    self.onMarkDone = onMarkDone
    let size = NSSize(width: 240, height: 150)
    let frame = NSRect(origin: origin, size: size)
    super.init(
      contentRect: frame,
      styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel],
      backing: .buffered,
      defer: false
    )
    self.title = "TaskFlow"
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.level = .floating
    self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    self.hasShadow = true
    self.isFloatingPanel = true
    self.isReleasedWhenClosed = false
    self.isMovableByWindowBackground = true
    self.hidesOnDeactivate = false
    self.minSize = NSSize(width: 180, height: 110)
    self.maxSize = NSSize(width: 600, height: 600)

    let noteColor = NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.74, alpha: 1.0)
    self.backgroundColor = noteColor

    let content = NSView()
    content.wantsLayer = true
    content.layer?.backgroundColor = noteColor.cgColor

    titleLabel.font = .systemFont(ofSize: 14, weight: .bold)
    titleLabel.textColor = NSColor(calibratedRed: 0.18, green: 0.14, blue: 0.05, alpha: 1.0)
    titleLabel.maximumNumberOfLines = 0
    titleLabel.lineBreakMode = .byWordWrapping
    titleLabel.cell?.wraps = true
    titleLabel.cell?.isScrollable = false
    titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

    let circleConfig = NSImage.SymbolConfiguration(pointSize: 16, weight: .regular)
    let circleImage = NSImage(
      systemSymbolName: "circle",
      accessibilityDescription: "Mark task done"
    )?.withSymbolConfiguration(circleConfig)
    doneButton.image = circleImage
    doneButton.imagePosition = .imageOnly
    doneButton.isBordered = false
    doneButton.bezelStyle = .regularSquare
    doneButton.contentTintColor = NSColor(
      calibratedRed: 0.36, green: 0.30, blue: 0.18, alpha: 1.0
    )
    doneButton.toolTip = "Mark as done"
    doneButton.target = self
    doneButton.action = #selector(handleDoneClicked)
    doneButton.translatesAutoresizingMaskIntoConstraints = false
    doneButton.setContentHuggingPriority(.required, for: .horizontal)
    doneButton.setContentCompressionResistancePriority(.required, for: .horizontal)

    let titleRow = NSStackView(views: [doneButton, titleLabel])
    titleRow.orientation = .horizontal
    titleRow.alignment = .top
    titleRow.spacing = 8
    titleRow.distribution = .fill

    deadlineLabel.font = .systemFont(ofSize: 12, weight: .regular)
    deadlineLabel.textColor = NSColor(calibratedRed: 0.36, green: 0.30, blue: 0.18, alpha: 1.0)

    statusLabel.font = .systemFont(ofSize: 11, weight: .semibold)

    metaRow.orientation = .horizontal
    metaRow.alignment = .centerY
    metaRow.spacing = 8
    metaRow.setViews([statusLabel, priorityChip], in: .leading)

    let stack = NSStackView(views: [titleRow, deadlineLabel, metaRow])
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 6
    stack.distribution = .fill
    stack.translatesAutoresizingMaskIntoConstraints = false

    content.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 14),
      stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -14),
      stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 8),
      stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -10),
      titleRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
    ])

    self.contentView = content
    update(with: task)
  }

  func update(with task: MenuBarTask) {
    titleLabel.stringValue = task.title
    titleLabel.preferredMaxLayoutWidth = titleLabel.bounds.width
    deadlineLabel.stringValue = task.deadline
    statusLabel.stringValue = task.status
    statusLabel.textColor = task.status.lowercased().contains("overdue")
      ? .systemRed
      : NSColor(calibratedRed: 0.20, green: 0.16, blue: 0.06, alpha: 1.0)

    let newChip = TaskPopoverRow.makePriorityChip(priority: task.priority)
    metaRow.setViews([statusLabel, newChip], in: .leading)
    priorityChip = newChip
    contentView?.needsLayout = true
  }

  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }

  @objc private func handleDoneClicked() {
    onMarkDone?(taskId)
    close()
  }
}
