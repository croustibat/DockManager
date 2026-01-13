#!/bin/bash

# =============================================================================
# DockManager Simple - Version script shell
# Alternative légère qui surveille les changements d'écran
# =============================================================================

echo "🖥️  DockManager Simple - Démarré"
echo "Surveillance des changements d'écran..."
echo "Appuie sur Ctrl+C pour arrêter"
echo ""

# Fonction pour obtenir le nombre d'écrans
get_screen_count() {
    system_profiler SPDisplaysDataType 2>/dev/null | grep -c "Resolution:" || echo "1"
}

# Fonction pour forcer le repositionnement du Dock
fix_dock() {
    echo "$(date '+%H:%M:%S') - 🔄 Repositionnement du Dock..."
    killall Dock
    echo "$(date '+%H:%M:%S') - ✅ Dock redémarré"
}

# Nombre initial d'écrans
LAST_COUNT=$(get_screen_count)
echo "$(date '+%H:%M:%S') - Écrans détectés: $LAST_COUNT"

# Boucle de surveillance
while true; do
    sleep 3

    CURRENT_COUNT=$(get_screen_count)

    if [ "$CURRENT_COUNT" != "$LAST_COUNT" ]; then
        echo ""
        echo "$(date '+%H:%M:%S') - 📺 Changement détecté: $LAST_COUNT -> $CURRENT_COUNT écran(s)"
        sleep 2  # Attendre que macOS stabilise
        fix_dock
        LAST_COUNT=$CURRENT_COUNT
    fi
done
