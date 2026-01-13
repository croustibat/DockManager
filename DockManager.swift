#!/usr/bin/env swift

import Cocoa
import Foundation
import CoreGraphics

// MARK: - DockManager App
// Gère automatiquement le Dock et Cmd+Tab pour qu'ils restent sur l'écran principal

// MARK: - Display Configuration Helper

struct DisplayInfo {
    let displayID: CGDirectDisplayID
    let bounds: CGRect
    let isPrimary: Bool
}

class DisplayManager {

    static func getDisplays() -> [DisplayInfo] {
        var displayCount: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &displayCount)

        var displays = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        CGGetActiveDisplayList(displayCount, &displays, &displayCount)

        let primaryID = CGMainDisplayID()

        return displays.map { displayID in
            let bounds = CGDisplayBounds(displayID)
            return DisplayInfo(
                displayID: displayID,
                bounds: bounds,
                isPrimary: displayID == primaryID
            )
        }
    }

    static func moveDisplay(_ displayID: CGDirectDisplayID, toOrigin origin: CGPoint) -> Bool {
        var config: CGDisplayConfigRef?

        guard CGBeginDisplayConfiguration(&config) == .success else {
            print("❌ Échec CGBeginDisplayConfiguration")
            return false
        }

        guard CGConfigureDisplayOrigin(config, displayID, Int32(origin.x), Int32(origin.y)) == .success else {
            print("❌ Échec CGConfigureDisplayOrigin")
            CGCancelDisplayConfiguration(config)
            return false
        }

        guard CGCompleteDisplayConfiguration(config, .permanently) == .success else {
            print("❌ Échec CGCompleteDisplayConfiguration")
            return false
        }

        print("✅ Display \(displayID) déplacé vers (\(Int(origin.x)), \(Int(origin.y)))")
        return true
    }

    static func printDisplayInfo() {
        print("\n📺 Displays (CoreGraphics):")
        for display in getDisplays() {
            let bounds = display.bounds
            print("  ID \(display.displayID): \(Int(bounds.width))x\(Int(bounds.height)) @ (\(Int(bounds.origin.x)), \(Int(bounds.origin.y))) \(display.isPrimary ? "← PRIMARY" : "")")
        }
    }
}

// Structure pour les informations de trigger du Dock
struct TriggerInfo {
    let point: CGPoint
    let direction: String
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var lastScreenCount: Int = 0
    var isWarping = false
    var savedMousePosition: CGPoint?
    var cmdMonitor: Any?

    // Position préférée du Dock (quand un seul écran)
    var preferredDockPosition: String = "bottom"
    // Position actuelle forcée par l'app (quand écran externe)
    var forcedDockPosition: String? = nil

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        setupObservers()

        // Sauvegarder la position actuelle comme position préférée
        preferredDockPosition = getDockPosition()
        lastScreenCount = NSScreen.screens.count

        print("✅ DockManager démarré")
        print("📍 Position préférée du Dock: \(preferredDockPosition)")
        printScreenInfo()

        // Appliquer les fixes seulement si plusieurs écrans
        if NSScreen.screens.count > 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                self.handleScreenChange()
            }
        }
    }

    func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "display.2", accessibilityDescription: "DockManager")
            button.image?.isTemplate = true
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "🖥️ DockManager", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())

        let activateItem = NSMenuItem(title: "Forcer Dock sur écran principal", action: #selector(activateDockOnPrimary), keyEquivalent: "d")
        activateItem.target = self
        menu.addItem(activateItem)

        menu.addItem(NSMenuItem.separator())

        // Sous-menu position du Dock
        let positionMenu = NSMenu()

        let leftItem = NSMenuItem(title: "Gauche", action: #selector(setDockLeft), keyEquivalent: "")
        leftItem.target = self
        positionMenu.addItem(leftItem)

        let bottomItem = NSMenuItem(title: "Bas", action: #selector(setDockBottom), keyEquivalent: "")
        bottomItem.target = self
        positionMenu.addItem(bottomItem)

        let rightItem = NSMenuItem(title: "Droite", action: #selector(setDockRight), keyEquivalent: "")
        rightItem.target = self
        positionMenu.addItem(rightItem)

        let positionMenuItem = NSMenuItem(title: "Position du Dock", action: nil, keyEquivalent: "")
        positionMenuItem.submenu = positionMenu
        menu.addItem(positionMenuItem)

        menu.addItem(NSMenuItem.separator())

        let debugItem = NSMenuItem(title: "Afficher infos écrans", action: #selector(showScreenDebug), keyEquivalent: "i")
        debugItem.target = self
        menu.addItem(debugItem)

        menu.addItem(NSMenuItem.separator())

        let screenInfoItem = NSMenuItem(title: "Écrans: \(NSScreen.screens.count)", action: nil, keyEquivalent: "")
        screenInfoItem.tag = 101
        menu.addItem(screenInfoItem)

        let dockInfoItem = NSMenuItem(title: "Dock: \(getDockPosition())", action: nil, keyEquivalent: "")
        dockInfoItem.tag = 102
        menu.addItem(dockInfoItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quitter", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc func setDockLeft() {
        setDockPosition("left")
        updateMenuStatus()
    }

    @objc func setDockBottom() {
        setDockPosition("bottom")
        updateMenuStatus()
    }

    @objc func setDockRight() {
        setDockPosition("right")
        updateMenuStatus()
    }

    func setupObservers() {
        lastScreenCount = NSScreen.screens.count

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenConfigurationChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        // Désactivé: la surveillance Cmd interférait avec Cmd+Tab
        // cmdMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
        //     self?.handleModifierFlags(event)
        // }
    }

    // MARK: - Screen Analysis

    func printScreenInfo() {
        print("\n📺 Configuration des écrans:")
        for (index, screen) in NSScreen.screens.enumerated() {
            let frame = screen.frame
            let isPrimary = screen.frame.origin == .zero
            print("  Écran \(index): \(Int(frame.width))x\(Int(frame.height)) @ (\(Int(frame.origin.x)), \(Int(frame.origin.y))) \(isPrimary ? "← PRINCIPAL" : "")")
        }

        if let primary = getPrimaryScreen() {
            let safeTrigger = findSafeDockTriggerPoint(for: primary)
            print("  Point de déclenchement Dock sûr: (\(Int(safeTrigger.x)), \(Int(safeTrigger.y)))")
        }
        print("")
    }

    @objc func showScreenDebug() {
        printScreenInfo()
    }

    func getPrimaryScreen() -> NSScreen? {
        return NSScreen.screens.first { $0.frame.origin == .zero } ?? NSScreen.main
    }

    func getSecondaryScreens() -> [NSScreen] {
        return NSScreen.screens.filter { $0.frame.origin != .zero }
    }

    // MARK: - Safe Dock Trigger Point

    func findSafeDockTriggerPointWithDirection(for primaryScreen: NSScreen) -> TriggerInfo {
        let primaryFrame = primaryScreen.frame
        let dockPosition = getDockPosition()
        let secondaryScreens = getSecondaryScreens()

        // Les coordonnées CGWarpMouseCursorPosition utilisent Quartz (Y=0 en haut)
        // Pour l'écran principal: Y=0 est le haut, Y=height est le bas

        switch dockPosition {
        case "left":
            let safeY = findSafeYOnLeftEdge(primaryFrame: primaryFrame, secondaryScreens: secondaryScreens)
            // Bord gauche en Quartz: X proche de 0
            let point = CGPoint(x: 5, y: safeY)
            return TriggerInfo(point: point, direction: "left")

        case "right":
            let safeY = findSafeYOnRightEdge(primaryFrame: primaryFrame, secondaryScreens: secondaryScreens)
            // Bord droit en Quartz: X proche de maxX
            let point = CGPoint(x: primaryFrame.width - 5, y: safeY)
            return TriggerInfo(point: point, direction: "right")

        default: // bottom
            let safeX = findSafeXOnBottomEdge(primaryFrame: primaryFrame, secondaryScreens: secondaryScreens)
            // Bord bas en Quartz: Y proche de height (car Y=0 est en haut)
            let point = CGPoint(x: safeX, y: primaryFrame.height - 5)
            return TriggerInfo(point: point, direction: "down")
        }
    }

    func findSafeDockTriggerPoint(for primaryScreen: NSScreen) -> CGPoint {
        return findSafeDockTriggerPointWithDirection(for: primaryScreen).point
    }

    func findSafeXOnBottomEdge(primaryFrame: CGRect, secondaryScreens: [NSScreen]) -> CGFloat {
        var occupiedRanges: [(min: CGFloat, max: CGFloat)] = []

        print("  Analyse des écrans secondaires pour le bord bas:")
        for screen in secondaryScreens {
            let frame = screen.frame
            print("    - Écran à origin(\(Int(frame.origin.x)), \(Int(frame.origin.y))), maxY=\(Int(frame.maxY))")

            // Un écran est "en dessous" si son maxY touche ou est proche de minY du principal (Y=0)
            let touchesBottom = (frame.maxY >= primaryFrame.minY - 10 && frame.maxY <= primaryFrame.minY + 10)
                             || (frame.origin.y < primaryFrame.minY && frame.maxY >= primaryFrame.minY - 50)

            if touchesBottom {
                let overlapMinX = max(frame.minX, primaryFrame.minX)
                let overlapMaxX = min(frame.maxX, primaryFrame.maxX)
                if overlapMinX < overlapMaxX {
                    occupiedRanges.append((overlapMinX, overlapMaxX))
                    print("    ⚠️ Zone occupée: X[\(Int(overlapMinX)) - \(Int(overlapMaxX))]")
                }
            }
        }

        if occupiedRanges.isEmpty {
            print("  ✅ Aucun écran en dessous, utilisation du centre")
            return primaryFrame.midX
        }

        let margin: CGFloat = 50
        let leftSafe = primaryFrame.minX + margin
        if !isPointInRanges(leftSafe, ranges: occupiedRanges) {
            print("  ✅ Coin gauche libre: X=\(Int(leftSafe))")
            return leftSafe
        }

        let rightSafe = primaryFrame.maxX - margin
        if !isPointInRanges(rightSafe, ranges: occupiedRanges) {
            print("  ✅ Coin droit libre: X=\(Int(rightSafe))")
            return rightSafe
        }

        for x in stride(from: primaryFrame.minX + 20, to: primaryFrame.maxX - 20, by: 50) {
            if !isPointInRanges(x, ranges: occupiedRanges) {
                print("  ✅ Point libre trouvé: X=\(Int(x))")
                return x
            }
        }

        print("  ⚠️ Fallback: extrême gauche X=\(Int(primaryFrame.minX + 10))")
        return primaryFrame.minX + 10
    }

    func findSafeYOnLeftEdge(primaryFrame: CGRect, secondaryScreens: [NSScreen]) -> CGFloat {
        var occupiedRanges: [(min: CGFloat, max: CGFloat)] = []

        for screen in secondaryScreens {
            let frame = screen.frame
            if abs(frame.maxX - primaryFrame.minX) < 50 {
                let overlapMin = max(frame.minY, primaryFrame.minY)
                let overlapMax = min(frame.maxY, primaryFrame.maxY)
                if overlapMin < overlapMax {
                    occupiedRanges.append((overlapMin, overlapMax))
                }
            }
        }

        if occupiedRanges.isEmpty { return primaryFrame.midY }

        for y in stride(from: primaryFrame.minY + 50, to: primaryFrame.maxY - 50, by: 100) {
            if !isPointInRanges(y, ranges: occupiedRanges) { return y }
        }

        return primaryFrame.minY + 50
    }

    func findSafeYOnRightEdge(primaryFrame: CGRect, secondaryScreens: [NSScreen]) -> CGFloat {
        var occupiedRanges: [(min: CGFloat, max: CGFloat)] = []

        for screen in secondaryScreens {
            let frame = screen.frame
            if abs(frame.minX - primaryFrame.maxX) < 50 {
                let overlapMin = max(frame.minY, primaryFrame.minY)
                let overlapMax = min(frame.maxY, primaryFrame.maxY)
                if overlapMin < overlapMax {
                    occupiedRanges.append((overlapMin, overlapMax))
                }
            }
        }

        if occupiedRanges.isEmpty { return primaryFrame.midY }

        for y in stride(from: primaryFrame.minY + 50, to: primaryFrame.maxY - 50, by: 100) {
            if !isPointInRanges(y, ranges: occupiedRanges) { return y }
        }

        return primaryFrame.minY + 50
    }

    func isPointInRanges(_ point: CGFloat, ranges: [(min: CGFloat, max: CGFloat)]) -> Bool {
        for range in ranges {
            if point >= range.min && point <= range.max {
                return true
            }
        }
        return false
    }

    // MARK: - Coordinate Conversion

    // Convertit les coordonnées Cocoa (Y=0 en bas) vers Quartz (Y=0 en haut)
    func cocoaToQuartz(_ cocoaPoint: CGPoint) -> CGPoint {
        guard let primaryScreen = getPrimaryScreen() else { return cocoaPoint }
        // En Quartz, Y=0 est en haut de l'écran principal
        // La hauteur totale du système de coordonnées est basée sur l'écran principal
        return CGPoint(x: cocoaPoint.x, y: primaryScreen.frame.height - cocoaPoint.y)
    }

    // MARK: - CGEvent Mouse Simulation

    func moveMouseTo(_ point: CGPoint) {
        let event = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left)
        event?.post(tap: .cghidEventTap)
    }

    func simulateMousePushToEdge(targetPoint: CGPoint, direction: String, pushCount: Int = 5) {
        // Simule un mouvement de souris qui "pousse" contre le bord
        // avec maintien prolongé comme le ferait un utilisateur
        var currentPoint = targetPoint

        print("    → Démarrage au point: (\(Int(currentPoint.x)), \(Int(currentPoint.y)))")

        // D'abord, maintenir la position au bord pendant un moment
        for _ in 0..<10 {
            moveMouseTo(currentPoint)
            usleep(50000) // 50ms - total 500ms de maintien
        }

        // Puis pousser plusieurs fois contre le bord
        for i in 0..<pushCount {
            switch direction {
            case "down":
                currentPoint.y += 3
            case "left":
                currentPoint.x -= 3
            case "right":
                currentPoint.x += 3
            default:
                break
            }

            // Plusieurs mouvements rapides au même point pour simuler un "push" insistant
            for _ in 0..<5 {
                moveMouseTo(currentPoint)
                usleep(20000) // 20ms
            }

            if i == 0 {
                print("    → Push vers: (\(Int(currentPoint.x)), \(Int(currentPoint.y)))")
            }
        }

        // Maintenir la position finale pendant un moment
        for _ in 0..<15 {
            moveMouseTo(currentPoint)
            usleep(50000) // 50ms - total 750ms de maintien final
        }
        print("    → Maintien terminé")
    }

    // MARK: - Dock Activation

    func handleModifierFlags(_ event: NSEvent) {
        let cmdPressed = event.modifierFlags.contains(.command)

        if cmdPressed && !isWarping {
            activateDockOnPrimaryQuietly()
        }
    }

    func activateDockOnPrimaryQuietly() {
        guard let primaryScreen = getPrimaryScreen() else { return }
        guard !isWarping else { return }

        isWarping = true

        let currentMouseLocation = NSEvent.mouseLocation
        let savedQuartzPos = cocoaToQuartz(currentMouseLocation)

        let triggerInfo = findSafeDockTriggerPointWithDirection(for: primaryScreen)

        // Déplace d'abord au point de départ
        CGWarpMouseCursorPosition(triggerInfo.point)
        usleep(50000) // 50ms

        // Puis simule un mouvement qui pousse contre le bord
        simulateMousePushToEdge(targetPoint: triggerInfo.point, direction: triggerInfo.direction, pushCount: 3)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            CGWarpMouseCursorPosition(savedQuartzPos)
            self.isWarping = false
        }
    }

    @objc func activateDockOnPrimary() {
        // Forcer manuellement le Dock sur l'écran principal
        handleScreenChange()
    }

    func findFreeEdgeOnPrimaryScreen(_ primaryScreen: NSScreen) -> String {
        let primaryFrame = primaryScreen.frame
        let secondaryScreens = getSecondaryScreens()

        var hasScreenBelow = false
        var hasScreenLeft = false
        var hasScreenRight = false

        for screen in secondaryScreens {
            let frame = screen.frame

            // Écran en dessous? (maxY du secondaire proche de minY du principal = 0)
            if frame.maxY >= primaryFrame.minY - 50 && frame.maxY <= primaryFrame.minY + 50 {
                hasScreenBelow = true
                print("  → Écran détecté EN DESSOUS")
            }

            // Écran à gauche? (maxX du secondaire proche de minX du principal = 0)
            if abs(frame.maxX - primaryFrame.minX) < 50 {
                hasScreenLeft = true
                print("  → Écran détecté À GAUCHE")
            }

            // Écran à droite? (minX du secondaire proche de maxX du principal)
            if abs(frame.minX - primaryFrame.maxX) < 50 {
                hasScreenRight = true
                print("  → Écran détecté À DROITE")
            }
        }

        // Retourner le premier bord libre
        if !hasScreenLeft {
            return "left"
        } else if !hasScreenRight {
            return "right"
        } else if !hasScreenBelow {
            return "bottom"
        }

        return "left" // Fallback
    }

    func findTriggerPointForEdge(_ edge: String, primaryScreen: NSScreen) -> TriggerInfo {
        let primaryFrame = primaryScreen.frame

        switch edge {
        case "left":
            // Bord gauche: X=5, Y au milieu de l'écran
            let y = primaryFrame.height / 2
            return TriggerInfo(point: CGPoint(x: 5, y: y), direction: "left")

        case "right":
            // Bord droit: X=width-5, Y au milieu
            let y = primaryFrame.height / 2
            return TriggerInfo(point: CGPoint(x: primaryFrame.width - 5, y: y), direction: "right")

        default: // bottom
            // Bord bas: X au milieu, Y=height-5
            let x = primaryFrame.width / 2
            return TriggerInfo(point: CGPoint(x: x, y: primaryFrame.height - 5), direction: "down")
        }
    }

    func setDockPosition(_ position: String) {
        let task = Process()
        task.launchPath = "/usr/bin/defaults"
        task.arguments = ["write", "com.apple.dock", "orientation", "-string", position]

        do {
            try task.run()
            task.waitUntilExit()

            // Redémarrer le Dock pour appliquer le changement
            let killTask = Process()
            killTask.launchPath = "/usr/bin/killall"
            killTask.arguments = ["Dock"]
            try killTask.run()
            killTask.waitUntilExit()
        } catch {
            print("❌ Erreur setDockPosition: \(error)")
        }
    }

    func setDockPositionWithoutRestart(_ position: String) {
        // Change la préférence sans redémarrer le Dock
        // Le Dock lira la nouvelle position au prochain redémarrage naturel
        let task = Process()
        task.launchPath = "/usr/bin/defaults"
        task.arguments = ["write", "com.apple.dock", "orientation", "-string", position]

        do {
            try task.run()
            task.waitUntilExit()
            print("  → Préférence Dock changée vers '\(position)' (sans restart)")
        } catch {
            print("❌ Erreur setDockPositionWithoutRestart: \(error)")
        }
    }

    // MARK: - Utilities

    func getDockPosition() -> String {
        let task = Process()
        task.launchPath = "/usr/bin/defaults"
        task.arguments = ["read", "com.apple.dock", "orientation"]

        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice

        do {
            try task.run()
            task.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "bottom"
        } catch {
            return "bottom"
        }
    }

    // MARK: - Screen Changes

    @objc func screenConfigurationChanged() {
        let currentCount = NSScreen.screens.count
        let previousCount = lastScreenCount

        print("📺 Changement d'écran: \(previousCount) -> \(currentCount)")

        updateMenuStatus()
        printScreenInfo()

        // Attendre que le système se stabilise avant de réagir
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.handleScreenChange()
        }

        lastScreenCount = currentCount
    }

    func handleScreenChange() {
        let screenCount = NSScreen.screens.count

        if screenCount == 1 {
            // Un seul écran: restaurer la position préférée
            print("📺 Un seul écran détecté")

            if forcedDockPosition != nil {
                print("🔄 Restauration du Dock vers '\(preferredDockPosition)'...")
                setDockPositionQuietly(preferredDockPosition)
                forcedDockPosition = nil
            } else {
                print("ℹ️ Dock déjà en position préférée")
            }
        } else {
            // Plusieurs écrans: vérifier si on doit déplacer le Dock
            print("📺 \(screenCount) écrans détectés")

            guard let primaryScreen = getPrimaryScreen() else { return }

            let freeEdge = findFreeEdgeOnPrimaryScreen(primaryScreen)
            let currentPosition = getDockPosition()

            // Ne déplacer que si nécessaire (bord actuel est occupé)
            if freeEdge != currentPosition && needsRepositioning(primaryScreen) {
                print("🔄 Déplacement du Dock vers '\(freeEdge)' (bord libre)")
                setDockPositionQuietly(freeEdge)
                forcedDockPosition = freeEdge
            } else {
                print("ℹ️ Dock déjà sur un bord libre (\(currentPosition))")
            }
        }
    }

    func needsRepositioning(_ primaryScreen: NSScreen) -> Bool {
        // Vérifie si le Dock doit être repositionné (bord actuel occupé par un autre écran)
        let currentPosition = getDockPosition()
        let primaryFrame = primaryScreen.frame
        let secondaryScreens = getSecondaryScreens()

        for screen in secondaryScreens {
            let frame = screen.frame

            switch currentPosition {
            case "bottom":
                // Écran en dessous?
                if frame.maxY >= primaryFrame.minY - 50 && frame.maxY <= primaryFrame.minY + 50 {
                    return true
                }
            case "left":
                // Écran à gauche?
                if abs(frame.maxX - primaryFrame.minX) < 50 {
                    return true
                }
            case "right":
                // Écran à droite?
                if abs(frame.minX - primaryFrame.maxX) < 50 {
                    return true
                }
            default:
                break
            }
        }

        return false
    }

    func setDockPositionQuietly(_ position: String) {
        // Change la position du Dock avec un seul restart
        let task = Process()
        task.launchPath = "/usr/bin/defaults"
        task.arguments = ["write", "com.apple.dock", "orientation", "-string", position]

        do {
            try task.run()
            task.waitUntilExit()

            // Un seul restart du Dock
            let killTask = Process()
            killTask.launchPath = "/usr/bin/killall"
            killTask.arguments = ["Dock"]
            try killTask.run()
            killTask.waitUntilExit()

            print("✅ Dock déplacé vers '\(position)'")
        } catch {
            print("❌ Erreur: \(error)")
        }
    }

    func applyAllFixes() {
        // Simplement appeler handleScreenChange
        handleScreenChange()
    }

    func restartDock() {
        print("🔄 Redémarrage du Dock...")
        let task = Process()
        task.launchPath = "/usr/bin/killall"
        task.arguments = ["Dock"]

        do {
            try task.run()
            task.waitUntilExit()
            print("✅ Dock redémarré")
        } catch {
            print("❌ Erreur: \(error)")
        }
    }

    @objc func refreshAll() {
        print("🔄 Rafraîchissement complet...")
        updateMenuStatus()
        printScreenInfo()
        applyAllFixes()
    }

    func updateMenuStatus() {
        if let menu = statusItem.menu {
            if let screenItem = menu.item(withTag: 101) {
                screenItem.title = "Écrans: \(NSScreen.screens.count)"
            }
            if let dockItem = menu.item(withTag: 102) {
                let pos = getDockPosition()
                let posLabel = pos == "left" ? "gauche" : (pos == "right" ? "droite" : "bas")
                dockItem.title = "Dock: \(posLabel)"
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        NotificationCenter.default.removeObserver(self)
        if let monitor = cmdMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }
}

// MARK: - Main
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
