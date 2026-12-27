#!/bin/bash
# Installs the Wazuh agent and audit rules on the target. Run with sudo while net0 is still attached.
# Needs audit.rules in the same folder. Keep VERSION the same as the manager, never newer.
set -euo pipefail
VERSION=4.14.10-1
MANAGER=10.10.10.10
cd "$(dirname "$0")"
export DEBIAN_FRONTEND=noninteractive

# Wazuh package repository, with its signing key
curl -fsSL https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --dearmor --yes -o /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
apt-get update -q
WAZUH_MANAGER=$MANAGER WAZUH_AGENT_NAME=target apt-get install -y -q "wazuh-agent=$VERSION"
apt-mark hold wazuh-agent

# Audit rules
install -m 640 audit.rules /etc/audit/rules.d/lab.rules
augenrules --load
systemctl enable auditd

# Send the audit log to Wazuh (same block as ossec-localfile.xml)
CONF=/var/ossec/etc/ossec.conf
if ! grep -q '/var/log/audit/audit.log' "$CONF"; then
  cat >> "$CONF" <<'XML'
<ossec_config>
  <localfile>
    <location>/var/log/audit/audit.log</location>
    <log_format>audit</log_format>
  </localfile>
</ossec_config>
XML
fi
systemctl daemon-reload
systemctl enable wazuh-agent
systemctl restart wazuh-agent
