#!/bin/bash

# =============================================================================
# DockManager - Script d'installation
# Gère automatiquement le Dock pour qu'il reste sur l'écran principal
# =============================================================================

set -e

echo "🖥️  Installation de DockManager"
echo "================================"
echo ""

# Couleurs
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
INSTALL_DIR="/usr/local/bin"
LAUNCH_AGENTS_DIR="$HOME/Library/LaunchAgents"

# Vérifier si on est sur macOS
if [[ "$OSTYPE" != "darwin"* ]]; then
    echo -e "${RED}❌ Ce script ne fonctionne que sur macOS${NC}"
    exit 1
fi

# 1. Compiler l'application Swift
echo -e "${YELLOW}📦 Compilation de DockManager...${NC}"
cd "$SCRIPT_DIR"

if command -v swiftc &> /dev/null; then
    swiftc -o DockManager DockManager.swift \
        -framework Cocoa \
        -framework Foundation \
        -O 2>&1
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✅ Compilation réussie${NC}"
    else
        echo -e "${RED}❌ Erreur de compilation${NC}"
        exit 1
    fi
else
    echo -e "${RED}❌ Swift n'est pas installé. Installez Xcode Command Line Tools:${NC}"
    echo "   xcode-select --install"
    exit 1
fi

# 2. Installer le binaire
echo ""
echo -e "${YELLOW}📁 Installation du binaire...${NC}"
sudo mkdir -p "$INSTALL_DIR"
sudo cp DockManager "$INSTALL_DIR/"
sudo chmod +x "$INSTALL_DIR/DockManager"
echo -e "${GREEN}✅ Binaire installé dans $INSTALL_DIR${NC}"

# 3. Installer le LaunchAgent
echo ""
echo -e "${YELLOW}🚀 Configuration du démarrage automatique...${NC}"
mkdir -p "$LAUNCH_AGENTS_DIR"

# Arrêter l'ancien service s'il existe
if launchctl list | grep -q "com.baptiste.dockmanager"; then
    launchctl unload "$LAUNCH_AGENTS_DIR/com.baptiste.dockmanager.plist" 2>/dev/null || true
fi

cp com.baptiste.dockmanager.plist "$LAUNCH_AGENTS_DIR/"
launchctl load "$LAUNCH_AGENTS_DIR/com.baptiste.dockmanager.plist"
echo -e "${GREEN}✅ Service démarré automatiquement${NC}"

# 4. Afficher les infos
echo ""
echo "================================"
echo -e "${GREEN}🎉 Installation terminée !${NC}"
echo ""
echo "DockManager est maintenant actif dans votre barre de menus."
echo ""
echo "Fonctionnalités:"
echo "  • Détecte automatiquement le branchement/débranchement d'écrans"
echo "  • Déplace le Dock vers l'écran principal"
echo "  • Démarre automatiquement avec votre Mac"
echo ""
echo "Commandes utiles:"
echo "  • Voir les logs:  tail -f /tmp/dockmanager.log"
echo "  • Arrêter:        launchctl unload ~/Library/LaunchAgents/com.baptiste.dockmanager.plist"
echo "  • Démarrer:       launchctl load ~/Library/LaunchAgents/com.baptiste.dockmanager.plist"
echo "  • Désinstaller:   $SCRIPT_DIR/uninstall.sh"
echo ""
