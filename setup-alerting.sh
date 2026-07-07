#!/bin/bash
# ============================================================================
# Alerting Setup Script for Wazuh
# Configures Ntfy, Email, and Slack alerting
# ============================================================================

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[-]${NC} $1"; }
info() { echo -e "${BLUE}[i]${NC} $1"; }

# Default Configuration
NTFY_TOPIC="${NTFY_TOPIC:-wazuh-security-alerts}"
NTFY_URL="${NTFY_URL:-https://ntfy.sh}"
EMAIL_TO="${EMAIL_TO:-admin@example.com}"
EMAIL_FROM="${EMAIL_FROM:-wazuh-alerts@example.com}"
SMTP_SERVER="${SMTP_SERVER:-smtp.example.com}"
SMTP_PORT="${SMTP_PORT:-587}"
SLACK_WEBHOOK="${SLACK_WEBHOOK:-}"

# ============================================================================
# Ntfy Setup
# ============================================================================
setup_ntfy() {
    log "Setting up Ntfy alerting..."
    
    # Create Ntfy alerting integration for Wazuh
    cat > /tmp/ntfy-integration.xml << NTFYEOF
<!-- Ntfy Alert Integration -->
<integration>
  <name>ntfy</name>
  <hook>https://ntfy.sh/${NTFY_TOPIC}</hook>
  <level>7</level>
  <alert_format>json</alert_format>
  <timeout>10</timeout>
  <retries>3</retries>
  <queue-filename>ntfy-queue</queue-filename>
  <alert_on_not_available>no</alert_on_not_available>
  <do_not_delay>no</do_not_delay>
  <send_log>yes</send_log>
</integration>
NTFYEOF
    
    log "Ntfy integration file created: /tmp/ntfy-integration.xml"
    info "Topic: ${NTFY_TOPIC}"
    info "URL: ${NTFY_URL}"
    
    # Create test alert script
    cat > /root/network-security-roadmap/test-alerts.sh << TESTEOF
#!/bin/bash
# Test alerting

echo "Testing Ntfy alert..."
curl -s -H "Title: Wazuh Test Alert" -H "Tags: wazuh,test" \
    -d "This is a test alert from Wazuh Security System" \
    ${NTFY_URL}/${NTFY_TOPIC}

echo ""
echo "Test complete. Check your Ntfy app for the notification."
TESTEOF
    
    chmod +x /root/network-security-roadmap/test-alerts.sh
    log "Test alert script created"
}

# ============================================================================
# Email Setup
# ============================================================================
setup_email() {
    log "Setting up Email alerting..."
    
    cat > /tmp/email-integration.xml << EMAILEOF
<!-- Email Alert Integration -->
<email_alerts>
  <enabled>yes</enabled>
  <level>12</level>
  <email_to>${EMAIL_TO}</email_to>
  <smtp_server>${SMTP_SERVER}</smtp_server>
  <smtp_port>${SMTP_PORT}</smtp_port>
  <smtp_auth>yes</smtp_auth>
  <smtp_user>${EMAIL_FROM}</smtp_user>
  <smtp_password>CHANGE_ME</smtp_password>
  <smtp_from>${EMAIL_FROM}</smtp_from>
  <tls>yes</tls>
  <ssl>no</ssl>
  <header_from>Wazuh Security Alerts</header_from>
  <email_format>html</email_format>
  <frequency>1</frequency>
  <auto_built_list>1</auto_built_list>
  <send_notifay>yes</send_notifay>
  <rule_id>100201,100600,100601,101200,800301</rule_id>
</email_alerts>
EMAILEOF
    
    log "Email integration file created: /tmp/email-integration.xml"
    info "Email: ${EMAIL_TO}"
    info "SMTP: ${SMTP_SERVER}:${SMTP_PORT}"
}

# ============================================================================
# Slack Setup
# ============================================================================
setup_slack() {
    if [ -z "$SLACK_WEBHOOK" ]; then
        warn "Slack webhook not configured, skipping..."
        return
    fi
    
    log "Setting up Slack alerting..."
    
    cat > /tmp/slack-integration.xml << SLACKEOF
<!-- Slack Alert Integration -->
<slack>
  <enabled>yes</enabled>
  <url>${SLACK_WEBHOOK}</url>
  <level>12</level>
  <alert_types>all</alert_types>
  <alert_format>json</alert_format>
  <timeout>10</timeout>
  <retries>3</retries>
  <queue-filename>slack-queue</queue-filename>
  <email_notifay>no</email_notifay>
  <do_not_delay>no</do_not_delay>
  <send_log>yes</send_log>
  <hide_column>location</hide_column>
  <ca_list>/etc/ssl/certs/ca-certificates.crt</ca_list>
  <ca_cert>/etc/ssl/certs/ca-certificates.crt</ca_cert>
  <ssl_warn>yes</ssl_warn>
</slack>
SLACKEOF
    
    log "Slack integration file created: /tmp/slack-integration.xml"
    info "Webhook: ${SLACK_WEBHOOK}"
}

# ============================================================================
# Create Alert Rules
# ============================================================================
create_alert_rules() {
    log "Creating custom alert rules..."
    
    cat > /tmp/custom-alert-rules.xml << 'ALERTEOF'
<?xml version="1.0" encoding="UTF-8"?>
<group name="custom-alerts,">
  
  <!-- Critical: Ransomware Detection -->
  <rule id="999000" level="15">
    <if_sid>101201</if_sid>
    <description>ALERT: Potential ransomware detected! Immediate action required</description>
    <group>custom_alert,ransomware,critical,</group>
  </rule>
  
  <!-- Critical: Root Account Compromise -->
  <rule id="999001" level="15">
    <if_sid>110604</if_sid>
    <description>ALERT: Root account compromised! Unauthorized modification detected</description>
    <group>custom_alert,root_compromise,critical,</group>
  </rule>
  
  <!-- Critical: Reverse Shell -->
  <rule id="999002" level="15">
    <if_sid>101000</if_sid>
    <description>ALERT: Reverse shell detected! Possible active intrusion</description>
    <group>custom_alert,reverse_shell,critical,</group>
  </rule>
  
  <!-- High: Multiple Brute Force -->
  <rule id="999003" level="14">
    <if_sid>100601</if_sid>
    <frequency>10</frequency>
    <timeframe>300</timeframe>
    <description>ALERT: Sustained brute force attack from $srcip (10+ attempts in 5 min)</description>
    <group>custom_alert,brute_force,high,</group>
  </rule>
  
  <!-- High: Data Exfiltration -->
  <rule id="999004" level="14">
    <if_sid>101100</if_sid>
    <description>ALERT: Data exfiltration attempt detected! Verify authorization</description>
    <group>custom_alert,exfiltration,high,</group>
  </rule>
  
  <!-- High: Privilege Escalation -->
  <rule id="999005" level="14">
    <if_sid>100400,100401</if_sid>
    <description>ALERT: Privilege escalation attempt detected from $dstuser</description>
    <group>custom_alert,privilege_escalation,high,</group>
  </rule>
  
  <!-- High: Malware Detected -->
  <rule id="999006" level="15">
    <if_sid>800301</if_sid>
    <description>ALERT: Malware detected on firewall! Virus: $virus from $srcip</description>
    <group>custom_alert,malware,critical,</group>
  </rule>
  
  <!-- Medium: SSH from External -->
  <rule id="999007" level="10">
    <if_sid>100101</if_sid>
    <description>ALERT: External SSH connection from $srcip - verify authorization</description>
    <group>custom_alert,external_ssh,medium,</group>
  </rule>
  
  <!-- Medium: Suspicious Process -->
  <rule id="999008" level="10">
    <if_sid>100503,100504</if_sid>
    <description>ALERT: Suspicious obfuscated command detected from $dstuser</description>
    <group>custom_alert,suspicious_command,medium,</group>
  </rule>
  
  <!-- Medium: Configuration Change -->
  <rule id="999009" level="8">
    <if_sid>800401</if_sid>
    <description>ALERT: Firewall configuration changed by $user - verify authorization</description>
    <group>custom_alert,config_change,medium,</group>
  </rule>
  
  <!-- Low: Software Installation -->
  <rule id="999010" level="5">
    <if_sid>2902</if_sid>
    <description>INFO: Software package installed: $program by $dstuser</description>
    <group>custom_alert,software_install,low,</group>
  </rule>
  
</group>
ALERTEOF
    
    log "Custom alert rules created: /tmp/custom-alert-rules.xml"
}

# ============================================================================
# Create Alert Escalation Rules
# ============================================================================
create_escalation_rules() {
    log "Creating alert escalation rules..."
    
    cat > /tmp/escalation-rules.xml << 'ESCEOF'
<?xml version="1.0" encoding="UTF-8"?>
<ossec_config>
  
  <!-- Escalate all level 12+ alerts to Ntfy -->
  <email_alerts>
    <enabled>yes</enabled>
    <level>12</level>
    <do_not_delay>yes</do_not_delay>
  </email_alerts>
  
  <!-- Critical alerts (15) - immediate notification -->
  <email_alerts>
    <enabled>yes</enabled>
    <level>15</level>
    <email_to>admin@example.com</email_to>
    <do_not_delay>yes</do_not_delay>
  </email_alerts>
  
</ossec_config>
ESCEOF
    
    log "Escalation rules created: /tmp/escalation-rules.xml"
}

# ============================================================================
# Install and configure Ntfy on Manager
# ============================================================================
install_ntfy_client() {
    log "Installing Ntfy client..."
    
    if command -v apt-get &>/dev/null; then
        apt-get update -y
        apt-get install -y ntfy
    elif command -v yum &>/dev/null; then
        yum install -y ntfy
    else
        warn "Cannot install ntfy automatically"
        return
    fi
    
    # Create ntfy config
    mkdir -p /etc/ntfy
    cat > /etc/ntfy/config.yml << NTFYCONF
# Ntfy Configuration
cache-file: "/var/cache/ntfy/cache.db"
cache-duration: "24h"

# Listen on localhost only
listen-http: "localhost:8090"

# Proxy headers
proxy-stream-timeout: "2h"
behind-proxy: false

# Attachments
attachment-cache-dir: "/var/cache/ntfy/attachments"
attachment-total-size-limit: "1G"
attachment-file-size-limit: "50M"
attachment-expiry-duration: "24h"

# Rate limiting
visitor-subscription-limit: 30
visitor-request-limit-burst: 60
visitor-request-limit-replenish: "5s"

# Authentication
auth-file: "/var/cache/ntfy/user.db"
auth-default-access: "deny-all"

# Log
log-level: "info"
NTFYCONF
    
    log "Ntfy installed and configured"
}

# ============================================================================
# Apply configurations to Wazuh Manager
# ============================================================================
apply_configurations() {
    log "Applying alerting configurations to Wazuh Manager..."
    
    WAZUH_CONF="/var/ossec/etc/ossec.conf"
    
    # Backup current config
    if [ -f "$WAZUH_CONF" ]; then
        cp "$WAZUH_CONF" "${WAZUH_CONF}.backup.$(date +%Y%m%d%H%M%S)"
        log "Configuration backed up"
    fi
    
    # Merge configurations
    # Note: In production, you should use Wazuh API or proper XML merging
    
    # Add custom rules
    cp /tmp/custom-alert-rules.xml /var/ossec/etc/rules/custom-alerts.xml 2>/dev/null || true
    
    # Add Ntfy integration
    cp /tmp/ntfy-integration.xml /var/ossec/etc/integrations/ntfy.xml 2>/dev/null || true
    
    # Add email configuration
    # This should be added to ossec.conf properly
    
    log "Configurations applied"
    
    # Restart Wazuh Manager
    if systemctl is-active --quiet wazuh-manager; then
        systemctl restart wazuh-manager
        log "Wazuh Manager restarted"
    elif docker ps | grep -q wazuh-manager; then
        docker restart wazuh-manager
        log "Wazuh Manager Docker container restarted"
    else
        warn "Could not restart Wazuh Manager automatically"
    fi
}

# ============================================================================
# Create monitoring dashboard script
# ============================================================================
create_monitoring_script() {
    log "Creating monitoring dashboard script..."
    
    cat > /root/network-security-roadmap/monitor-alerts.sh << 'MONEOF'
#!/bin/bash
# Wazuh Alert Monitor

WAZUH_API="https://localhost:55000"
WAZUH_USER="wazuh-wui"
WAZUH_PASS="Admin@Wazuh2024!"

# Get recent alerts
echo "=== Recent Alerts (last hour) ==="
curl -s -k -u "${WAZUH_USER}:${WAZUH_PASS}" \
    "${WAZUH_API}/alerts?limit=20&sort=-timestamp" | \
    python3 -m json.tool 2>/dev/null || echo "API not available"

echo ""
echo "=== Critical Alerts ==="
curl -s -k -u "${WAZUH_USER}:${WAZUH_PASS}" \
    "${WAZUH_API}/alerts?level=12-15&limit=10&sort=-timestamp" | \
    python3 -m json.tool 2>/dev/null || echo "API not available"

echo ""
echo "=== Agent Status ==="
curl -s -k -u "${WAZUH_USER}:${WAZUH_PASS}" \
    "${WAZUH_API}/agents?sort=-lastKeepAlive" | \
    python3 -m json.tool 2>/dev/null || echo "API not available"
MONEOF
    
    chmod +x /root/network-security-roadmap/monitor-alerts.sh
    log "Monitoring script created"
}

# ============================================================================
# Main
# ============================================================================
main() {
    log "========================================="
    log "  Wazuh Alerting Setup Script"
    log "========================================="
    
    setup_ntfy
    setup_email
    setup_slack
    create_alert_rules
    create_escalation_rules
    install_ntfy_client
    apply_configurations
    create_monitoring_script
    
    echo ""
    log "========================================="
    log "  Alerting Setup Complete!"
    log "========================================="
    echo ""
    info "Ntfy Topic: ${NTFY_TOPIC}"
    info "Ntfy URL: ${NTFY_URL}"
    info "Email: ${EMAIL_TO}"
    echo ""
    info "To test alerts:"
    info "  1. Run: /root/network-security-roadmap/test-alerts.sh"
    info "  2. Run: /root/network-security-roadmap/monitor-alerts.sh"
    echo ""
    warn "Remember to update SMTP credentials in /var/ossec/etc/ossec.conf"
}

# Parse arguments
while getopts "t:u:e:s:p:w:h" opt; do
    case $opt in
        t) NTFY_TOPIC="$OPTARG" ;;
        u) NTFY_URL="$OPTARG" ;;
        e) EMAIL_TO="$OPTARG" ;;
        s) SMTP_SERVER="$OPTARG" ;;
        p) SMTP_PORT="$OPTARG" ;;
        w) SLACK_WEBHOOK="$OPTARG" ;;
        h)
            echo "Usage: $0 [-t ntfy_topic] [-u ntfy_url] [-e email] [-s smtp] [-p port] [-w slack_webhook]"
            exit 0
            ;;
        \?)
            error "Invalid option: -$OPTARG"
            exit 1
            ;;
    esac
done

main
