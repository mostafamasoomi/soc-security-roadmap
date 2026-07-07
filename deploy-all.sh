#!/bin/bash
# ============================================================================
# Deploy Wazuh Agents to All Servers
# ============================================================================

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Server Configuration
WAZUH_MANAGER="85.133.250.183"

# Server list: NAME|IP|SSH_PORT|SSH_PASS
SERVERS=(
    "S1|38.60.157.146|22022|Itsg@2019"
    "S2|91.107.157.214|22022|6dfsxz8i4q9mr2sdt8o0"
    "S3|85.133.250.183|22022|7eWc#2FoTEk"
    "S5|89.169.55.129|22022|Itsg@2019"
)

# Helper functions
log() { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[-]${NC} $1"; }
info() { echo -e "${BLUE}[i]${NC} $1"; }

# Check prerequisites
check_prerequisites() {
    log "Checking prerequisites..."
    
    if ! command -v sshpass &> /dev/null; then
        warn "sshpass not found. Installing..."
        apt-get update && apt-get install -y sshpass
    fi
    
    if ! command -v ssh &> /dev/null; then
        error "SSH client not found"
        exit 1
    fi
    
    log "Prerequisites OK"
}

# Generate agent auth key on manager
generate_auth_key() {
    log "Generating agent authentication key on Manager (S3)..."
    
    sshpass -p '7eWc#2FoTEk' ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 \
        -p 22022 root@85.133.250.183 \
        "/var/ossec/bin/manage_agents -L 2>/dev/null || echo 'No agents yet'"
    
    # Generate auth key for each agent
    for server in "${SERVERS[@]}"; do
        IFS='|' read -r name ip port pass <<< "$server"
        
        if [ "$ip" == "$WAZUH_MANAGER" ]; then
            continue  # Skip manager itself
        fi
        
        log "Generating auth key for $name ($ip)..."
        
        # The key will be auto-generated during registration
        # We use the pre-shared key method
    done
}

# Deploy to a single server
deploy_to_server() {
    local name=$1
    local ip=$2
    local port=$3
    local pass=$4
    
    info "Deploying Wazuh Agent to $name ($ip)..."
    
    # Create temporary installation script
    INSTALL_SCRIPT=$(cat << 'INSTALLSCRIPT'
#!/bin/bash
set -euo pipefail

WAZUH_MANAGER="__MANAGER_IP__"

echo "Detecting OS..."
if [ -f /etc/os-release ]; then
    . /etc/os-release
    OS=$ID
else
    OS="unknown"
fi

echo "Installing Wazuh Agent..."

case $OS in
    ubuntu|debian)
        apt-get update -y
        apt-get install -y curl gnupg2 apt-transport-https
        curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import 2>/dev/null
        chmod 644 /usr/share/keyrings/wazuh.gpg
        echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
        apt-get update -y
        apt-get install -y wazuh-agent
        ;;
    amzn|rhel|centos|rocky|alma)
        rpm --import https://packages.wazuh.com/key/GPG-KEY-WAZUH 2>/dev/null || true
        cat > /etc/yum.repos.d/wazuh.repo << 'EOF'
[wazuh]
gpgcheck=1
gpgkey=https://packages.wazuh.com/key/GPG-KEY-WAZUH
enabled=1
name=stable-$basearch
baseurl=https://packages.wazuh.com/4.x/yum/
protect=1
EOF
        yum install -y wazuh-agent
        ;;
    *)
        echo "Unknown OS: $OS - attempting DEB install"
        apt-get update -y && apt-get install -y wazuh-agent || yum install -y wazuh-agent
        ;;
esac

echo "Configuring Agent..."

cat > /var/ossec/etc/ossec.conf << 'CONF'
<ossec_config>
  <client>
    <server>
      <address>__MANAGER_IP__</address>
      <port>1514</port>
      <protocol>tcp</protocol>
    </server>
    <auto_restart>yes</auto_restart>
    <notify_time>10</notify_time>
    <time-reconnect>60</time-reconnect>
  </client>

  <syscheck>
    <disabled>no</disabled>
    <frequency>43200</frequency>
    <scan_on_start>yes</scan_on_start>
    <alert_new_files>yes</alert_new_files>
    <directories check_all="yes" reported="yes" realtime="yes">/etc,/usr/bin,/usr/sbin</directories>
    <directories check_all="yes" reported="yes">/bin,/sbin</directories>
    <directories check_all="yes" reported="yes" realtime="yes">/root/.ssh</directories>
    <directories check_all="yes" reported="yes" realtime="yes">/home</directories>
  </syscheck>

  <rootcheck>
    <disabled>no</disabled>
    <check_files>yes</check_files>
    <check_trojans>yes</check_trojans>
    <check_dev>yes</check_dev>
    <check_sys>yes</check_sys>
    <check_pids>yes</check_pids>
    <check_ports>yes</check_ports>
    <frequency>43200</frequency>
    <rootkit_files>/var/ossec/etc/shared/rootkit_files.txt</rootkit_files>
    <rootkit_trojans>/var/ossec/etc/shared/rootkit_trojans.txt</rootkit_trojans>
  </rootcheck>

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

  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/syslog</location>
  </localfile>

  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/auth.log</location>
  </localfile>

  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/kern.log</location>
  </localfile>

  <localfile>
    <log_format>audit</log_format>
    <location>/var/log/audit/audit.log</location>
  </localfile>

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

</ossec_config>
CONF

# Replace manager IP
sed -i "s/__MANAGER_IP__/$WAZUH_MANAGER/g" /var/ossec/etc/ossec.conf

echo "Starting Wazuh Agent..."
systemctl enable wazuh-agent
systemctl start wazuh-agent

echo "Wazuh Agent installed and started successfully!"
echo "Agent IP: $(hostname -I | awk '{print $1}')"
echo "Manager: $WAZUH_MANAGER"
INSTALLSCRIPT
)
    
    # Replace manager IP in script
    INSTALL_SCRIPT="${INSTALL_SCRIPT//__MANAGER_IP__/$WAZUH_MANAGER}"
    
    # Write script to server and execute
    echo "$INSTALL_SCRIPT" | sshpass -p "$pass" ssh -o StrictHostKeyChecking=no -o ConnectTimeout=15 \
        -p "$port" root@"$ip" "cat > /tmp/install-wazuh.sh && chmod +x /tmp/install-wazuh.sh && /tmp/install-wazuh.sh"
    
    if [ $? -eq 0 ]; then
        log "✓ Agent deployed successfully to $name ($ip)"
    else
        error "✗ Failed to deploy agent to $name ($ip)"
        return 1
    fi
}

# Verify all agents are connected
verify_agents() {
    log "Verifying agent connections on Manager (S3)..."
    
    sshpass -p '7eWc#2FoTEk' ssh -o StrictHostKeyChecking=no \
        -p 22022 root@85.133.250.183 \
        "sleep 10 && /var/ossec/bin/agent_control -l 2>/dev/null || docker exec wazuh-manager /var/ossec/bin/agent_control -l 2>/dev/null || echo 'Check manager manually'"
}

# Configure Agent Groups
configure_groups() {
    log "Configuring Agent Groups on Manager..."
    
    # Create groups
    sshpass -p '7eWc#2FoTEk' ssh -o StrictHostKeyChecking=no \
        -p 22022 root@85.133.250.183 << 'EOF'
        # Create agent groups
        /var/ossec/bin/agent_groups -a -g "linux-servers" -f 2>/dev/null || true
        /var/ossec/bin/agent_groups -a -g "iran-servers" -f 2>/dev/null || true
        /var/ossec/bin/agent_groups -a -g "germany-servers" -f 2>/dev/null || true
        
        echo "Agent groups configured"
EOF
}

main() {
    log "========================================="
    log "  Wazuh Agent Deployment Script"
    log "  Target Manager: $WAZUH_MANAGER"
    log "========================================="
    
    check_prerequisites
    
    local success_count=0
    local fail_count=0
    
    for server in "${SERVERS[@]}"; do
        IFS='|' read -r name ip port pass <<< "$server"
        
        echo ""
        info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        info "  Deploying to: $name ($ip)"
        info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        
        # Test SSH connection first
        if sshpass -p "$pass" ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 \
            -p "$port" root@"$ip" "echo 'SSH OK'" &>/dev/null; then
            log "SSH connection to $name verified"
            
            if deploy_to_server "$name" "$ip" "$port" "$pass"; then
                ((success_count++))
            else
                ((fail_count++))
            fi
        else
            error "Cannot connect to $name via SSH"
            ((fail_count++))
        fi
    done
    
    echo ""
    log "========================================="
    log "  Deployment Summary"
    log "========================================="
    log "  Successful: $success_count"
    log "  Failed: $fail_count"
    log "========================================="
    
    if [ $fail_count -gt 0 ]; then
        warn "Some deployments failed. Check errors above."
    fi
    
    # Verify connections
    verify_agents
    
    log "Deployment complete!"
}

main "$@"
