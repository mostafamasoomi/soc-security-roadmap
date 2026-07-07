#!/bin/bash
# ============================================================================
# FortiGate Log Forwarding Setup
# Configure FortiGate → Wazuh forwarding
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

# Configuration
WAZUH_MANAGER="85.133.250.183"
FORTIGATE_SSH="admin"
FORTIGATE_PASS=""
SYSLOG_PORT="514"
SOURCE_IP="172.16.1.1"  # FortiGate IP

# ============================================================================
# Generate FortiGate CLI Commands
# ============================================================================
generate_fortigate_commands() {
    log "Generating FortiGate syslog configuration commands..."
    
    cat > /root/network-security-roadmap/fortigate-cli-commands.txt << 'FORTICLI'
# ============================================================
# FortiGate Syslog Forwarding to Wazuh
# Execute these commands on FortiGate CLI
# ============================================================

# Step 1: Configure Syslog Server
config log syslogd setting
    set status enable
    set server "85.133.250.183"
    set port 514
    set source-ip "172.16.1.1"
    set mode udp
    set format cef
    set interface "wan1"
    set localid "fortigate-wazuh"
    set max-log-length 2048
    set facility local0
    set severity information
end

# Step 2: Configure Syslog Filter (what to send)
config log syslogd filter
    set severity information
    set forward-traffic enable
    set local-traffic enable
    set multicast-traffic enable
    set sniffer-traffic enable
    set anomaly enable
    set vpn enable
    set ssh enable
    set ssl-login enable
    set disk-usage enable
    set firewall-address enable
    set center-station enable
    set cifs-enable enable
    set deleted-event-log enable
    set function enable
    set virtual-patch enable
    set tunnel-acct enable
    set tunnel-user enable
    set tunnel-incoming-bytes enable
    set tunnel-outgoing-bytes enable
    set tunnel-incoming-packets enable
    set tunnel-outgoing-packets enable
end

# Step 3: Enable logging for all policies
config log policy list
    set global-policy enable
end

# Step 4: Configure individual log types
config log memory setting
    set status enable
    set disk-almost-full-threshold 80
    set explicit-log-immediate enable
    set max-log-age 1
    set log-packet disable
end

# Step 5: Enable logging for specific event types
config log eventcorrelation setting
    set status enable
    set stats-period 5
end

# Step 6: Configure IPS logging
config log ips setting
    set status enable
    set packet-log-history enable
    set packet-log-protocol http
    set packet-log-protocol https
    set packet-log-protocol smtp
    set packet-log-protocol ftp
    set packet-log-protocol imap
    set packet-log-protocol pop3
    set packet-log-protocol smb
    set packet-log-protocol ssh
    set packet-log-protocol telnet
    set packet-log-protocol dns
    set packet-log-protocol nfs
    set packet-log-protocol rdp
    set packet-log-protocol sip
    set packet-log-protocol tftp
    set packet-log-protocol mgcp
    set packet-log-protocol gtp
    set packet-log-protocol icmp
    set packet-log-protocol icmp6
    set packet-log-protocol pim
    set packet-log-protocol arp
    set packet-log-protocol esp
    set packet-log-protocol gre
    set packet-log-protocol ipsec
    set packet-log-protocol isakmp
    set packet-log-protocol l2tp
    set packet-log-protocol pppoe
end

# Step 7: Configure application control logging
config log app-ctrl setting
    set status enable
    set local-traffic enable
    set extended-logging enable
    set custom-service enable
    set mem-limit 1024
end

# Step 8: Configure Web Filter logging
config log webfilter setting
    set status enable
    set local-traffic enable
    set extended-logging enable
    set url-filter-results enable
    set content-type enable
    set username enable
    set forward-server enable
    set profile-mode enable
    set profile-name enable
end

# Step 9: Configure DNS Filter logging
config log dnsfilter setting
    set status enable
    set local-traffic enable
    set extended-logging enable
    set domain-filter-results enable
end

# Step 10: Configure SSL VPN logging
config log sslvpn setting
    set status enable
    set login-success-log enable
    set login-failure-log enable
    set logout-log enable
    set session-add-log enable
    set session-delete-log enable
    set session-timeout-log enable
    set session-error-log enable
    set tunnel-down-log enable
    set tunnel-up-log enable
    set tunnel-stats-log enable
    set tunnel-stats-interval 300
end

# Step 11: Verify configuration
execute log display
execute log filter field type event
execute log display

FORTICLI
    
    log "FortiGate CLI commands generated: /root/network-security-roadmap/fortigate-cli-commands.txt"
}

# ============================================================================
# Configure Wazuh Manager to receive FortiGate logs
# ============================================================================
configure_wazuh_receiver() {
    log "Configuring Wazuh Manager to receive FortiGate syslog..."
    
    cat > /tmp/wazuh-fortigate-receiver.xml << 'XML'
<!-- Wazuh Remote Receiver for FortiGate -->
<ossec_config>
  
  <!-- Syslog Receiver for FortiGate -->
  <remote>
    <connection>syslog</connection>
    <port>514</port>
    <protocol>udp</protocol>
    <allowed-ips>172.16.0.0/12</allowed-ips>
    <allowed-ips>10.0.0.0/8</allowed-ips>
    <allowed-ips>192.168.0.0/16</allowed-ips>
    <local_ip>0.0.0.0</local_ip>
    <queue_size>131072</queue_size>
    <ipv6>no</ipv6>
  </remote>
  
  <!-- Log Format for FortiGate -->
  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/fortigate/fortigate.log</location>
  </localfile>
  
  <!-- Syslog Input -->
  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/syslog</location>
  </localfile>
  
  <!-- CEF Format Support -->
  <localfile>
    <log_format>json</log_format>
    <location>/var/log/fortigate/fortigate-cef.json</location>
  </localfile>
  
</ossec_config>
XML
    
    log "Wazuh receiver configuration created: /tmp/wazuh-fortigate-receiver.xml"
    
    # Create directory for FortiGate logs
    mkdir -p /var/log/fortigate
    chmod 750 /var/log/fortigate
    
    log "FortiGate log directory created: /var/log/fortigate"
}

# ============================================================================
# Create Firewall rules for syslog
# ============================================================================
create_firewall_rules() {
    log "Creating firewall rules for syslog reception..."
    
    cat > /root/network-security-roadmap/firewall-syslog-rules.sh << 'FWEOF'
#!/bin/bash
# Firewall rules to allow syslog from FortiGate

# Allow UDP 514 from FortiGate network
iptables -A INPUT -p udp --dport 514 -s 172.16.0.0/12 -j ACCEPT
iptables -A INPUT -p udp --dport 514 -s 10.0.0.0/8 -j ACCEPT
iptables -A INPUT -p udp --dport 514 -s 192.168.0.0/16 -j ACCEPT

# Allow TCP 514 (if using TCP)
iptables -A INPUT -p tcp --dport 514 -s 172.16.0.0/12 -j ACCEPT

# Save rules
if command -v iptables-save &>/dev/null; then
    iptables-save > /etc/iptables/rules.v4
    echo "Rules saved"
else
    echo "iptables-save not found, rules not persisted"
fi

echo "Firewall rules configured for syslog"
FWEOF
    
    chmod +x /root/network-security-roadmap/firewall-syslog-rules.sh
    log "Firewall rules script created"
}

# ============================================================================
# Create monitoring script for FortiGate logs
# ============================================================================
create_fortigate_monitor() {
    log "Creating FortiGate log monitoring script..."
    
    cat > /root/network-security-roadmap/monitor-fortigate.sh << 'MONEOF'
#!/bin/bash
# FortiGate Log Monitor

echo "=== FortiGate Log Statistics ==="
echo ""

# Count logs by type
echo "Log types (last hour):"
echo "  Traffic: $(grep -c 'type=traffic' /var/log/fortigate/fortigate.log 2>/dev/null || echo 0)"
echo "  Event: $(grep -c 'type=event' /var/log/fortigate/fortigate.log 2>/dev/null || echo 0)"
echo "  IPS: $(grep -c 'type=ips' /var/log/fortigate/fortigate.log 2>/dev/null || echo 0)"
echo "  Virus: $(grep -c 'type=virus' /var/log/fortigate/fortigate.log 2>/dev/null || echo 0)"
echo "  Web Filter: $(grep -c 'type=webfilter' /var/log/fortigate/fortigate.log 2>/dev/null || echo 0)"
echo ""

# Recent alerts
echo "=== Recent Security Events ==="
echo ""
echo "Last 10 IPS alerts:"
grep 'type=ips' /var/log/fortigate/fortigate.log 2>/dev/null | tail -10 || echo "No IPS alerts"
echo ""

echo "Last 10 virus detections:"
grep 'type=virus' /var/log/fortigate/fortigate.log 2>/dev/null | tail -10 || echo "No virus detections"
echo ""

# Top source IPs
echo "=== Top 10 Source IPs ==="
echo ""
grep 'srcip=' /var/log/fortigate/fortigate.log 2>/dev/null | \
    grep -oP 'srcip=\K[^ ]+' | sort | uniq -c | sort -rn | head -10 || echo "No data"
echo ""

# Blocked connections
echo "=== Blocked Connections ==="
echo ""
echo "Deny count: $(grep -c 'action=deny' /var/log/fortigate/fortigate.log 2>/dev/null || echo 0)"
echo "Drop count: $(grep -c 'action=drop' /var/log/fortigate/fortigate.log 2>/dev/null || echo 0)"
echo ""

# Connection to Wazuh
echo "=== Wazuh Connection ==="
echo ""
echo "Last syslog send time:"
ls -la /var/log/fortigate/fortigate.log 2>/dev/null || echo "Log file not found"
echo ""
echo "Syslog queue status:"
netstat -ulnp | grep :514 2>/dev/null || echo "Syslog port not active"
MONEOF
    
    chmod +x /root/network-security-roadmap/monitor-fortigate.sh
    log "FortiGate monitoring script created"
}

# ============================================================================
# Create FortiGate to Wazuh mapping documentation
# ============================================================================
create_mapping_doc() {
    log "Creating FortiGate-Wazuh field mapping documentation..."
    
    cat > /root/network-security-roadmap/fortigate-wazuh-mapping.md << 'MAP'
# FortiGate to Wazuh Field Mapping

## Log Format Conversion

### FortiGate Syslog → Wazuh CEF

| FortiGate Field | Wazuh Field | Description |
|----------------|-------------|-------------|
| `devname` | `agent.name` | Device name |
| `logid` | `id` | Log ID |
| `type` | `data.type` | Log type |
| ` subtype` | `data.subtype` | Log subtype |
| `vd` | `data.vdom` | Virtual domain |
| `date` | `timestamp` | Date |
| `time` | `timestamp` | Time |
| `action` | `data.action` | Action (accept/deny/drop) |
| `srcip` | `src_ip` | Source IP |
| `srcport` | `src_port` | Source port |
| `srcintf` | `data.src_interface` | Source interface |
| `dstip` | `dst_ip` | Destination IP |
| `dstport` | `dst_port` | Destination port |
| `dstintf` | `data.dst_interface` | Destination interface |
| `proto` | `data.protocol` | Protocol |
| `service` | `data.service` | Service name |
| `appid` | `data.app_id` | Application ID |
| `app` | `data.application` | Application name |
| `user` | `data.user` | Username |
| `group` | `data.group` | User group |
| `dstuser` | `data.dst_user` | Destination user |
| `policyid` | `data.policy_id` | Policy ID |
| `poluuid` | `data.policy_uuid` | Policy UUID |
| `sessionid` | `data.session_id` | Session ID |
| `transip` | `data.nat_ip` | NAT IP |
| `transport` | `data.nat_port` | NAT port |
| `duration` | `data.duration` | Duration |
| `bytes` | `data.bytes` | Bytes transferred |
| `sentbyte` | `data.bytes_sent` | Bytes sent |
| `rcvdbyte` | `data.bytes_received` | Bytes received |
| `msg` | `message` | Log message |
| `app风险` | `data.risk` | Application risk level |

## Alert Mapping

### FortiGate Event Types → Wazuh Rules

| FortiGate Event | Wazuh Rule ID | Severity |
|----------------|---------------|----------|
| Traffic Allowed | 800200 | Low (3) |
| Traffic Denied | 800201 | Medium (5) |
| Traffic Dropped | 800202 | Medium (5) |
| IPS Alert | 800300 | High (12) |
| Virus Detected | 800301 | Critical (15) |
| Web Filter Block | 800302 | Medium (8) |
| VPN Login Success | 800305 | Low (5) |
| VPN Login Failure | 800306 | High (10) |
| Config Change | 800401 | High (10) |
| Port Scan | 800500 | High (12) |
| DDoS Attack | 800501 | Critical (14) |
| SQL Injection | 800503 | High (12) |
| XSS Attempt | 800504 | High (12) |

## MITRE ATT&CK Mapping

| FortiGate Event | MITRE Tactic | Technique |
|----------------|-------------|-----------|
| IPS Alert | Initial Access | T1190 - Exploit Public-Facing App |
| Virus Detection | Execution | T1204 - User Execution |
| Port Scan | Discovery | T1046 - Network Service Scanning |
| Brute Force | Credential Access | T1110 - Brute Force |
| DDoS | Impact | T1499 - Endpoint DoS |
| SQL Injection | Initial Access | T1190 - Exploit Public-Facing App |
| VPN Anomaly | Lateral Movement | T1133 - External Remote Services |

## Dashboard Queries

### High-Severity FortiGate Events
```
rule.id >= 800300 AND rule.id <= 800505
```

### Blocked Connections
```
data.type: "traffic" AND data.action: ("deny" OR "drop")
```

### Malware Detections
```
rule.groups: "fortigate,virus,malware"
```

### VPN Activity
```
rule.groups: "fortigate,vpn"
```
MAP
    
    log "Field mapping documentation created"
}

# ============================================================================
# Main
# ============================================================================
main() {
    log "========================================="
    log "  FortiGate → Wazuh Forwarding Setup"
    log "========================================="
    
    generate_fortigate_commands
    configure_wazuh_receiver
    create_firewall_rules
    create_fortigate_monitor
    create_mapping_doc
    
    echo ""
    log "========================================="
    log "  Setup Complete!"
    log "========================================="
    echo ""
    info "Generated files:"
    info "  1. fortigate-cli-commands.txt - Execute on FortiGate"
    info "  2. wazuh-fortigate-receiver.xml - Add to Wazuh Manager"
    info "  3. firewall-syslog-rules.sh - Run on Wazuh Manager"
    info "  4. monitor-fortigate.sh - Monitor FortiGate logs"
    info "  5. fortigate-wazuh-mapping.md - Field mapping docs"
    echo ""
    warn "Steps to complete:"
    warn "  1. SSH to FortiGate and run fortigate-cli-commands.txt"
    warn "  2. Add wazuh-fortigate-receiver.xml to Wazuh Manager config"
    warn "  3. Run firewall-syslog-rules.sh on Wazuh Manager"
    warn "  4. Restart Wazuh Manager"
}

main
