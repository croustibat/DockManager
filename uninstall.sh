#!/bin/bash

# =============================================================================
# DockManager - Script de désinstallation
# =============================================================================

echo "🗑️  Désinstallation de DockManager"
echo "==================================="
echo ""

LAUNCH_AGENTS_DIR="$HOME/Library/LaunchAgents"
PLIST_FILE="com.baptiste.dockmanager.plist"

# 1. Arrêter le service
echo "⏹️  Arrêt du service..."
if launchctl list | grep -q "com.baptiste.dockmanager"; then
    launchctl unload "$LAUNCH_AGENTS_DIR/$PLIST_FILE" 2>/dev/null || true
    echo "✅ Service arrêté"
else
    echo "ℹ️  Service non actif"
fi

# 2. Supprimer le LaunchAgent
echo ""
echo "🗑️  Suppression du LaunchAgent..."
if [ -f "$LAUNCH_AGENTS_DIR/$PLIST_FILE" ]; then
    rm "$LAUNCH_AGENTS_DIR/$PLIST_FILE"
    echo "✅ LaunchAgent supprimé"
else
    echo "ℹ️  LaunchAgent déjà supprimé"
fi

# 3. Supprimer le binaire
echo ""
echo "🗑️  Suppression du binaire..."
if [ -f "/usr/local/bin/DockManager" ]; then
    sudo rm "/usr/local/bin/DockManager"
    echo "✅ Binaire supprimé"
else
    echo "ℹ️  Binaire déjà supprimé"
fi

# 4. Nettoyer les logs
echo ""
echo "🧹 Nettoyage des logs..."
rm -f /tmp/dockmanager.log /tmp/dockmanager.error.log 2>/dev/null || true
echo "✅ Logs nettoyés"

echo ""
echo "==================================="
echo "🎉 Désinstallation terminée !"
echo ""
