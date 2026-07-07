# Packet Flow & Security Standards
> آخرین بهروزرسانی: 2026-07-08

---

## 1. نقشه کلی Packet Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                        اینترنت (ISP)                            │
│                  ISP Gateway: DHCP/Static                       │
└──────────────────────────┬──────────────────────────────────────┘
                           │
                    ┌──────┴──────┐
                    │  MikroTik   │
                    │  172.16.1.3 │
                    │  WAN Router │
                    └──────┬──────┘
                           │
                    ┌──────┴──────┐
                    │ FortiGate   │
                    │ 172.16.1.1  │
                    │ NAT/Firewall│
                    └──┬───┬───┬──┘
                       │   │   │
          ┌────────────┘   │   └────────────┐
          │                │                │
   ┌──────┴──────┐  ┌─────┴─────┐  ┌──────┴──────┐
   │ VLAN 10     │  │ VLAN 20   │  │ VLAN 30     │
   │ Server      │  │ Users     │  │ CCTV        │
   │ 172.16.1.0  │  │ 172.16.2.0│  │ 172.16.3.0  │
   └──────┬──────┘  └─────┬─────┘  └──────┬──────┘
          │               │               │
    ┌─────┴─────┐   ┌─────┴─────┐   ┌─────┴─────┐
    │S4: .1.57  │   │کاربران    │   │دوربینها   │
    │Cisco: .1.2│   │AP: .2.250 │   │NVR: .3.10 │
    │MikroTik:.1.3│ │چاپگر:.2.200│  └───────────┘
    └───────────┘   └───────────┘
```

---

## 2. جریان ترافیک کلاینت

### 2.1 کاربر LAN → اینترنت
```
کاربر (VLAN 20) → FortiGate (NAT) → MikroTik → ISP → اینترنت
```
- **FortiGate:** SNAT (Source NAT) اعمال میشه
- **MikroTik:** مسیریابی به ISP
- **Port:** همه پورتها outbound مجاز

### 2.2 کاربر LAN → سرور LAN
```
کاربر (VLAN 20) → FortiGate (Inter-VLAN) → VLAN 10 → سرور
```
- **FortiGate:** Inter-VLAN routing + Firewall policy
- **Blocked:** VLAN 20 مستقیم به VLAN 10 نمیرسه

### 2.3 کاربر VPN → سرور
```
کاربر VPN → FortiGate (IPSec) → VLAN 10 → سرور
```
- **VPN Subnet:** 10.10.11.0/24
- **Gateway:** 10.10.11.1 (FortiGate)

---

## 3. ارتباط سرورها

### 3.1 VPS ↔ VPS (از طریق VPN)
```
S1 (38.60.157.146) ←→ S2 (91.107.157.214)
S1 (38.60.157.146) ←→ S3 (85.133.250.183)
S1 (38.60.157.146) ←→ S5 (89.169.55.129)
S3 (85.133.250.183) ←→ S5 (89.169.55.129)
```
- **Port:** 22022 (SSH)
- **Auth:** SSH Key + Password
- **VPN:** IPSec IKEv2

### 3.2 On-Prem ↔ VPS
```
S4 (172.16.1.57) ←→ FortiGate ←→ ISP ←→ VPSها
```
- **S4 فقط از طریق VPN قابل دسترسی**

---

## 4. Wazuh Agent Flow

```
┌─────────────┐     Port 1515      ┌─────────────┐
│ Wazuh Agent │ ─────────────────→ │ Wazuh Mgr   │
│ (S1/S2/S5)  │                    │ (S3 Docker) │
└─────────────┘                    └──────┬──────┘
                                          │
                                   Port 9200
                                          │
                                   ┌──────┴──────┐
                                   │ Wazuh       │
                                   │ Indexer     │
                                   └──────┬──────┘
                                          │
                                   ┌──────┴──────┐
                                   │ Wazuh       │
                                   │ Dashboard   │
                                   │ :2057       │
                                   └─────────────┘
```

| Agent | IP | Status | Version |
|-------|-----|--------|---------|
| S1 (edur95rk) | 38.60.157.146 | ✅ active | v4.14.6 |
| S2 (server2) | 91.107.157.214 | ❌ disconnected | v4.14.6 |
| S5 (S5-hermes) | 89.169.55.129 | ✅ active | v4.14.6 |

---

## 5. Firewall Rules (FortiGate)

| # | Source | Destination | Port | Action | NAT |
|---|--------|-------------|------|--------|-----|
| 1 | VLAN 20 | Internet | All | Allow | SNAT |
| 2 | VLAN 30 | VLAN 10 (NVR) | 80,443 | Allow | No |
| 3 | VLAN 40 | All VLANs | 22,443 | Allow | No |
| 4 | VLAN 50 | Internet | 80,443 | Allow | SNAT |
| 5 | VPN | All | All | Allow | No |
| 6 | Any | VLAN 10 | All | Deny | — |

---

## 6. استانداردهای امنیتی

### 6.1 NIST CSF 2.0

| Function | Control | Status | توضیح |
|----------|---------|--------|-------|
| **Identify** | Asset Management | ✅ | 07-asset-list.md |
| **Protect** | Access Control | ✅ | 06-access-policy.md |
| **Protect** | Data Security | ⚠️ | نیاز به رمزنگاری بیشتر |
| **Detect** | Continuous Monitoring | ✅ | Wazuh + FortiGate |
| **Respond** | Response Planning | ⚠️ | نیاز به IR Plan |
| **Recover** | Recovery Planning | ⚠️ | نیاز به Backup Plan |

### 6.2 CIS Controls v8

| Control | Status | توضیح |
|---------|--------|-------|
| CIS 1: Inventory | ✅ | Asset list موجود |
| CIS 2: Software Inventory | ⚠️ | نیاز به اسکن |
| CIS 3: Data Protection | ⚠️ | رمزنگاری داده |
| CIS 4: Secure Config | ✅ | Hardening اعمال شده |
| CIS 5: Account Management | ✅ | MFA + SSH Keys |
| CIS 6: Access Control | ✅ | least privilege |
| CIS 7: Continuous Monitoring | ✅ | Wazuh |
| CIS 8: Audit Log Management | ✅ | rsyslog مرکزی |
| CIS 9: Email Browser | ⚠️ | Anti-phishing |
| CIS 10: Malware Defenses | ✅ | FortiGate IPS/AV |
| CIS 11: Data Recovery | ⚠️ | Backup plan نیاز |
| CIS 12: Network Infrastructure | ✅ | VLAN segmentation |
| CIS 13: Network Monitoring | ✅ | FortiGate + Wazuh |
| CIS 14: Security Awareness | ⚠️ | آموزش کاربران |

### 6.3 ISO 27001

| Clause | Status | توضیح |
|--------|--------|-------|
| A.5.1 | ⚠️ | Information Security Policies - نیاز به مستندسازی |
| A.6.1 | ✅ | Organization of information security |
| A.7.1 | ✅ | Physical security (datacenter) |
| A.8.1 | ✅ | Asset management |
| A.8.2 | ⚠️ | Information classification |
| A.8.3 | ✅ | Media handling |
| A.9.1 | ✅ | Access control |
| A.9.2 | ✅ | User access management |
| A.9.4 | ✅ | System access control |
| A.10.1 | ⚠️ | Cryptographic controls |
| A.12.1 | ✅ | Operational procedures |
| A.12.2 | ✅ | Protection from malware |
| A.12.3 | ⚠️ | Backup |
| A.12.4 | ✅ | Logging and monitoring |
| A.12.6 | ✅ | Vulnerability management |
| A.13.1 | ✅ | Network security management |
| A.14.1 | ⚠️ | Secure development |
| A.16.1 | ⚠️ | Incident management |
| A.17.1 | ⚠️ | Business continuity |
| A.18.1 | ⚠️ | Compliance |

### 6.4 MITRE ATT&CK Coverage

| Tactic | Technique | Detection | Status |
|--------|-----------|-----------|--------|
| **Reconnaissance** | Active Scanning | Wazuh IPS | ✅ |
| **Resource Dev** | Compromise Accounts | MFA + SSH Keys | ✅ |
| **Initial Access** | Exploit Public App | FortiGate IPS | ✅ |
| **Initial Access** | Phishing | ⚠️ | نیاز |
| **Execution** | Command Script | Wazuh Sysmon | ⚠️ |
| **Persistence** | Valid Accounts | SSH Key mgmt | ✅ |
| **Priv Esc** | Exploitation | CIS Benchmark | ✅ |
| **Defense Evasion** | Disable Tools | Wazuh integrity | ✅ |
| **Credential Access** | Brute Force | fail2ban | ✅ |
| **Discovery** | Network Scan | Wazuh agent | ✅ |
| **Lateral Movement** | Remote Services | SSH + VPN | ✅ |
| **Collection** | Data from Locals | ⚠️ | نیاز |
| **Exfiltration** | Exfil over C2 | FortiGate DPI | ⚠️ |
| **Impact** | Data Destruction | Backup plan | ⚠️ |

---

## 7. توصیههای امنیتی

### فوری (P0)
1. **S2 Agent reconnect** — Agent disconnected هست
2. **HTTPS برای پنل ادمین** — Self-signed cert
3. **Rate limiting** — Brute-force protection

### مهم (P1)
4. **Incident Response Plan** — مستندسازی
5. **Backup Plan** — خودکار + offsite
6. **Vulnerability Scanning** — ماهانه
7. **Security Awareness** — آموزش کاربران

### بهبود (P2)
8. **SIEM Integration** — Wazuh + FortiAnalyzer
9. **Network Segmentation** — Micro-segmentation
10. **Zero Trust Architecture** —逐步 پیادهسازی

---

## 8. فایلهای مرجع

| فایل | توضیح |
|------|-------|
| `01-physical-diagram.md` | نقشه فیزیکی |
| `02-logical-diagram.md` | نقشه منطقی |
| `04-ip-plan.md` | برنامه IP |
| `05-vlan-plan.md` | برنامه VLAN |
| `06-access-policy.md` | سیاست دسترسی |
| `07-asset-list.md` | لیست دارایی |
| `fortigate-config.md` | کانفیگ FortiGate |
| `08-naming-convention.md` | قرارداد نامگذاری |
