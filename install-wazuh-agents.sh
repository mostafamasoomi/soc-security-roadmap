#!/bin/bash
# ============================================================================
# Wazuh Agent Installation Script
# For: S1 (38.60.157.146), S2 (91.107.157.214), S3 (85.133.250.183), S5 (89.169.55.129)
# Manager: S3 (85.133.250.183)
# ============================================================================

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
WAZUH_MANAGER="85.133.250.183"
WAZUH_MANAGER_PORT=1514
WAZUH_REGISTRATION_PORT=1515
AGENT_GROUP="default"
AGENT_AUTH_KEY=""

# Functions
log() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }
info() { echo -e "${BLUE}[INFO]${NC} $1"; }

detect_os() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        OS=$ID
        OS_VERSION=$VERSION_ID
    elif [ -f /etc/redhat-release ]; then
        OS="rhel"
        OS_VERSION=$(grep -oE '[0-9]+\.[0-9]+' /etc/redhat-release | head -1)
    else
        error "Unable to detect OS"
        exit 1
    fi
    info "Detected OS: $OS $OS_VERSION"
}

install_agent_ubuntu_debian() {
    log "Installing Wazuh Agent for Ubuntu/Debian..."
    
    # Add Wazuh repository
    apt-get update -y
    apt-get install -y curl apt-transport-https gnupg2 lsb-release
    
    curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import
    chmod 644 /usr/share/keyrings/wazuh.gpg
    
    echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
    
    apt-get update -y
    apt-get install -y wazuh-agent
}

install_agent_rhel_centos() {
    log "Installing Wazuh Agent for RHEL/CentOS..."
    
    # Add Wazuh repository
    rpm --import https://packages.wazuh.com/key/GPG-KEY-WAZUH
    
    cat > /etc/yum.repos.d/wazuh.repo << EOF
[wazuh]
gpgcheck=1
gpgkey=https://packages.wazuh.com/key/GPG-KEY-WAZUH
enabled=1
name=stable-\$basearch
baseurl=https://packages.wazuh.com/4.x/yum/
protect=1
EOF
    
    yum install -y wazuh-agent
}

install_agent_deb() {
    log "Installing Wazuh Agent (DEB package)..."
    
    # Download latest
    WAZUH_VERSION="4.9.2"
    ARCH=$(dpkg --print-architecture)
    
    wget -q "https://packages.wazuh.com/4.x/apt/pool/main/w/wazuh-agent/wazuh-agent_${WAZUH_VERSION}-1_${ARCH}.deb" -O /tmp/wazuh-agent.deb
    dpkg -i /tmp/wazuh-agent.deb
    
    rm -f /tmp/wazuh-agent.deb
}

configure_agent() {
    log "Configuring Wazuh Agent..."
    
    OSSEC_CONF="/var/ossec/etc/ossec.conf"
    
    # Backup original
    cp "$OSSEC_CONF" "${OSSEC_CONF}.bak.$(date +%Y%m%d)" 2>/dev/null || true
    
    cat > "$OSSEC_CONF" << OSSECCONF
<!--
  Wazuh Agent Configuration
  Generated: $(date)
  Manager: $WAZUH_MANAGER
-->

<ossec_config>
  <client>
    <server>
      <address>$WAZUH_MANAGER</address>
      <port>$WAZUH_MANAGER_PORT</port>
      <protocol>tcp</protocol>
    </server>
    <config-profile>linux</config-profile>
    <auto_restart>yes</auto_restart>
    <notify_time>10</notify_time>
    <time-reconnect>60</time-reconnect>
    <force_reconnect_interval>1h</force_reconnect_interval>
  </client>

  <!-- Log Analysis -->
  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/syslog</location>
  </localfile>

  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/kern.log</location>
  </localfile>

  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/auth.log</location>
  </localfile>

  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/dpkg.log</location>
  </localfile>

  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/apt/history.log</location>
  </localfile>

  <!-- Audit log -->
  <localfile>
    <log_format>audit</log_format>
    <location>/var/log/audit/audit.log</location>
  </localfile>

  <!-- Commands output -->
  <localfile>
    <log_format>full_command</log_format>
    <command>df -P</command>
    <frequency>360</frequency>
  </localfile>

  <localfile>
    <log_format>full_command</log_format>
    <command>netstat -tlnp</command>
    <frequency>360</frequency>
  </localfile>

  <localfile>
    <log_format>full_command</log_format>
    <command>last -n 20</command>
    <frequency>360</frequency>
  </localfile>

  <!-- File Integrity Monitoring (Syscheck) -->
  <syscheck>
    <disabled>no</disabled>
    <frequency>43200</frequency>
    <scan_on_start>yes</scan_on_start>
    <alert_new_files>yes</alert_new_files>
    
    <!-- Default monitoring -->
    <directories check_all="yes" realtime="yes">/etc,/usr/bin,/usr/sbin</directories>
    <directories check_all="yes">/bin,/sbin</directories>
    
    <!-- Monitor critical files -->
    <directories check_all="yes" realtime="yes">/root/.ssh</directories>
    <directories check_all="yes" realtime="yes">/home</directories>
    
    <!-- Ignore files -->
    <ignore>/etc/mtab</ignore>
    <ignore>/etc/hosts.deny</ignore>
    <ignore>/etc/mail/statistics</ignore>
    <ignore>/etc/random-seed</ignore>
    <ignore>/etc/adjtime</ignore>
    <ignore>/etc/prelink.cache</ignore>
    <ignore>/etc/.resolv.conf.d/stat.resolv.conf.moved</ignore>
    <ignore type="sregex">.log$|.swp$</ignore>
  </syscheck>

  <!-- Active Response -->
  <active-response>
    <disabled>no</disabled>
    <command>host-deny</command>
    <location>local</location>
    <rules_id>1002</rules_id>
  </active-response>

  <active-response>
    <disabled>no</disabled>
    <command>firewall-drop</command>
    <location>local</location>
    <rules_id>1001</rules_id>
  </active-response>

  <!-- Rootcheck -->
  <rootcheck>
    <disabled>no</disabled>
    <check_files>yes</check_files>
    <check_trojans>yes</check_trojans>
    <check_dev>yes</check_dev>
    <check_sys>yes</check_sys>
    <check_pids>yes</check_pids>
    <check_ports>yes</check_ports>
    <check_if>yes</check_if>
    <frequency>43200</frequency>
    <rootkit_files>/var/ossec/etc/shared/rootkit_files.txt</rootkit_files>
    <rootkit_trojans>/var/ossec/etc/shared/rootkit_trojans.txt</rootkit_trojans>
    <skip_nfs>yes</skip_nfs>
  </rootcheck>

  <!-- System Inventory -->
  <wodle name="syscollector">
    <disabled>no</disabled>
    <interval>1h</interval>
    <scan_all>yes</scan_all>
    <hardware>yes</hardware>
    <os>yes</os>
    <network>yes</network>
    <packages>yes</packages>
    <ports>yes</ports>
    <processes>yes</processes>
  </wodle>

  <!-- Vulnerability Detection -->
  <wodle name="agent_updater">
    <disabled>no</disabled>
  </wodle>

  <!-- Command Monitoring -->
  <wodle name="command">
    <disabled>no</disabled>
    <tag>iptables-list</tag>
    <command>iptables -L -n</command>
    <interval>1d</interval>
    <ignore_output>yes</ignore_output>
    <run_on_start>yes</run_on_start>
    <timeout>10</timeout>
  </wodle>

  <wodle name="command">
    <disabled>no</disabled>
    <tag>lastlog</tag>
    <command>lastlog -C 2>/dev/null || lastlog</command>
    <interval>1d</interval>
    <ignore_output>yes</ignore_output>
    <run_on_start>yes</run_on_start>
    <timeout>10</timeout>
  </wodle>

  <wodle name="command">
    <disabled>no</disabled>
    <tag>wifi-list</tag>
    <command>iwconfig 2>/dev/null || echo "No wireless"</command>
    <interval>1d</interval>
    <ignore_output>yes</ignore_output>
    <run_on_start>yes</run_on_start>
    <timeout>10</timeout>
  </wodle>

  <!-- Docker monitoring (if Docker is installed) -->
  <wodle name="docker-listener">
    <disabled>no</disabled>
    <interval>1m</interval>
    <run_on_start>yes</run_on_start>
    <listen_on>127.0.0.1</listen_on>
    <connection>socket</connection>
    <socket>/var/run/docker.sock</socket>
  </wodle>

</ossec_config>
OSSECCONF
    
    log "Agent configuration updated successfully"
}

register_agent() {
    log "Registering agent with Wazuh Manager..."
    
    if [ -n "$AGENT_AUTH_KEY" ]; then
        # Registration with key (pre-shared)
        /var/ossec/bin/agent-auth -m "$WAZUH_MANAGER" -P "$AGENT_AUTH_KEY" -A "$(hostname)"
    else
        # Auto-registration (if manager allows)
        /var/ossec/bin/agent-auth -m "$WAZUH_MANAGER" -A "$(hostname)"
    fi
    
    log "Agent registered successfully"
}

start_agent() {
    log "Starting Wazuh Agent..."
    
    systemctl enable wazuh-agent
    systemctl start wazuh-agent
    
    # Wait for agent to start
    sleep 5
    
    if systemctl is-active --quiet wazuh-agent; then
        log "Wazuh Agent is running successfully!"
        info "Agent ID: $(cat /var/ossec/etc/client.keys | head -1 | awk '{print $1}')"
    else
        error "Failed to start Wazuh Agent"
        systemctl status wazuh-agent
        exit 1
    fi
}

install_open_scad() {
    log "Installing OpenSCAP for compliance scanning..."
    
    if command -v apt-get &> /dev/null; then
        apt-get install -y libopenscap8 ssg-debian
    elif command -v yum &> /dev/null; then
        yum install -y openscap-scanner scap-security-guide
    fi
}

main() {
    log "========================================="
    log "  Wazuh Agent Installation Script"
    log "  Manager: $WAZUH_MANAGER"
    log "========================================="
    
    detect_os
    
    case $OS in
        ubuntu|debian)
            install_agent_ubuntu_debian
            ;;
        rhel|centos|amzn|rocky|alma)
            install_agent_rhel_centos
            ;;
        *)
            warn "Attempting generic installation..."
            ;;
    esac
    
    configure_agent
    register_agent
    start_agent
    install_open_scad
    
    log "========================================="
    log "  Installation Complete!"
    log "  Agent Name: $(hostname)"
    log "  Manager: $WAZUH_MANAGER"
    log "  Status: Running"
    log "========================================="
}

# Parse arguments
while getopts "m:k:g:h" opt; do
    case $opt in
        m) WAZUH_MANAGER="$OPTARG" ;;
        k) AGENT_AUTH_KEY="$OPTARG" ;;
        g) AGENT_GROUP="$OPTARG" ;;
        h)
            echo "Usage: $0 [-m manager_ip] [-k auth_key] [-g agent_group]"
            echo ""
            echo "Options:"
            echo "  -m  Wazuh Manager IP (default: $WAZUH_MANAGER)"
            echo "  -k  Authentication key"
            echo "  -g  Agent group (default: $AGENT_GROUP)"
            echo "  -h  Show this help"
            exit 0
            ;;
        \?)
            error "Invalid option: -$OPTARG"
            exit 1
            ;;
    esac
done

main
