#!/usr/bin/env swift

import Cocoa

print("=== DIAGNOSTIC DOCKMANAGER v2 ===\n")

// 1. Infos sur les écrans
print("📺 ÉCRANS DÉTECTÉS:")
print("-------------------")
for (index, screen) in NSScreen.screens.enumerated() {
    let frame = screen.frame
    let isPrimary = (frame.origin == .zero)

    print("Écran \(index):")
    print("  - Frame: \(Int(frame.width))x\(Int(frame.height))")
    print("  - Origin: (\(Int(frame.origin.x)), \(Int(frame.origin.y)))")
    print("  - minX=\(Int(frame.minX)), maxX=\(Int(frame.maxX))")
    print("  - minY=\(Int(frame.minY)), maxY=\(Int(frame.maxY))")
    print("  - Est principal: \(isPrimary ? "OUI ✓" : "NON")")
    print("")
}

// 2. Analyse de la géométrie
print("📐 ANALYSE GÉOMÉTRIQUE:")
print("-----------------------")

guard let primaryScreen = NSScreen.screens.first(where: { $0.frame.origin == .zero }) else {
    print("❌ Pas d'écran principal trouvé!")
    exit(1)
}

let primaryFrame = primaryScreen.frame
let secondaryScreens = NSScreen.screens.filter { $0.frame.origin != .zero }

print("Écran principal: \(Int(primaryFrame.width))x\(Int(primaryFrame.height))")
print("  Bord bas à Y = \(Int(primaryFrame.minY))")
print("  Bord haut à Y = \(Int(primaryFrame.maxY))")
print("")

// 3. Détection des zones occupées en bas
print("🔍 ZONES OCCUPÉES SUR LE BORD BAS:")
print("----------------------------------")

var occupiedRanges: [(min: CGFloat, max: CGFloat)] = []

for screen in secondaryScreens {
    let frame = screen.frame
    print("Écran secondaire:")
    print("  - Position: origin(\(Int(frame.origin.x)), \(Int(frame.origin.y)))")
    print("  - Dimensions: \(Int(frame.width))x\(Int(frame.height))")
    print("  - maxY = \(Int(frame.maxY))")

    // Vérifier si cet écran touche le bord bas du principal
    // Le bord bas du principal est à Y = 0
    // Un écran "en dessous" a son maxY <= minY du principal
    let touchesBottom = frame.maxY <= primaryFrame.minY + 10 && frame.maxY >= primaryFrame.minY - 10

    print("  - Touche le bord bas? \(touchesBottom ? "OUI" : "NON")")

    if touchesBottom || frame.origin.y < 0 {
        let overlapMinX = max(frame.minX, primaryFrame.minX)
        let overlapMaxX = min(frame.maxX, primaryFrame.maxX)

        print("  - Chevauchement X: [\(Int(overlapMinX)) - \(Int(overlapMaxX))]")

        if overlapMinX < overlapMaxX {
            occupiedRanges.append((overlapMinX, overlapMaxX))
            print("  ⚠️ ZONE OCCUPÉE!")
        }
    }
    print("")
}

// 4. Calcul du point sûr
print("🎯 CALCUL DU POINT SÛR:")
print("-----------------------")

if occupiedRanges.isEmpty {
    print("Aucune zone occupée → Centre: X = \(Int(primaryFrame.midX))")
} else {
    print("Zones occupées: \(occupiedRanges.map { "[\(Int($0.min))-\(Int($0.max))]" }.joined(separator: ", "))")

    // Tester le coin gauche
    let leftTest: CGFloat = 50
    let leftInRange = occupiedRanges.contains { leftTest >= $0.min && leftTest <= $0.max }
    print("Coin gauche (X=\(Int(leftTest))): \(leftInRange ? "❌ OCCUPÉ" : "✅ LIBRE")")

    // Tester le coin droit
    let rightTest = primaryFrame.maxX - 50
    let rightInRange = occupiedRanges.contains { rightTest >= $0.min && rightTest <= $0.max }
    print("Coin droit (X=\(Int(rightTest))): \(rightInRange ? "❌ OCCUPÉ" : "✅ LIBRE")")

    // Point recommandé
    var safeX: CGFloat = primaryFrame.midX
    if !leftInRange {
        safeX = 50
        print("\n→ UTILISER COIN GAUCHE: X = 50")
    } else if !rightInRange {
        safeX = primaryFrame.maxX - 50
        print("\n→ UTILISER COIN DROIT: X = \(Int(safeX))")
    } else {
        print("\n⚠️ Les deux coins sont occupés!")
    }
}

// 5. Point de trigger final
print("\n📍 POINT DE DÉCLENCHEMENT RECOMMANDÉ:")
print("-------------------------------------")
let safeX: CGFloat
if occupiedRanges.isEmpty {
    safeX = primaryFrame.midX
} else {
    let leftOccupied = occupiedRanges.contains { 50 >= $0.min && 50 <= $0.max }
    safeX = leftOccupied ? primaryFrame.maxX - 50 : 50
}
// En coordonnées CG, pour le bas de l'écran principal
let triggerY = primaryFrame.maxY - 5
print("CGPoint(x: \(Int(safeX)), y: \(Int(triggerY)))")

// 6. Vérification avec la souris
print("\n🖱️ TEST: Déplace ta souris vers ce point et vérifie qu'elle reste sur l'écran externe")
print("   Coordonnées à atteindre: X=\(Int(safeX)), Y proche du bas de l'écran")

print("\n=== FIN DIAGNOSTIC ===")
