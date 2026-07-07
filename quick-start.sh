#!/bin/bash
# ============================================================================
# Quick Start Script - Network Security Deployment
# ============================================================================

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log() { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[-]${NC} $1"; }
info() { echo -e "${BLUE}[i]${NC} $1"; }
header() { echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; echo -e "${CYAN}  $1${NC}"; echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; }

# ============================================================================
# Menu
# ============================================================================
show_menu() {
    clear
    echo ""
    header "🛡️  Network Security Deployment - Quick Start"
    echo ""
    echo "  لطفاً یکی از گزینه‌های زیر را انتخاب کنید:"
    echo ""
    echo "  1) 📋 نمایش وضعیت فعلی"
    echo "  2) 🚀 استقرار کلی (تمام سرورها)"
    echo "  3) 📦 نصب Agent روی یک سرور"
    echo "  4) 🔔 پیکربندی Alerting"
    echo "  5) 🔥 پیکربندی FortiGate Forwarding"
    echo "  6) 📊 نمایش فایل‌های ایجاد شده"
    echo "  7) 📖 راهنما"
    echo "  8) ❌ خروج"
    echo ""
    echo -n "  انتخاب شما [1-8]: "
}

# ============================================================================
# Functions
# ============================================================================
show_status() {
    header "📋 وضعیت فعلی سیستم"
    echo ""
    
    info "سرورهای شبکه:"
    echo "  S1: 38.60.157.146 (Iran) - FreeLLMAPI, 9router"
    echo "  S2: 91.107.157.214 (Germany) - admin-panel, sniproxy, VPN"
    echo "  S3: 85.133.250.183 (Iran) - Wazuh Manager, SOC Hub"
    echo "  S4: 172.16.1.57 (Iran) - Hermes (محلی)"
    echo "  S5: 89.169.55.129 (Germany) - Hermes + Workers"
    echo ""
    
    info "تجهیزات شبکه:"
    echo "  FortiGate 100F - فایروال اصلی"
    echo "  Cisco 3850X - Core Switch"
    echo "  MikroTik - Edge Router"
    echo ""
    
    info "Wazuh Manager (S3):"
    echo "  IP: 85.133.250.183"
    echo "  API: https://localhost:55000"
    echo "  Dashboard: http://85.133.250.183:2057"
    echo "  User: wazuh-wui / Admin@Wazuh2024!"
    echo ""
    
    # Check if scripts exist
    info "فایل‌های موجود:"
    if [ -f "deploy-all.sh" ]; then
        echo "  ✓ deploy-all.sh"
    else
        echo "  ✗ deploy-all.sh"
    fi
    
    if [ -f "install-wazuh-agents.sh" ]; then
        echo "  ✓ install-wazuh-agents.sh"
    else
        echo "  ✗ install-wazuh-agents.sh"
    fi
    
    if [ -f "setup-alerting.sh" ]; then
        echo "  ✓ setup-alerting.sh"
    else
        echo "  ✗ setup-alerting.sh"
    fi
    
    if [ -f "fortigate-forwarding.sh" ]; then
        echo "  ✓ fortigate-forwarding.sh"
    else
        echo "  ✗ fortigate-forwarding.sh"
    fi
    
    echo ""
    read -p "  Enter to continue..."
}

deploy_all() {
    header "🚀 استقرار کلی Agentها"
    echo ""
    warn "این عملیات Agentهای Wazuh را روی تمام سرورها نصب می‌کند."
    echo ""
    echo "  سرورها:"
    echo "  - S1: 38.60.157.146"
    echo "  - S2: 91.107.157.214"
    echo "  - S3: 85.133.250.183"
    echo "  - S5: 89.169.55.129"
    echo ""
    
    read -p "  آیا مطمئن هستید؟ (y/n): " confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        log "شروع استقرار..."
        ./deploy-all.sh
    else
        warn "استقرار لغو شد."
    fi
    
    read -p "  Enter to continue..."
}

deploy_single() {
    header "📦 نصب Agent روی یک سرور"
    echo ""
    echo "  سرورهای موجود:"
    echo "  1) S1: 38.60.157.146"
    echo "  2) S2: 91.107.157.214"
    echo "  3) S3: 85.133.250.183"
    echo "  4) S5: 89.169.55.129"
    echo ""
    
    read -p "  انتخاب سرور [1-4]: " server_choice
    
    case $server_choice in
        1)
            SERVER_IP="38.60.157.146"
            SERVER_PORT="22022"
            SERVER_PASS="Itsg@2019"
            ;;
        2)
            SERVER_IP="91.107.157.214"
            SERVER_PORT="22022"
            SERVER_PASS="6dfsxz8i4q9mr2sdt8o0"
            ;;
        3)
            SERVER_IP="85.133.250.183"
            SERVER_PORT="22022"
            SERVER_PASS="7eWc#2FoTEk"
            ;;
        4)
            SERVER_IP="89.169.55.129"
            SERVER_PORT="22022"
            SERVER_PASS="Itsg@2019"
            ;;
        *)
            error "انتخاب نامعتبر"
            read -p "  Enter to continue..."
            return
            ;;
    esac
    
    log "نصب Agent روی $SERVER_IP..."
    ./install-wazuh-agents.sh -m 85.133.250.183
    
    read -p "  Enter to continue..."
}

setup_alerting() {
    header "🔔 پیکربندی Alerting"
    echo ""
    echo "  سیستم‌های Alerting:"
    echo "  - Ntfy (Push notification)"
    echo "  - Email"
    echo "  - Slack"
    echo ""
    
    read -p "  آیا می‌خواهید Alerting را پیکربندی کنید؟ (y/n): " confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        log "پیکربندی Alerting..."
        ./setup-alerting.sh
    else
        warn "پیکربندی لغو شد."
    fi
    
    read -p "  Enter to continue..."
}

setup_fortigate() {
    header "🔥 پیکربندی FortiGate Forwarding"
    echo ""
    warn "این اسکریپت پیکربندی FortiGate برای ارسال لاگ به Wazuh را ایجاد می‌کند."
    echo ""
    
    read -p "  آیا می‌خواهید ادامه دهید؟ (y/n): " confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        log "پیکربندی FortiGate Forwarding..."
        ./fortigate-forwarding.sh
    else
        warn "پیکربندی لغو شد."
    fi
    
    read -p "  Enter to continue..."
}

show_files() {
    header "📊 فایل‌های ایجاد شده"
    echo ""
    
    info "فایل‌های اصلی:"
    ls -lh *.sh *.md 2>/dev/null || true
    echo ""
    
    info "فایل‌های پیکربندی:"
    ls -lh wazuh-config/ 2>/dev/null || true
    echo ""
    
    info "مستندات:"
    ls -lh docs/ 2>/dev/null || true
    echo ""
    
    read -p "  Enter to continue..."
}

show_help() {
    header "📖 راهنما"
    echo ""
    echo "  نقشه راه امنیت شبکه شامل:"
    echo ""
    echo "  1. FortiAnalyzer/Wazuh - جایگزینی FortiAnalyzer با Wazuh"
    echo "  2. Wazuh Agent - نصب Agent روی تمام سرورها"
    echo "  3. CIS Benchmark - قوانین امنیتی استاندارد"
    echo "  4. MITRE ATT&CK - شناسایی تهدیدات پیشرفته"
    echo "  5. Compliance - PCI-DSS, GDPR, HIPAA"
    echo "  6. Alerting - Ntfy, Email, Slack"
    echo "  7. FortiGate Forwarding - ارسال لاگ فایروال"
    echo "  8. Vulnerability Scanning - شناسایی آسیب‌پذیری"
    echo ""
    info "مستندات کامل در پوشه docs/ موجود است."
    echo ""
    
    read -p "  Enter to continue..."
}

# ============================================================================
# Main Loop
# ============================================================================
main() {
    cd "$(dirname "$0")"
    
    while true; do
        show_menu
        read choice
        
        case $choice in
            1) show_status ;;
            2) deploy_all ;;
            3) deploy_single ;;
            4) setup_alerting ;;
            5) setup_fortigate ;;
            6) show_files ;;
            7) show_help ;;
            8)
                echo ""
                log "خروج از برنامه..."
                exit 0
                ;;
            *)
                error "انتخاب نامعتبر"
                sleep 1
                ;;
        esac
    done
}

main
