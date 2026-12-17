# Custom MOTD for linux server

filename : custom-motd.sh

⚡ VIKING SERVER – Custom SSH MOTD Dashboard

A professional, lightweight Linux SSH login dashboard built with Bash. Transform your default Kali Linux SSH welcome message into a real-time server monitoring dashboard.

Display CPU usage, RAM, disk storage, network traffic, listening ports, security information, running services, Docker status, and top processes directly inside your terminal whenever you connect through SSH.

!Platform !Architecture !Language !License

📸 Dashboard Preview
text
╔══════════════════════════════════════════════════════╗
║             VIKING SERVER - SYSTEM STATUS            ║
╠══════════════════════════════════════════════════════╣
║  SYSTEM INFORMATION                                  ║
║  Hostname       : kali                                ║
║  OS             : Kali GNU/Linux                      ║
║  Kernel         : 3.18.140-perf                       ║
║  Architecture   : aarch64                             ║
║  Uptime         : 3 weeks, 6 days                     ║
║  Server Time    : 2026-12-17 08:50:21                 ║
╠══════════════════════════════════════════════════════╣
║  HARDWARE STATUS                                     ║
║  CPU Usage      : HEALTHY 2%                          ║
║  CPU Cores      : 8                                   ║
║  CPU Temp       : 42 C                                ║
║  RAM Usage      : HEALTHY 1.7Gi / 3.5Gi              ║
║  RAM Available  : 1.8Gi                               ║
║  Swap Usage     : 0Mi                                 ║
╠══════════════════════════════════════════════════════╣
║  STORAGE                                             ║
║  Root Disk      : WARNING 75%                         ║
║  Disk Free      : 12GB                                ║
║  Disk Total     : 34GB                                ║
╠══════════════════════════════════════════════════════╣
║  NETWORK                                             ║
║  Private IP     : 192.168.18.29                       ║
║  RX Traffic     : 1.2GB                               ║
║  TX Traffic     : 450MB                               ║
╠══════════════════════════════════════════════════════╣
║  PORT MONITOR                                        ║
║  TCP Listening  : 5                                   ║
║  UDP Bound      : 3                                   ║
╠══════════════════════════════════════════════════════╣
║  SECURITY                                            ║
║  Failed Logins  : 3                                   ║
║  Active Users   : 1                                   ║
║  SSH Sessions   : 1                                   ║
╠══════════════════════════════════════════════════════╣
║  SERVICES                                            ║
║  SSH            : ACTIVE                              ║
║  Cron           : ACTIVE                              ║
║  Docker         : NOT INSTALLED                       ║
╠══════════════════════════════════════════════════════╣
║              WELCOME BACK, VIKING!                    ║
║             SERVER MONITORING ACTIVE                ║
╚══════════════════════════════════════════════════════╝


Preview values are illustrative. Actual values are collected from the server.

✨ Features
🖥️ System Information
Hostname and operating system.
Linux kernel version.
CPU architecture.
Server uptime.
Current server date and time.
⚙️ Hardware Monitoring
CPU model and core count.
CPU utilization.
CPU temperature (if supported).
Total and used RAM.
Available memory.
Swap utilization.
💾 Storage Monitoring
Root filesystem usage.
Total disk capacity.
Available disk space.
Automatic storage health indicators.
🌐 Network Monitoring
Private IP address.
Network interfaces.
Received network traffic (RX).
Transmitted network traffic (TX).
🔌 Port Monitoring
TCP listening ports.
UDP bound ports.
Listening socket information.
Associated process information when available.
🔐 Security Monitoring
Previous login information.
Failed SSH password attempts from retained authentication logs.
Currently logged-in users.
Established TCP connections.
⚡ Service Monitoring
SSH service status.
Cron service status.
Networking service status.
Docker availability.
Running Docker container count.
📊 Process Monitoring
Highest CPU-consuming process.
Highest memory-consuming process.
🎨 Color-coded Health Indicators
Color	Status	Meaning
🟢 Green	Healthy	Normal operating conditions
🟡 Yellow	Warning	Approaching configured thresholds
🔴 Red	Critical	Threshold exceeded or service inactive
🛠️ Requirements
Linux-based operating system.
Bash shell.
Root privileges for complete system information.
SSH server for automatic SSH login display.

Recommended utilities:

bash
apt update
apt install iproute2 procps net-tools


The dashboard uses standard Linux interfaces such as /proc and /sys, with fallbacks for older environments.

🚀 Installation
1. Connect to your server
bash
ssh root@YOUR_SERVER_IP

2. Open the MOTD file
bash
nano /etc/profile.d/custom-motd.sh

3. Add the dashboard script

Paste the complete VIKING MOTD Bash script into the file.

4. Make it executable
bash
chmod +x /etc/profile.d/custom-motd.sh

5. Test the dashboard
bash
bash /etc/profile.d/custom-motd.sh

6. Reconnect through SSH
bash
exit
ssh root@YOUR_SERVER_IP


Your custom VIKING dashboard should now appear automatically when an interactive Bash login shell loads the profile.

⚙️ Configuration

Health thresholds can be customized inside the script.

Metric	Warning	Critical
CPU Usage	70%	90%
RAM Usage	75%	90%
Disk Usage	75%	90%
CPU Temperature	65°C	80°C
Failed Logins	6	15

Adjust these values according to your server hardware and requirements.

🔍 Useful Commands

Manually display the dashboard:

bash
bash /etc/profile.d/custom-motd.sh


Check Bash syntax:

bash
bash -n /etc/profile.d/custom-motd.sh


Check listening ports:

bash
ss -tulnp


Check memory:

bash
free -h


Check storage:

bash
df -h


Check system uptime:

bash
uptime


Check active users:

bash
who

📁 Project Structure
text
/etc/profile.d/
└── custom-motd.sh


The entire dashboard is maintained in a single Bash script.

No database, web server, external monitoring service, or additional dashboard application is required.

🔒 Security & Privacy
The dashboard is read-only and does not intentionally modify system services or firewall rules.
It does not open or close network ports.
It does not send monitoring data to external servers.
Public IP lookup is not performed.
Root access provides more complete process and socket information.
Authentication log availability depends on the system's logging configuration.

Note: The dashboard is a lightweight administrative overview, not a replacement for a dedicated security monitoring or intrusion detection system.

⚠️ Compatibility

Developed with older Kali Linux ARM64 environments in mind.

Some features depend on hardware and installed utilities:

CPU temperature requires an exposed thermal sensor.
Docker information requires Docker to be installed.
Port ownership requires suitable socket utilities and permissions.
Failed login counts require accessible authentication logs.
Service monitoring depends on systemd or traditional service scripts.

Unavailable metrics may be displayed as unavailable rather than indicating a system failure.

🧹 Uninstallation

Remove the custom login script:

bash
rm -f /etc/profile.d/custom-motd.sh


This removes the custom dashboard launcher.

If you previously disabled Kali's original MOTD scripts, restore their original executable permissions from your backup rather than blindly enabling every script.

🗺️ Future Improvements

Planned ideas:

Live network speed monitoring (KB/s and MB/s).
Dedicated SSH connection tracking.
New listening-port change alerts.
Telegram SSH login notifications.
Disk health monitoring.
Better temperature sensor support.
Historical system health tracking.
Configurable dashboard width.
Additional service monitoring.
Overall server health score.
🤝 Contributing

Suggestions, bug reports, and improvements are welcome.

Fork the repository.
Create a feature branch.
Commit your changes.
Submit a pull request.
📜 License

This project is intended to be distributed under the MIT License. Add a LICENSE file containing the MIT license text before publishing it under that license.

👨‍💻 Project

VIKING SERVER – Custom SSH MOTD Dashboard

A lightweight way to turn every SSH login into a professional server status overview.

Built with Bash. Designed for Linux. Made for server administrators.

⭐ If you find this project useful, consider starring the repository!
