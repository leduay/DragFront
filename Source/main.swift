import AppKit
import ApplicationServices
import ServiceManagement

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
    return value
}

func axElement(_ value: CFTypeRef?) -> AXUIElement? {
    guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    return (value as! AXUIElement)
}

struct Target: Equatable {
    let pid: pid_t
    let window: AXUIElement?
    let dock: Bool

    static func == (lhs: Self, rhs: Self) -> Bool {
        guard lhs.pid == rhs.pid && lhs.dock == rhs.dock else { return false }
        switch (lhs.window, rhs.window) {
        case let (a?, b?): return CFEqual(a, b)
        case (nil, nil): return true
        default: return false
        }
    }
}

final class DragFront: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let board = NSPasteboard(name: .drag)
    let system = AXUIElementCreateSystemWide()
    var gate: DragGate!
    var hover = HoverDelay<Target>()
    var timer: Timer?
    var globalMonitor: Any?
    var localMonitor: Any?
    var nextTick: TimeInterval = 0
    var settingsWindow: NSWindow?
    var statusLabel: NSTextField?
    var enabledButton: NSButton?
    var loginButton: NSButton?
    var item: NSStatusItem!
    var enabled = false
    var delay = 0.18
    var includeDock = true
    var activations = 0
    var lastResult = "Sin activaciones"

    func applicationDidFinishLaunching(_ notification: Notification) {
        gate = DragGate(revision: board.changeCount)
        AXUIElementSetMessagingTimeout(system, 0.05)
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "DF ⏸"
        if let stored = UserDefaults.standard.object(forKey: "delay") as? Double { delay = stored }
        if UserDefaults.standard.object(forKey: "includeDock") != nil {
            includeDock = UserDefaults.standard.bool(forKey: "includeDock")
        }
        let wasEnabled = UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true
        enabled = wasEnabled && AXIsProcessTrusted()
        configureMonitoring()
        rebuildMenu()
        if !UserDefaults.standard.bool(forKey: "hasShownV02") {
            showSettings()
            UserDefaults.standard.set(true, forKey: "hasShownV02")
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(suspend), name: NSWorkspace.willSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(suspend), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
    }

    func entry(_ menu: NSMenu, _ title: String, _ action: Selector?, tag: Int = 0, checked: Bool? = nil) {
        let row = NSMenuItem(title: title, action: action, keyEquivalent: "")
        row.target = self
        row.tag = tag
        if let checked { row.state = checked ? .on : .off }
        menu.addItem(row)
    }

    func rebuildMenu() {
        let menu = NSMenu()
        menu.delegate = self
        entry(menu, "DragFront 0.2", nil)
        entry(menu, enabled ? "Pausar" : "Activar", #selector(toggle))
        entry(menu, "Abrir permisos de Accesibilidad…", #selector(permissions))
        entry(menu, "Iniciar al entrar en mi sesión", #selector(toggleLogin), checked: SMAppService.mainApp.status == .enabled)
        if SMAppService.mainApp.status == .requiresApproval {
            entry(menu, "Autorizar inicio en Ajustes del Sistema…", #selector(loginSettings))
        }
        entry(menu, "Ajustes y diagnóstico…", #selector(showSettings))
        menu.addItem(.separator())
        entry(menu, "Íconos de apps abiertas en el Dock", #selector(dock), checked: includeDock)
        let delays = NSMenu()
        for ms in [80, 120, 180, 300, 500] {
            entry(delays, "\(ms) ms", #selector(setDelay(_:)), tag: ms, checked: Int((delay * 1000).rounded()) == ms)
        }
        let parent = NSMenuItem(title: "Espera: \(Int((delay * 1000).rounded())) ms", action: nil, keyEquivalent: "")
        parent.submenu = delays
        menu.addItem(parent)
        menu.addItem(.separator())
        entry(menu, "Activaciones solicitadas: \(activations)", nil)
        entry(menu, lastResult, nil)
        entry(menu, "Soltar o Esc cancela la espera", nil)
        entry(menu, "Salir", #selector(quit))
        item.menu = menu
    }

    @objc func permissions() {
        // Called only by an explicit menu action. macOS handles the permission grant.
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    @objc func toggle() {
        if !enabled && !AXIsProcessTrusted() {
            lastResult = "Falta permiso de Accesibilidad"
            rebuildMenu()
            return
        }
        enabled.toggle()
        UserDefaults.standard.set(enabled, forKey: "enabled")
        gate = DragGate(revision: board.changeCount)
        hover.reset()
        configureMonitoring()
        rebuildMenu()
        refreshSettings()
    }
    @objc func dock() { includeDock.toggle(); UserDefaults.standard.set(includeDock, forKey: "includeDock"); hover.reset(); rebuildMenu() }
    @objc func setDelay(_ sender: NSMenuItem) { delay = Double(sender.tag) / 1000; UserDefaults.standard.set(delay, forKey: "delay"); hover.reset(); rebuildMenu() }
    @objc func quit() { NSApp.terminate(nil) }

    func menuWillOpen(_ menu: NSMenu) {
        let login = menu.items.first { $0.action == #selector(toggleLogin) }
        let status = SMAppService.mainApp.status
        login?.state = status == .enabled ? .on : (status == .requiresApproval ? .mixed : .off)
        refreshSettings()
    }

    @objc func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try service.register()
            }
            lastResult = service.status == .enabled ? "Inicio de sesión activado" : "Inicio de sesión desactivado o pendiente"
        } catch {
            lastResult = "No se pudo cambiar el inicio: \(error.localizedDescription)"
        }
        rebuildMenu()
        refreshSettings()
    }

    @objc func loginSettings() { SMAppService.openSystemSettingsLoginItems() }

    @objc func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 510, height: 260), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            window.title = "DragFront · Ajustes"
            window.isReleasedWhenClosed = false
            let view = window.contentView!
            let title = NSTextField(labelWithString: "DragFront 0.2")
            title.font = .boldSystemFont(ofSize: 20)
            title.frame = NSRect(x: 24, y: 210, width: 450, height: 28)
            view.addSubview(title)
            let enable = NSButton(checkboxWithTitle: "Activar arrastre rápido desde el Dock", target: self, action: #selector(toggle))
            enable.frame = NSRect(x: 24, y: 170, width: 460, height: 24)
            view.addSubview(enable); enabledButton = enable
            let login = NSButton(checkboxWithTitle: "Iniciar al entrar en mi sesión", target: self, action: #selector(toggleLogin))
            login.frame = NSRect(x: 24, y: 130, width: 460, height: 24)
            view.addSubview(login); loginButton = login
            let status = NSTextField(wrappingLabelWithString: "")
            status.frame = NSRect(x: 24, y: 45, width: 460, height: 72)
            view.addSubview(status); statusLabel = status
            let permission = NSButton(title: "Permiso de Accesibilidad…", target: self, action: #selector(permissions))
            permission.frame = NSRect(x: 24, y: 10, width: 235, height: 28)
            view.addSubview(permission)
            settingsWindow = window
            window.center()
        }
        refreshSettings()
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { showSettings(); return true }

    func refreshSettings() {
        enabledButton?.state = enabled ? .on : .off
        let status = SMAppService.mainApp.status
        loginButton?.state = status == .enabled ? .on : (status == .requiresApproval ? .mixed : .off)
        statusLabel?.stringValue = "\(enabled ? "Activo" : "Pausado") · \(timer == nil ? "Sin temporizador en reposo" : "Comprobando arrastre cada 25 ms")\nInicio de sesión: \(status == .enabled ? "activado" : (status == .requiresApproval ? "requiere autorización en macOS" : "desactivado"))\n\(lastResult)"
    }

    func configureMonitoring() {
        stopDrag()
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor); self.globalMonitor = nil }
        if let localMonitor { NSEvent.removeMonitor(localMonitor); self.localMonitor = nil }
        item.button?.title = enabled ? "DF" : "DF ⏸"
        guard enabled else { return }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in self?.mouseEvent(event) }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in self?.mouseEvent(event); return event }
        if globalMonitor == nil {
            enabled = false
            lastResult = "No se pudo observar el mouse; reactivar tras revisar permisos"
            item.button?.title = "DF ⏸"
        }
    }

    func mouseEvent(_ event: NSEvent) {
        guard enabled else { return }
        switch event.type {
        case .leftMouseDown:
            stopDrag()
            gate = DragGate(revision: board.changeCount)
        case .leftMouseDragged:
            if timer == nil {
                guard AXIsProcessTrusted() else { disableAfterPermissionLoss(); return }
                nextTick = 0
                let timer = Timer(timeInterval: 0.025, repeats: true) { [weak self] _ in self?.tick() }
                timer.tolerance = 0.002
                self.timer = timer
                RunLoop.main.add(timer, forMode: .common)
            }
            if ProcessInfo.processInfo.systemUptime >= nextTick { tick() }
        case .leftMouseUp: stopDrag()
        default: break
        }
    }

    @objc func suspend() { stopDrag() }

    func stopDrag() {
        timer?.invalidate()
        timer = nil
        hover.reset()
        if gate != nil { gate = DragGate(revision: board.changeCount) }
    }

    func disableAfterPermissionLoss() {
        enabled = false
        lastResult = "Permiso de Accesibilidad revocado"
        configureMonitoring()
        rebuildMenu()
        refreshSettings()
    }

    func tick() {
        guard enabled else { return }
        let down = CGEventSource.buttonState(.combinedSessionState, button: .left)
        guard down else { stopDrag(); return }
        nextTick = ProcessInfo.processInfo.systemUptime + 0.025
        let escape = CGEventSource.keyState(.combinedSessionState, key: 53)
        let revision = board.changeCount
        let active = gate.update(down: down, revision: revision,
                                 hasTypes: down && !(board.types ?? []).isEmpty, escape: escape)
        guard active, !CGEventSource.buttonState(.combinedSessionState, button: .right) else {
            hover.reset()
            return
        }
        guard let position = CGEvent(source: nil)?.location else { hover.reset(); return }
        let target = targetAt(position)
        if let ready = hover.update(target, now: ProcessInfo.processInfo.systemUptime, delay: delay) {
            // AX calls can take time: recheck the physical drag immediately before acting.
            guard CGEventSource.buttonState(.combinedSessionState, button: .left),
                  !CGEventSource.keyState(.combinedSessionState, key: 53) else { hover.reset(); return }
            guard AXIsProcessTrusted() else { disableAfterPermissionLoss(); return }
            activate(ready)
        }
    }

    func targetAt(_ position: CGPoint) -> Target? {
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(position.x), Float(position.y), &hit) == .success,
              let hit else { return nil }
        var current: AXUIElement? = hit
        for _ in 0..<14 {
            guard let element = current else { break }
            let subrole = attribute(element, kAXSubroleAttribute) as? String
            if subrole == "AXApplicationDockItem" {
                guard includeDock, let value = attribute(element, kAXURLAttribute) else { return nil }
                let url: URL?
                if let converted = value as? URL { url = converted }
                else if let string = value as? String { url = URL(string: string) }
                else { url = nil }
                guard let url, let app = NSWorkspace.shared.runningApplications.first(where: {
                    $0.bundleURL?.standardizedFileURL == url.standardizedFileURL
                }), app.processIdentifier != getpid(), app.activationPolicy == .regular else { return nil }
                return Target(pid: app.processIdentifier, window: nil, dock: true)
            }
            current = axElement(attribute(element, kAXParentAttribute))
        }
        return nil
    }

    func activate(_ target: Target) {
        guard let app = NSRunningApplication(processIdentifier: target.pid) else { return }
        let appAX = AXUIElementCreateApplication(target.pid)
        AXUIElementSetMessagingTimeout(appAX, 0.05)
        let window = target.window
            ?? axElement(attribute(appAX, kAXFocusedWindowAttribute))
            ?? axElement(attribute(appAX, kAXMainWindowAttribute))
            ?? (attribute(appAX, kAXWindowsAttribute) as? [AXUIElement])?.first
        guard let window else { lastResult = "Destino sin ventana accesible"; rebuildMenu(); return }
        if target.dock {
            if app.isHidden { app.unhide() }
            if attribute(window, kAXMinimizedAttribute) as? Bool == true {
                _ = AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            }
        }
        let result = AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        let activated = app.activate(options: [])
        if activated { _ = AXUIElementPerformAction(window, kAXRaiseAction as CFString) }
        activations += 1
        lastResult = result == .success && activated ? "Última solicitud aceptada" : "Destino rechazó alguna acción"
        rebuildMenu()
    }
}

let application = NSApplication.shared
let delegate = DragFront()
application.setActivationPolicy(.accessory)
application.delegate = delegate
application.run()
