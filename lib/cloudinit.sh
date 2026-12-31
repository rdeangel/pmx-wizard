# shellcheck shell=bash
# lib/cloudinit.sh — cloud-init templates and user-data. Sourced by pmx-wizard.sh; not executable on its own.
# Initialize cloud-init templates
initialize_cloudinit_templates() {
    # Create default cloud-init templates if they don't exist

    # Makers Favourite template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/makers-favourite.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/makers-favourite.yaml" << 'EOF'
#cloud-config
# Makers Favourite Template

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - htop
  - wget
  - curl
  - git
  - vim
  - neovim
  - fzf
  - tmux
  - tcpdump
  - net-tools
  - iftop
  - nethogs
  - vnstat
  - tshark
  - wireshark-common
  - iptraf-ng
  - bmon


# Write multiline content to .bashrc
write_files:
  - path: /root/.bashrc.cloud-init
    content: |
      
      ###
      # Bash prompt adapted from Lissy93/minimal-terminal-prompt (MIT)
      # https://github.com/Lissy93/minimal-terminal-prompt — see CREDITS.md
      # added by cloud-init script
      LS_COLORS="rs=0:di=01;33:ln=01;36:mh=00:pi=40;33:so=01;35:do=01;35:bd=40;33;01:cd=40;33;01:or=40;31;01:mi=00:su=37;41:sg=30;43:ca=30;41:tw=30;42:ow=34;42:st=37;44:ex=01;32:*.tar=01;31:*.tgz=01;31:*.arc=01;31:*.arj=01;31:*.taz=01;31:*.lha=01;31:*.lz4=01;31:*.lzh=01;31:*.lzma=01;31:*.tlz=01;31:*.txz=01;31:*.tzo=01;31:*.t7z=01;31:*.zip=01;31:*.z=01;31:*.dz=01;31:*.gz=01;31:*.lrz=01;31:*.lz=01;31:*.lzo=01;31:*.xz=01;31:*.zst=01;31:*.tzst=01;31:*.bz2=01;31:*.bz=01;31:*.tbz=01;31:*.tbz2=01;31:*.tz=01;31:*.deb=01;31:*.rpm=01;31:*.jar=01;31:*.war=01;31:*.ear=01;31:*.sar=01;31:*.rar=01;31:*.alz=01;31:*.ace=01;31:*.zoo=01;31:*.cpio=01;31:*.7z=01;31:*.rz=01;31:*.cab=01;31:*.wim=01;31:*.swm=01;31:*.dwm=01;31:*.esd=01;31:*.jpg=01;35:*.jpeg=01;35:*.mjpg=01;35:*.mjpeg=01;35:*.gif=01;35:*.bmp=01;35:*.pbm=01;35:*.pgm=01;35:*.ppm=01;35:*.tga=01;35:*.xbm=01;35:*.xpm=01;35:*.tif=01;35:*.tiff=01;35:*.png=01;35:*.svg=01;35:*.svgz=01;35:*.mng=01;35:*.pcx=01;35:*.mov=01;35:*.mpg=01;35:*.mpeg=01;35:*.m2v=01;35:*.mkv=01;35:*.webm=01;35:*.webp=01;35:*.ogm=01;35:*.mp4=01;35:*.m4v=01;35:*.mp4v=01;35:*.vob=01;35:*.qt=01;35:*.nuv=01;35:*.wmv=01;35:*.asf=01;35:*.rm=01;35:*.rmvb=01;35:*.flc=01;35:*.avi=01;35:*.fli=01;35:*.flv=01;35:*.gl=01;35:*.dl=01;35:*.xcf=01;35:*.xwd=01;35:*.yuv=01;35:*.cgm=01;35:*.emf=01;35:*.ogv=01;35:*.ogx=01;35:*.aac=00;36:*.au=00;36:*.flac=00;36:*.m4a=00;36:*.mid=00;36:*.midi=00;36:*.mka=00;36:*.mp3=00;36:*.mpc=00;36:*.ogg=00;36:*.ra=00;36:*.wav=00;36:*.oga=00;36:*.opus=00;36:*.spx=00;36:*.xspf=00;36:*.c=01;35:*.cpp=01;35:*.java=01;35:*.py=01;35:*.js=01;35:*.rb=01;35:*.php=01;35:*.html=01;35:*.htm=01;35:*.css=01;35:*.sh=01;32:*.bat=01;32:*.pl=01;32:*.awk=01;32:*.yaml=01;36:*.yml=01;36:*.conf=01;36:*.txt=01;36:"
      export LS_COLORS
      
      
      if [ -f /usr/share/bash-completion/completions/fzf ]; then
        source /usr/share/bash-completion/completions/fzf
      fi
      
      if [ -f /usr/share/doc/fzf/examples/key-bindings.bash ]; then
        source /usr/share/doc/fzf/examples/key-bindings.bash
      fi
      
      ## Define all the colors
      COL_USER_HOST='\[\e[32m\]' # The color of 'user@host.ext'
      COL_CURSOR='\[\e[31m\]' # The color of the trailing cursor arrow
      COL_CURRENT_PATH='\[\e[37m\]' # The color of the current directory full path
      COL_GIT_STATUS_CLEAN='\[\e[93m\]' # Color of fresh git branch name, with NO changes
      COL_GIT_STATUS_CHANGES='\[\e[92m\]' # Color of git branch, affter its diverged from remote
      
      ## Text Styles
      RESET='\[\e[0m\]' # What color will comand outputs be in
      BOLD='\[\e[1m\]' # BOLD
      
      ## Config
      SHOW_GIT=true
      
      ## If this is a valid git repo, echo the current branch name
      parse_git_branch() {
          git branch 2> /dev/null | sed -e '/^[^*]/d' -e 's/* \(.*\)/ (\1)/'
      }
      
      ## Echos what color the git branch should be (depending on changes)
      parse_git_changes() {
        if [[ $(git status --porcelain) ]]; then
          echo ${COL_GIT_STATUS_CLEAN}
        else
          echo ${COL_GIT_STATUS_CHANGES}
        fi
      }
      
      ## Build-up what will be the final PS1 string
      set_bash_prompt(){
        PS1="${RESET}"
        PS1+="${BOLD}${COL_USER_HOST}\u @ \h ${RESET}${COL_CURRENT_PATH}\w "
      
        if [ "$SHOW_GIT" = true ] && [ "$(git rev-parse --is-inside-work-tree 2> /dev/null)" = true ] ; then
          PS1+="$(parse_git_changes)"
          PS1+="$(parse_git_branch)"
        fi
      
        PS1+="\n${COL_CURSOR}└─▶ "
        PS1+="${RESET}"
      }
      
      ## Done, now just set the PS1 prompt :)
      PROMPT_COMMAND=set_bash_prompt


runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - sed -i 's/^127.0.0.1.*/127.0.0.1 localhost $VMNAME/' /etc/hosts
  - echo "Running custom commands"
  - if command -v update-alternatives >/dev/null 2>&1 && [ -f /usr/bin/nvim ]; then update-alternatives --install /usr/bin/editor editor /usr/bin/nvim 60 && update-alternatives --install /usr/bin/vi vi /usr/bin/nvim 60 && update-alternatives --install /usr/bin/vim vim /usr/bin/nvim 60; fi
  - su -c "cat /root/.bashrc.cloud-init >> /home/$USERNAME/.bashrc"
  - su -c "cat /root/.bashrc.cloud-init >> /root/.bashrc"


EOF
    fi

    # Web server template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/web-server.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/web-server.yaml" << 'EOF'
#cloud-config
# Web Server Template

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - nginx
  - certbot
  - python3-certbot-nginx
  - ufw
  - htop
  - curl
  - wget

runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - systemctl enable nginx
  - systemctl start nginx
  - ufw allow 'Nginx Full'
  - ufw allow ssh
  - ufw --force enable

write_files:
  - path: /var/www/html/index.html
    content: |
      <!DOCTYPE html>
      <html>
      <head><title>Welcome</title></head>
      <body><h1>Web Server Ready!</h1></body>
      </html>
EOF
    fi

    # Database server template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/database-server.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/database-server.yaml" << 'EOF'
#cloud-config
# Database Server Template

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - default-mysql-server
  - default-mysql-client
  - ufw
  - htop

# default-mysql-server = MySQL on Ubuntu, MariaDB on Debian; the package enables/starts the service.
# mysql_secure_installation is interactive and cannot run under cloud-init: root uses unix_socket auth already.
runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - ufw allow 3306/tcp
  - ufw allow ssh
  - ufw --force enable
EOF
    fi

    # Development environment template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/development.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/development.yaml" << 'EOF'
#cloud-config
# Development Environment Template

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - git
  - nodejs
  - npm
  - python3
  - python3-pip
  - python3-venv
  - python3-flask
  - python3-django
  - docker.io
  - docker-compose
  - vim

# code-server is not in distro repos; install it later with its own script if wanted.
# Python libs come from apt: pip3 install system-wide fails under PEP 668 (Ubuntu 24.04+, Debian 12+).
runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - systemctl enable docker
  - systemctl start docker
  - usermod -aG docker $USERNAME
  - npm install -g @angular/cli
EOF
    fi

    # Network utilities template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/network-utilities.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/network-utilities.yaml" << 'EOF'
#cloud-config
# Network Utilities Template - Comprehensive networking tools

package_update: true
package_upgrade: true

packages:
  # Essential
  - qemu-guest-agent
  # Network analysis and monitoring
  - tshark
  - wireshark-common
  - tcpdump
  - nmap
  - netcat-openbsd
  - socat
  - iftop
  - nethogs
  - iptraf-ng
  - bmon
  - vnstat
  # Network diagnostics
  - net-tools
  - iproute2
  - iputils-ping
  - traceroute
  - mtr
  - dnsutils
  - bind9-dnsutils
  - whois
  - curl
  - wget
  - httpie
  # Network performance
  - iperf3
  - speedtest-cli
  - ethtool
  # Network security
  - nftables
  - iptables
  - fail2ban
  - ufw
  # Protocol tools
  - telnet
  - ftp
  - snmp
  - snmpd
  # Additional utilities
  - git
  - vim
  - tmux
  - htop
  - neovim
  - fzf

runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - systemctl enable vnstat
  - systemctl start vnstat
  - ufw allow 22/tcp
  - ufw --force enable
  - echo "Network utilities installed and configured"
EOF
    fi

    # Container host template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/container-host.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/container-host.yaml" << 'EOF'
#cloud-config
# Container Host Template - Docker + Kubernetes

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - docker.io
  - docker-compose
  - containerd
  - git
  - curl
  - htop

# kubectl is not in distro repos; k3s installs its own (/usr/local/bin/kubectl).
runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - systemctl enable docker
  - systemctl start docker
  - systemctl enable containerd
  - systemctl start containerd
  - usermod -aG docker $USERNAME
  - curl -sfL https://get.k3s.io | sh -
EOF
    fi

    # Security hardened template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/security-hardened.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/security-hardened.yaml" << 'EOF'
#cloud-config
# Security Hardened Template

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - fail2ban
  - ufw
  - aide
  - rkhunter
  - chkrootkit
  - auditd
  - apparmor
  - apparmor-utils

runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - systemctl enable fail2ban
  - systemctl start fail2ban
  - systemctl enable auditd
  - systemctl start auditd
  - ufw default deny incoming
  - ufw default allow outgoing
  - ufw allow 22/tcp
  - ufw --force enable
  - aideinit -y -f
EOF
    fi

    # Monitoring server template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/monitoring-server.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/monitoring-server.yaml" << 'EOF'
#cloud-config
# Monitoring Server Template - Prometheus + Grafana

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - prometheus
  - prometheus-node-exporter
  - prometheus-alertmanager
  - curl
  - ufw

# Grafana is not in distro repos: added from apt.grafana.com in runcmd.
runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - mkdir -p /etc/apt/keyrings
  - curl -fsSL https://apt.grafana.com/gpg.key -o /etc/apt/keyrings/grafana.asc
  - echo "deb [signed-by=/etc/apt/keyrings/grafana.asc] https://apt.grafana.com stable main" > /etc/apt/sources.list.d/grafana.list
  - apt-get update
  - DEBIAN_FRONTEND=noninteractive apt-get install -y grafana
  - systemctl enable prometheus
  - systemctl start prometheus
  - systemctl enable grafana-server
  - systemctl start grafana-server
  - systemctl enable prometheus-node-exporter
  - systemctl start prometheus-node-exporter
  - ufw allow 3000/tcp
  - ufw allow 9090/tcp
  - ufw allow 22/tcp
  - ufw --force enable
EOF
    fi

    # Mail server template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/mail-server.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/mail-server.yaml" << 'EOF'
#cloud-config
# Mail Server Template - Postfix + Dovecot

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - postfix
  - dovecot-core
  - dovecot-imapd
  - dovecot-pop3d
  - opendkim
  - opendkim-tools
  - spamassassin
  - ufw

runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - systemctl enable postfix
  - systemctl start postfix
  - systemctl enable dovecot
  - systemctl start dovecot
  - systemctl enable spamassassin
  - systemctl start spamassassin
  - ufw allow 25/tcp
  - ufw allow 587/tcp
  - ufw allow 993/tcp
  - ufw allow 995/tcp
  - ufw allow 22/tcp
  - ufw --force enable
EOF
    fi

    # Reverse proxy template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/reverse-proxy.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/reverse-proxy.yaml" << 'EOF'
#cloud-config
# Reverse Proxy Template - Nginx + Certbot

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - nginx
  - certbot
  - python3-certbot-nginx
  - ufw
  - htop

runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - systemctl enable nginx
  - systemctl start nginx
  - ufw allow 'Nginx Full'
  - ufw allow 22/tcp
  - ufw --force enable

write_files:
  - path: /etc/nginx/sites-available/reverse-proxy
    content: |
      server {
          listen 80;
          server_name _;

          location / {
              proxy_pass http://backend;
              proxy_set_header Host $host;
              proxy_set_header X-Real-IP $remote_addr;
              proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
              proxy_set_header X-Forwarded-Proto $scheme;
          }
      }
EOF
    fi

    # CI/CD server template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/cicd-server.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/cicd-server.yaml" << 'EOF'
#cloud-config
# CI/CD Server Template - Jenkins + GitLab Runner

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - openjdk-17-jre
  - fontconfig
  - git
  - docker.io
  - docker-compose
  - curl
  - ufw

# Jenkins (needs Java 17+) and gitlab-runner are not in distro repos: added from vendor repos in runcmd.
runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - mkdir -p /etc/apt/keyrings
  - curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2023.key -o /etc/apt/keyrings/jenkins.asc
  - echo "deb [signed-by=/etc/apt/keyrings/jenkins.asc] https://pkg.jenkins.io/debian-stable binary/" > /etc/apt/sources.list.d/jenkins.list
  - curl -fsSL https://packages.gitlab.com/install/repositories/runner/gitlab-runner/script.deb.sh | bash
  - apt-get update
  - DEBIAN_FRONTEND=noninteractive apt-get install -y jenkins gitlab-runner
  - systemctl enable jenkins
  - systemctl start jenkins
  - systemctl enable docker
  - systemctl start docker
  - usermod -aG docker jenkins
  - ufw allow 8080/tcp
  - ufw allow 22/tcp
  - ufw --force enable
EOF
    fi

    # VPN server template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/vpn-server.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/vpn-server.yaml" << 'EOF'
#cloud-config
# VPN Server Template - WireGuard + OpenVPN

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - wireguard
  - wireguard-tools
  - openvpn
  - easy-rsa
  - ufw
  - qrencode

runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  # wg-quick@wg0 not enabled: create /etc/wireguard/wg0.conf first, then systemctl enable --now wg-quick@wg0
  - ufw allow 51820/udp
  - ufw allow 1194/udp
  - ufw allow 22/tcp
  - ufw --force enable
  - echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
  - sysctl -p
EOF
    fi

    # Media server template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/media-server.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/media-server.yaml" << 'EOF'
#cloud-config
# Media Server Template - Plex

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - curl
  - wget
  - apt-transport-https
  - ca-certificates
  - gnupg
  - ufw

runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - mkdir -p /etc/apt/keyrings
  - curl -fsSL https://downloads.plex.tv/plex-keys/PlexSign.key -o /etc/apt/keyrings/plex.asc
  - echo "deb [signed-by=/etc/apt/keyrings/plex.asc] https://repo.plex.tv/deb public main" > /etc/apt/sources.list.d/plexmediaserver.list
  - apt-get update
  - apt-get install -y plexmediaserver
  - systemctl enable plexmediaserver
  - systemctl start plexmediaserver
  - ufw allow 32400/tcp
  - ufw allow 22/tcp
  - ufw --force enable
EOF
    fi

    # File server template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/file-server.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/file-server.yaml" << 'EOF'
#cloud-config
# File Server Template - Samba + NFS

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - samba
  - samba-common-bin
  - nfs-kernel-server
  - cifs-utils
  - ufw

runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - systemctl enable smbd
  - systemctl start smbd
  - systemctl enable nmbd
  - systemctl start nmbd
  - systemctl enable nfs-server
  - systemctl start nfs-server
  - ufw allow 139/tcp
  - ufw allow 445/tcp
  - ufw allow 2049/tcp
  - ufw allow 22/tcp
  - ufw --force enable
  - mkdir -p /srv/shares/public
  - chmod 777 /srv/shares/public
EOF
    fi

    # Backup server template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/backup-server.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/backup-server.yaml" << 'EOF'
#cloud-config
# Backup Server Template - Restic + Borg + Rclone (Duplicati dropped: not in distro repos)

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - restic
  - rsync
  - borgbackup
  - rclone
  - ufw

runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - ufw allow 22/tcp
  - ufw --force enable
  - mkdir -p /backup/local
  - mkdir -p /backup/remote
EOF
    fi

    # --- Tier 1 templates: Ubuntu 24.04 / Debian 12. Only $VMNAME/$USERNAME are substituted, so anything a
    # --- template needs at deploy time (passwords) is generated on the VM and saved to a 0600 file.

    # Base template - the hardened minimum every server wants
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/base.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/base.yaml" << 'EOF'
#cloud-config
# Base Template - guest agent, automatic security updates, time sync, fail2ban, SSH hardening

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - unattended-upgrades
  - chrony
  - fail2ban
  - curl
  - htop
  - vim

write_files:
  - path: /etc/apt/apt.conf.d/20auto-upgrades
    content: |
      APT::Periodic::Update-Package-Lists "1";
      APT::Periodic::Unattended-Upgrade "1";
  # Lenient sshd jail: a few typos or a key-heavy ssh-agent won't lock you out, repeat offenders still escalate.
  - path: /etc/fail2ban/jail.d/pmx-sshd.local
    content: |
      [sshd]
      enabled = true
      maxretry = 15
      findtime = 10m
      bantime = 5m
      bantime.increment = true
      bantime.maxtime = 1d

# Key-only SSH is applied only when the user has an authorized key, so a password-only VM is never locked out.
runcmd:
  - systemctl enable --now qemu-guest-agent
  - systemctl enable --now fail2ban
  - systemctl enable --now chrony
  - if [ -s /home/$USERNAME/.ssh/authorized_keys ]; then printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin no\n' > /etc/ssh/sshd_config.d/10-pmx-hardening.conf; systemctl try-reload-or-restart ssh; fi
EOF
    fi

    # Docker host template - Docker CE from the official repo
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/docker-host.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/docker-host.yaml" << 'EOF'
#cloud-config
# Docker Host Template - Docker CE + compose plugin from download.docker.com, log rotation

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - ca-certificates
  - curl
  - git
  - htop

write_files:
  - path: /etc/docker/daemon.json
    content: |
      {
        "log-driver": "json-file",
        "log-opts": { "max-size": "10m", "max-file": "3" }
      }

# The repo path differs for Ubuntu and Debian, so it is built from /etc/os-release.
runcmd:
  - systemctl enable --now qemu-guest-agent
  - install -m 0755 -d /etc/apt/keyrings
  - . /etc/os-release && curl -fsSL https://download.docker.com/linux/$ID/gpg -o /etc/apt/keyrings/docker.asc && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/$ID $VERSION_CODENAME stable" > /etc/apt/sources.list.d/docker.list
  - apt-get update
  - DEBIAN_FRONTEND=noninteractive apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  - systemctl enable --now docker
  - usermod -aG docker $USERNAME
EOF
    fi

    # APT cache template - apt-cacher-ng for faster installs on every other VM
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/apt-cacher-ng.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/apt-cacher-ng.yaml" << 'EOF'
#cloud-config
# APT Cache Template - apt-cacher-ng on port 3142
# Use from other VMs: --packages-url http://<this-vm>:3142/archive.ubuntu.com/ubuntu
#                 or: --packages-url http://<this-vm>:3142/deb.debian.org/debian

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - apt-cacher-ng
  - ufw

runcmd:
  - systemctl enable --now qemu-guest-agent
  - systemctl enable --now apt-cacher-ng
  - ufw allow 3142/tcp
  - ufw allow 22/tcp
  - ufw --force enable
EOF
    fi

    # Caddy reverse proxy template - automatic HTTPS
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/caddy-proxy.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/caddy-proxy.yaml" << 'EOF'
#cloud-config
# Caddy Proxy Template - reverse proxy with automatic Let's Encrypt certificates

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - caddy
  - ufw

# defer: written after packages install (and before runcmd), so the package's default Caddyfile does not win.
write_files:
  - path: /etc/caddy/Caddyfile
    defer: true
    content: |
      # Edit, then: systemctl reload caddy
      # A real domain pointing at this VM gets a certificate automatically:
      # app.example.com {
      #     reverse_proxy 10.0.0.10:8080
      # }
      :80 {
          respond "Caddy is running on $VMNAME. Edit /etc/caddy/Caddyfile" 200
      }

runcmd:
  - systemctl enable --now qemu-guest-agent
  - systemctl enable caddy
  - systemctl restart caddy
  - ufw allow 80/tcp
  - ufw allow 443/tcp
  - ufw allow 22/tcp
  - ufw --force enable
EOF
    fi

    # PostgreSQL template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/postgres.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/postgres.yaml" << 'EOF'
#cloud-config
# PostgreSQL Template - distro PostgreSQL (16 on Ubuntu 24.04, 15 on Debian 12), reachable from private ranges
# Creates superuser role $USERNAME; its generated password is in /home/$USERNAME/postgres-password

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - postgresql
  - openssl
  - ufw

runcmd:
  - systemctl enable --now qemu-guest-agent
  - for d in /etc/postgresql/*/main; do echo "listen_addresses = '*'" > "$d/conf.d/pmx-listen.conf"; printf 'host all all 10.0.0.0/8 scram-sha-256\nhost all all 172.16.0.0/12 scram-sha-256\nhost all all 192.168.0.0/16 scram-sha-256\n' >> "$d/pg_hba.conf"; done
  - systemctl restart postgresql
  - PW=$(openssl rand -hex 24) && sudo -u postgres psql -c "CREATE ROLE $USERNAME LOGIN SUPERUSER PASSWORD '$PW'" && echo "$PW" > /home/$USERNAME/postgres-password && chown $USERNAME /home/$USERNAME/postgres-password && chmod 600 /home/$USERNAME/postgres-password
  - sudo -u postgres createdb -O $USERNAME $USERNAME
  - ufw allow 5432/tcp
  - ufw allow 22/tcp
  - ufw --force enable
EOF
    fi

    # Monitoring agent template - pairs with monitoring-server
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/monitoring-agent.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/monitoring-agent.yaml" << 'EOF'
#cloud-config
# Monitoring Agent Template - Prometheus node exporter on :9100 (scrape it from monitoring-server)

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - prometheus-node-exporter

runcmd:
  - systemctl enable --now qemu-guest-agent
  - systemctl enable --now prometheus-node-exporter
EOF
    fi

    # AdGuard Home template - network DNS + ad blocking
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/adguard-dns.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/adguard-dns.yaml" << 'EOF'
#cloud-config
# AdGuard Home Template - DNS + ad blocking. Finish setup in the browser: http://<vm-ip>:3000
# Give this VM a static IP (--network-type static) before pointing clients at it.

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - curl
  - ufw

# systemd-resolved's stub listener holds port 53; turn it off, keep resolved for the VM's own lookups.
runcmd:
  - systemctl enable --now qemu-guest-agent
  - if systemctl is-active --quiet systemd-resolved; then mkdir -p /etc/systemd/resolved.conf.d; printf '[Resolve]\nDNSStubListener=no\n' > /etc/systemd/resolved.conf.d/adguardhome.conf; ln -sf /run/systemd/resolve/resolv.conf /etc/resolv.conf; systemctl restart systemd-resolved; fi
  - curl -fsSL https://raw.githubusercontent.com/AdguardTeam/AdGuardHome/master/scripts/install.sh | sh -s -- -v
  - ufw allow 53
  - ufw allow 3000/tcp
  - ufw allow 80/tcp
  - ufw allow 443/tcp
  - ufw allow 22/tcp
  - ufw --force enable
EOF
    fi

    # Bastion template - SSH jump host
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/bastion.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/bastion.yaml" << 'EOF'
#cloud-config
# Bastion Template - SSH jump host: SSH only, fail2ban, automatic updates
# Key-only login is applied when an SSH key is given (--ssh-key / --ssh-key-file); without one, password login stays.

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - unattended-upgrades
  - fail2ban
  - ufw

write_files:
  - path: /etc/apt/apt.conf.d/20auto-upgrades
    content: |
      APT::Periodic::Update-Package-Lists "1";
      APT::Periodic::Unattended-Upgrade "1";
  - path: /etc/ssh/sshd_config.d/20-pmx-bastion.conf
    content: |
      PermitRootLogin no
      X11Forwarding no
      AllowTcpForwarding yes
      MaxAuthTries 3
      ClientAliveInterval 300

runcmd:
  - systemctl enable --now qemu-guest-agent
  - systemctl enable --now fail2ban
  - if [ -s /home/$USERNAME/.ssh/authorized_keys ]; then printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\n' > /etc/ssh/sshd_config.d/10-pmx-hardening.conf; fi
  - systemctl try-reload-or-restart ssh
  - ufw default deny incoming
  - ufw allow 22/tcp
  - ufw --force enable
EOF
    fi

    # Redis template
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/redis.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/redis.yaml" << 'EOF'
#cloud-config
# Redis Template - listens on all interfaces, password required (generated: /root/redis-password)

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - redis-server
  - openssl
  - ufw

runcmd:
  - systemctl enable --now qemu-guest-agent
  - PW=$(openssl rand -hex 24) && printf '\n# pmx-wizard\nbind 0.0.0.0\nprotected-mode yes\nrequirepass %s\n' "$PW" >> /etc/redis/redis.conf && echo "$PW" > /root/redis-password && chmod 600 /root/redis-password
  - systemctl restart redis-server
  - ufw allow 6379/tcp
  - ufw allow 22/tcp
  - ufw --force enable
EOF
    fi

    # ---- Tier 2: templates with ${PMX_*} variables (supplied with --set PMX_NAME=value) ----
    # Commands that embed variables live in write_files block scalars, so values containing ':' or '#'
    # cannot break the YAML. substitute_template_vars() rejects quotes, backslashes and newlines.

    # k3s server
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/k3s-server.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/k3s-server.yaml" << 'EOF'
#cloud-config
# k3s Server Template - single-node Kubernetes control plane (agents join with the same token)
# Needs: --set PMX_K3S_TOKEN=<secret>

package_update: true

packages:
  - qemu-guest-agent
  - curl

write_files:
  - path: /usr/local/sbin/pmx-k3s-setup.sh
    permissions: '0700'
    content: |
      #!/bin/sh
      set -e
      curl -sfL https://get.k3s.io | K3S_TOKEN='${PMX_K3S_TOKEN}' sh -s - server
      install -d -o $USERNAME -g $USERNAME /home/$USERNAME/.kube
      install -m 0600 -o $USERNAME -g $USERNAME /etc/rancher/k3s/k3s.yaml /home/$USERNAME/.kube/config

runcmd:
  - systemctl enable --now qemu-guest-agent
  - /usr/local/sbin/pmx-k3s-setup.sh
EOF
    fi

    # k3s agent
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/k3s-agent.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/k3s-agent.yaml" << 'EOF'
#cloud-config
# k3s Agent Template - joins an existing k3s server
# Needs: --set PMX_K3S_URL=https://<server-ip>:6443 --set PMX_K3S_TOKEN=<server token>

package_update: true

packages:
  - qemu-guest-agent
  - curl

write_files:
  - path: /usr/local/sbin/pmx-k3s-setup.sh
    permissions: '0700'
    content: |
      #!/bin/sh
      set -e
      curl -sfL https://get.k3s.io | K3S_URL='${PMX_K3S_URL}' K3S_TOKEN='${PMX_K3S_TOKEN}' sh -

runcmd:
  - systemctl enable --now qemu-guest-agent
  - /usr/local/sbin/pmx-k3s-setup.sh
EOF
    fi

    # kubeadm node
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/kubeadm-node.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/kubeadm-node.yaml" << 'EOF'
#cloud-config
# kubeadm Node Template - containerd + kubelet/kubeadm/kubectl from pkgs.k8s.io, ready for kubeadm init/join
# Needs: --set PMX_K8S_VERSION=v1.34  (minor version, held with apt-mark)

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - containerd
  - curl
  - ca-certificates

write_files:
  - path: /etc/modules-load.d/k8s.conf
    content: |
      overlay
      br_netfilter
  - path: /etc/sysctl.d/99-k8s.conf
    content: |
      net.bridge.bridge-nf-call-iptables = 1
      net.bridge.bridge-nf-call-ip6tables = 1
      net.ipv4.ip_forward = 1
  - path: /usr/local/sbin/pmx-kubeadm-setup.sh
    permissions: '0700'
    content: |
      #!/bin/sh
      set -e
      swapoff -a
      sed -i '/\sswap\s/s/^/#/' /etc/fstab
      modprobe overlay
      modprobe br_netfilter
      sysctl --system
      mkdir -p /etc/containerd
      containerd config default > /etc/containerd/config.toml
      sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
      systemctl restart containerd
      install -m 0755 -d /etc/apt/keyrings
      curl -fsSL https://pkgs.k8s.io/core:/stable:/${PMX_K8S_VERSION}/deb/Release.key -o /etc/apt/keyrings/kubernetes.asc
      echo "deb [signed-by=/etc/apt/keyrings/kubernetes.asc] https://pkgs.k8s.io/core:/stable:/${PMX_K8S_VERSION}/deb/ /" > /etc/apt/sources.list.d/kubernetes.list
      apt-get update
      DEBIAN_FRONTEND=noninteractive apt-get install -y kubelet kubeadm kubectl
      apt-mark hold kubelet kubeadm kubectl
      systemctl enable kubelet

runcmd:
  - systemctl enable --now qemu-guest-agent
  - /usr/local/sbin/pmx-kubeadm-setup.sh
EOF
    fi

    # Tailscale node
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/tailscale-node.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/tailscale-node.yaml" << 'EOF'
#cloud-config
# Tailscale Node Template - joins your tailnet at first boot
# Needs: --set PMX_TS_AUTHKEY=tskey-auth-...

package_update: true

packages:
  - qemu-guest-agent
  - curl

write_files:
  - path: /usr/local/sbin/pmx-tailscale-setup.sh
    permissions: '0700'
    content: |
      #!/bin/sh
      set -e
      curl -fsSL https://tailscale.com/install.sh | sh
      tailscale up --authkey='${PMX_TS_AUTHKEY}' --hostname=$VMNAME

runcmd:
  - systemctl enable --now qemu-guest-agent
  - /usr/local/sbin/pmx-tailscale-setup.sh
EOF
    fi

    # WireGuard peer
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/wireguard-peer.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/wireguard-peer.yaml" << 'EOF'
#cloud-config
# WireGuard Peer Template - wg0 tunnel to one peer, up at boot
# Needs: --set PMX_WG_PRIVKEY=<this VM's key> --set PMX_WG_ADDRESS=10.8.0.2/24
#        --set PMX_WG_PEER_PUBKEY=<peer key> --set PMX_WG_ENDPOINT=vpn.example.com:51820
#        --set PMX_WG_ALLOWED_IPS=10.8.0.0/24

package_update: true

packages:
  - qemu-guest-agent
  - wireguard-tools

write_files:
  - path: /etc/wireguard/wg0.conf
    permissions: '0600'
    content: |
      [Interface]
      PrivateKey = ${PMX_WG_PRIVKEY}
      Address = ${PMX_WG_ADDRESS}

      [Peer]
      PublicKey = ${PMX_WG_PEER_PUBKEY}
      Endpoint = ${PMX_WG_ENDPOINT}
      AllowedIPs = ${PMX_WG_ALLOWED_IPS}
      PersistentKeepalive = 25

runcmd:
  - systemctl enable --now qemu-guest-agent
  - chmod 700 /etc/wireguard
  - systemctl enable --now wg-quick@wg0
EOF
    fi

    # ansible-pull
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/ansible-pull.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/ansible-pull.yaml" << 'EOF'
#cloud-config
# ansible-pull Template - applies a playbook from git at boot and every 30 minutes (playbook targets localhost)
# Needs: --set PMX_ANSIBLE_REPO=https://git.example.com/infra.git --set PMX_ANSIBLE_PLAYBOOK=site.yml

package_update: true

packages:
  - qemu-guest-agent
  - ansible-core
  - git

write_files:
  - path: /etc/systemd/system/ansible-pull.service
    content: |
      [Unit]
      Description=Apply configuration with ansible-pull
      Wants=network-online.target
      After=network-online.target

      [Service]
      Type=oneshot
      ExecStart=/usr/bin/ansible-pull -U ${PMX_ANSIBLE_REPO} -d /var/lib/ansible-pull -i localhost, ${PMX_ANSIBLE_PLAYBOOK}
  - path: /etc/systemd/system/ansible-pull.timer
    content: |
      [Unit]
      Description=Run ansible-pull every 30 minutes

      [Timer]
      OnUnitActiveSec=30min
      RandomizedDelaySec=2min

      [Install]
      WantedBy=timers.target

runcmd:
  - systemctl enable --now qemu-guest-agent
  - systemctl daemon-reload
  - systemctl enable --now ansible-pull.timer
  - systemctl start --no-block ansible-pull.service
EOF
    fi

    # GitLab runner
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/gitlab-runner.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/gitlab-runner.yaml" << 'EOF'
#cloud-config
# GitLab Runner Template - docker executor, registered at first boot
# Needs: --set PMX_RUNNER_URL=https://gitlab.example.com --set PMX_RUNNER_TOKEN=glrt-...

package_update: true

packages:
  - qemu-guest-agent
  - curl
  - docker.io

write_files:
  - path: /usr/local/sbin/pmx-runner-setup.sh
    permissions: '0700'
    content: |
      #!/bin/sh
      set -e
      curl -fsSL https://packages.gitlab.com/install/repositories/runner/gitlab-runner/script.deb.sh | bash
      DEBIAN_FRONTEND=noninteractive apt-get install -y gitlab-runner
      usermod -aG docker gitlab-runner
      gitlab-runner register --non-interactive --url '${PMX_RUNNER_URL}' --token '${PMX_RUNNER_TOKEN}' \
          --executor docker --docker-image alpine:latest

runcmd:
  - systemctl enable --now qemu-guest-agent
  - systemctl enable --now docker
  - /usr/local/sbin/pmx-runner-setup.sh
EOF
    fi

    # Forgejo runner
    if [[ ! -f "$CLOUDINIT_TEMPLATE_DIR/forgejo-runner.yaml" ]]; then
        cat > "$CLOUDINIT_TEMPLATE_DIR/forgejo-runner.yaml" << 'EOF'
#cloud-config
# Forgejo Runner Template - latest forgejo-runner release, docker backend, registered at first boot
# Needs: --set PMX_RUNNER_URL=https://forgejo.example.com --set PMX_RUNNER_TOKEN=<registration token>

package_update: true

packages:
  - qemu-guest-agent
  - curl
  - python3
  - docker.io

write_files:
  - path: /etc/systemd/system/forgejo-runner.service
    content: |
      [Unit]
      Description=Forgejo Actions runner
      Requires=docker.service
      After=docker.service network-online.target
      Wants=network-online.target

      [Service]
      User=runner
      WorkingDirectory=/var/lib/forgejo-runner
      ExecStart=/usr/local/bin/forgejo-runner daemon
      Restart=on-failure

      [Install]
      WantedBy=multi-user.target
  - path: /usr/local/sbin/pmx-runner-setup.sh
    permissions: '0700'
    content: |
      #!/bin/sh
      set -e
      api=https://code.forgejo.org/api/v1/repos/forgejo/runner/releases/latest
      ver=$(curl -fsSL "$api" | python3 -c 'import json,sys; print(json.load(sys.stdin)["tag_name"].lstrip("v"))')
      arch=$(dpkg --print-architecture)
      curl -fsSL -o /usr/local/bin/forgejo-runner \
          "https://code.forgejo.org/forgejo/runner/releases/download/v$ver/forgejo-runner-$ver-linux-$arch"
      chmod 0755 /usr/local/bin/forgejo-runner
      id runner >/dev/null 2>&1 || useradd --system --create-home --home-dir /var/lib/forgejo-runner -G docker runner
      cd /var/lib/forgejo-runner
      sudo -u runner /usr/local/bin/forgejo-runner register --no-interactive \
          --instance '${PMX_RUNNER_URL}' --token '${PMX_RUNNER_TOKEN}' --name $VMNAME
      systemctl daemon-reload
      systemctl enable --now forgejo-runner

runcmd:
  - systemctl enable --now qemu-guest-agent
  - systemctl enable --now docker
  - /usr/local/sbin/pmx-runner-setup.sh
EOF
    fi
}

# Create cloud-init configuration files
create_cloud_init_config() {
    if [ "$OUTPUT_MODE" = "cli" ]; then
        echo "Creating cloud-init configuration files..."
    fi

    # Pre-create user-data.yaml with strict permissions to prevent umask window
    ( umask 077 && touch user-data.yaml )

    # Check if using a template
    if [[ -n "$CLOUDINIT_TEMPLATE" ]] && [[ -f "$CLOUDINIT_TEMPLATE" ]]; then
        # Use template as base and merge with user configuration
        create_cloud_init_from_template || return 1
    else
        # Create standard configuration
        create_standard_cloud_init
    fi

    # CRITICAL: Always create network-config.yaml
    # This was missing and causing "Cloud-init configuration files not found locally" error
    create_network_config

    # Unique instance-id per build: without meta-data cloud-localds uses "iid-local01" for every VM, so a cloned
    # disk would look like the same instance and skip per-instance modules (users, hostname, ssh keys).
    printf 'instance-id: pmx-%s-%s\nlocal-hostname: %s\n' "$VMID" "$(date +%s)" "$VMNAME" > meta-data.yaml

    # Verify both files were created
    if [ ! -f user-data.yaml ]; then
        if [ "$OUTPUT_MODE" = "cli" ]; then
            echo "ERROR: user-data.yaml was not created"
        fi
        return 1
    fi

    if [ ! -f network-config.yaml ]; then
        if [ "$OUTPUT_MODE" = "cli" ]; then
            echo "ERROR: network-config.yaml was not created"
        fi
        return 1
    fi

    if [ "$OUTPUT_MODE" = "cli" ]; then
        echo "✅ Cloud-init configuration files created successfully"
    fi
    return 0
}

# Create cloud-init from template
# Print the unique ${PMX_*} variable names a template references, one per line
list_template_vars() {
    grep -oE '\$\{PMX_[A-Z0-9_]+\}' "$1" 2>/dev/null | tr -d '${}' | sort -u
}

# Print the referenced ${PMX_*} names that are unset or hold unsafe characters
missing_template_vars() {
    local name
    for name in $(list_template_vars "$1"); do
        # Values land inside YAML strings and shell commands: refuse quotes, backslashes, newlines
        if [ -z "${!name:-}" ] || [[ "${!name:-}" == *[\"\'\\$'\n']* ]]; then
            echo "$name"
        fi
    done
}

# Replace ${PMX_*} placeholders in place. Shell $vars in runcmd are left alone.
substitute_template_vars() {
    local file="$1" content name missing
    missing=$(missing_template_vars "$file")
    if [ -n "$missing" ]; then
        error_log "Template variables unset or invalid: $(echo "$missing" | tr '\n' ' ')(use --set PMX_NAME=value)"
        return 1
    fi
    content=$(<"$file")
    for name in $(list_template_vars "$file"); do
        content="${content//"\${$name}"/"${!name}"}"
    done
    printf '%s\n' "$content" > "$file"
    debug_log "Substituted template variables: $(list_template_vars "$CLOUDINIT_TEMPLATE" | tr '\n' ' ')"
}

create_cloud_init_from_template() {
    # Start with template and perform variable substitution
    # This replaces $VMNAME and $USERNAME in the template with actual values
    debug_log "Creating cloud-init from template: $CLOUDINIT_TEMPLATE"
    debug_log "Substituting variables: VMNAME=$VMNAME, USERNAME=$USERNAME"

    # Use sed to replace variables in template
    # Note: We use | as delimiter to avoid conflicts with / in paths
    ( umask 077 && sed -e "s|\$VMNAME|$VMNAME|g" \
        -e "s|\$USERNAME|$USERNAME|g" \
        -e "s|\${VMNAME}|$VMNAME|g" \
        -e "s|\${USERNAME}|$USERNAME|g" \
        "$CLOUDINIT_TEMPLATE" > user-data.yaml )

    substitute_template_vars user-data.yaml || return 1

    debug_log "Template processed with variable substitution"

    # Honour --packages-url (e.g. an apt-cacher-ng VM) for templates too
    append_package_mirror_config

    # Add user-specific configuration
    cat << EOF >> user-data.yaml

# User-specific configuration added by wizard
hostname: $VMNAME
fqdn: $VMNAME.localdomain
manage_etc_hosts: localhost
prefer_fqdn_over_hostname: false

users:
  - name: $USERNAME
    gecos: vm owner
    homedir: /home/$USERNAME
    groups: [sudo, wheel]
    sudo: "ALL=(ALL) NOPASSWD:ALL"
    shell: /bin/bash
EOF

    # Add password configuration if password hash is provided
    if [ -n "$PASSWORD_HASH" ]; then
        # Use echo to avoid heredoc variable expansion issues with $ in password hash
        echo "    passwd: '$PASSWORD_HASH'" >> user-data.yaml
        echo "    lock_passwd: false" >> user-data.yaml
    else
        echo "    lock_passwd: true" >> user-data.yaml
    fi

    # Add SSH key if provided
    if [ -n "$SSH_KEY" ]; then
        echo "    ssh_authorized_keys:" >> user-data.yaml
        printf '      - %s\n' "$(yaml_single_quote "$SSH_KEY")" >> user-data.yaml
    fi

    # Configure SSH password authentication based on whether password hash is provided
    if [ -n "$PASSWORD_HASH" ]; then
        echo "ssh_pwauth: true" >> user-data.yaml
    else
        echo "ssh_pwauth: false" >> user-data.yaml
    fi

    cat << 'EOF' >> user-data.yaml
EOF
}

# Append the --packages-url mirror (apt: or yum_repos:) to user-data.yaml. Used by both the standard and the
# template path. Only applied when the image OS family is known (--image-id / catalog selection).
append_package_mirror_config() {
    # Add package manager configuration based on OS family
    # Only add apt: section for Debian-based systems (ubuntu, debian)
    # Add yum_repos: section for RHEL-based systems (rocky, alma, fedora, centos)
    if [[ -n "$PACKAGES_URL" ]]; then
        if [[ "$SELECTED_IMAGE_OS" =~ ^(ubuntu|debian)$ ]]; then
            # Debian/Ubuntu: use apt configuration
            cat << EOF >> user-data.yaml

apt:
  primary:
    - arches: [$ARCH]
      uri: $PACKAGES_URL
      search_dns: true
EOF
        elif [[ "$SELECTED_IMAGE_OS" =~ ^(rocky|alma|fedora|centos|rhel|amazon|amazonlinux)$ ]]; then
            # RHEL-based: use yum_repos configuration
            # Note: This adds a custom repository, but most users won't need this
            # The default Rocky/Alma/Fedora repos are already configured in the image
            cat << EOF >> user-data.yaml

yum_repos:
  custom-repo:
    name: Custom Repository
    baseurl: $PACKAGES_URL
    enabled: true
    gpgcheck: false
EOF
        fi
    fi
}

# Create standard cloud-init configuration
create_standard_cloud_init() {
    # Create user-data.yaml with mode 600 before any secret is written
    ( umask 077 && cat << EOF > user-data.yaml
#cloud-config

hostname: $VMNAME
fqdn: $VMNAME.localdomain
manage_etc_hosts: localhost
prefer_fqdn_over_hostname: false
EOF
    )

    append_package_mirror_config

    # Continue with users section
    cat << EOF >> user-data.yaml

users:
  - name: $USERNAME
    gecos: vm owner
    homedir: /home/$USERNAME
    groups: [sudo, wheel]
    sudo: "ALL=(ALL) NOPASSWD:ALL"
    shell: /bin/bash
EOF

    # Add password configuration if password hash is provided
    if [ -n "$PASSWORD_HASH" ]; then
        # Use echo to avoid heredoc variable expansion issues with $ in password hash
        echo "    passwd: '$PASSWORD_HASH'" >> user-data.yaml
        echo "    lock_passwd: false" >> user-data.yaml
    else
        echo "    lock_passwd: true" >> user-data.yaml
    fi

    # Add SSH key if provided
    if [ -n "$SSH_KEY" ]; then
        echo "    ssh_authorized_keys:" >> user-data.yaml
        printf '      - %s\n' "$(yaml_single_quote "$SSH_KEY")" >> user-data.yaml
    fi

    # Configure SSH password authentication based on whether password hash is provided
    if [ -n "$PASSWORD_HASH" ]; then
        echo "ssh_pwauth: true" >> user-data.yaml
    else
        echo "ssh_pwauth: false" >> user-data.yaml
    fi

    # Determine default package list based on OS family
    # Note: Amazon Linux comes with curl-minimal pre-installed; installing 'curl' causes a dnf conflict
    local pkg_list=(
        "qemu-guest-agent"
        "git"
    )
    if [[ ! "$SELECTED_IMAGE_OS" =~ ^(amazon|amazonlinux)$ ]]; then
        pkg_list+=("curl" "wget")
    fi
    if [[ "$SELECTED_IMAGE_OS" =~ ^(ubuntu|debian)$ || -z "$SELECTED_IMAGE_OS" ]]; then
        pkg_list+=(
            "tshark"
            "iftop"
            "net-tools"
            "neovim"
            "fzf"
        )
    fi

    cat << EOF >> user-data.yaml

package_update: true
package_upgrade: true
packages:
$(for pkg in "${pkg_list[@]}"; do echo "  - $pkg"; done)
EOF

    # For Amazon Linux, ensure systemd-networkd profile covers en* interfaces for DHCP
    local extra_write_files=""
    if [[ "$SELECTED_IMAGE_OS" =~ ^(amazon|amazonlinux)$ && "${NETWORK_TYPE:-dhcp}" != "static" ]]; then
        extra_write_files="  - path: /etc/systemd/network/10-pmx-dhcp.network
    content: |
      [Match]
      Name=en* eth*

      [Network]
      DHCP=yes
"
    fi

    cat << EOF >> user-data.yaml

write_files:
$extra_write_files
EOF

    cat << 'EOF' >> user-data.yaml
  - path: /root/.bashrc.cloud-init
    content: |

      ###
      # Bash prompt adapted from Lissy93/minimal-terminal-prompt (MIT)
      # https://github.com/Lissy93/minimal-terminal-prompt — see CREDITS.md
      # added by cloud-init script
      LS_COLORS="rs=0:di=01;33:ln=01;36:mh=00:pi=40;33:so=01;35:do=01;35:bd=40;33;01:cd=40;33;01:or=40;31;01:mi=00:su=37;41:sg=30;43:ca=30;41:tw=30;42:ow=34;42:st=37;44:ex=01;32"
      export LS_COLORS

      if [ -f /usr/share/bash-completion/completions/fzf ]; then
        source /usr/share/bash-completion/completions/fzf
      fi

      if [ -f /usr/share/doc/fzf/examples/key-bindings.bash ]; then
        source /usr/share/doc/fzf/examples/key-bindings.bash
      fi

      ## Define colors for prompt
      COL_USER_HOST='\[\e[32m\]'
      COL_CURSOR='\[\e[31m\]'
      COL_CURRENT_PATH='\[\e[37m\]'
      COL_GIT_STATUS_CLEAN='\[\e[93m\]'
      COL_GIT_STATUS_CHANGES='\[\e[92m\]'

      ## Text Styles
      RESET='\[\e[0m\]'
      BOLD='\[\e[1m\]'

      ## Config
      SHOW_GIT=true

      ## Git branch parsing
      parse_git_branch() {
          git branch 2> /dev/null | sed -e '/^[^*]/d' -e 's/* \(.*\)/ (\1)/'
      }

      parse_git_changes() {
        if [[ $(git status --porcelain) ]]; then
          echo ${COL_GIT_STATUS_CLEAN}
        else
          echo ${COL_GIT_STATUS_CHANGES}
        fi
      }

      set_bash_prompt(){
        PS1="${RESET}"
        PS1+="${BOLD}${COL_USER_HOST}\u @ \h ${RESET}${COL_CURRENT_PATH}\w "

        if [ "$SHOW_GIT" = true ] && [ "$(git rev-parse --is-inside-work-tree 2> /dev/null)" = true ] ; then
          PS1+="$(parse_git_changes)"
          PS1+="$(parse_git_branch)"
        fi

        PS1+="\n${COL_CURSOR}└─▶ "
        PS1+="${RESET}"
      }

      PROMPT_COMMAND=set_bash_prompt
EOF

    # Add runcmd section with proper variable substitution
    # Using unquoted heredoc so $VMNAME and $USERNAME are replaced with actual values
    cat << EOF >> user-data.yaml

runcmd:
  - if [ -d /run/systemd/system ]; then networkctl reload 2>/dev/null || systemctl restart systemd-networkd 2>/dev/null || true; fi
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - sed -i 's/^127.0.0.1.*/127.0.0.1 localhost $VMNAME/' /etc/hosts
  - echo "Running custom commands"
  - if command -v update-alternatives >/dev/null 2>&1 && [ -f /usr/bin/nvim ]; then update-alternatives --install /usr/bin/editor editor /usr/bin/nvim 60 && update-alternatives --install /usr/bin/vi vi /usr/bin/nvim 60 && update-alternatives --install /usr/bin/vim vim /usr/bin/nvim 60; fi
  - su -c "cat /root/.bashrc.cloud-init >> /home/$USERNAME/.bashrc"
  - su -c "cat /root/.bashrc.cloud-init >> /root/.bashrc"
EOF

    # Create network-config.yaml based on configuration
    create_network_config
}

# Build the cloud-init ISO locally with cloud-localds and upload it as local:iso/cloud-init-<vmid>.iso
# (decision 4). Reads user-data.yaml, meta-data.yaml and network-config.yaml from the current directory.
# Usage: upload_cloud_init_iso <node> <vmid>
upload_cloud_init_iso() {
    local node="$1"
    local vmid="$2"
    local dir iso rc

    if ! command -v cloud-localds >/dev/null 2>&1; then
        error_log "cloud-localds not found (install cloud-image-utils)"
        return 1
    fi
    dir=$(mktemp -d) || return 1
    iso="$dir/cloud-init-$vmid.iso"
    if ! cloud-localds "$iso" user-data.yaml meta-data.yaml --network-config=network-config.yaml \
            >> "${VM_CREATION_LOG:-/dev/null}" 2>&1; then
        error_log "cloud-localds failed to build the cloud-init ISO for VM $vmid"
        rm -rf "$dir"
        return 1
    fi
    local upload_resp upload_out upload_rc_file
    if [ "$OUTPUT_MODE" != "cli" ] && declare -F ui_gauge >/dev/null 2>&1; then
        upload_out="$(mktemp)"
        upload_rc_file="$(mktemp)"
        {
            printf '# Building and uploading cloud-init ISO...\n10\n'
            if proxmox_api_upload "$node" local iso "$iso" >"$upload_out" 2>/dev/null; then
                echo 0 >"$upload_rc_file"
                printf '# Cloud-init ISO uploaded.\n100\n'
            else
                echo 1 >"$upload_rc_file"
                printf '# Cloud-init ISO upload failed.\n100\n'
            fi
        } | ui_gauge "Cloud-init ISO"
        rc="$(cat "$upload_rc_file" 2>/dev/null || echo 1)"
        upload_resp="$(cat "$upload_out" 2>/dev/null || true)"
        rm -f "$upload_out" "$upload_rc_file"
    else
        upload_resp="$(proxmox_api_upload "$node" local iso "$iso" 2>/dev/null)"
        rc=$?
    fi
    [ -n "$upload_resp" ] && debug_log "ISO upload response: $upload_resp"
    rm -rf "$dir"
    if [ $rc -ne 0 ]; then
        error_log "Uploading cloud-init ISO to local:iso on $node failed: $(proxmox_last_error)"
    fi
    return $rc
}

# Echo the --cicustom value for a VMID.
cicustom_value() {
    local vmid="$1"
    echo "user=${CICUSTOM_STORAGE}:snippets/user-${vmid}.yaml,network=${CICUSTOM_STORAGE}:snippets/network-${vmid}.yaml"
}

# Place user-data.yaml / network-config.yaml as <CICUSTOM_STORAGE>:snippets/{user,network}-<vmid>.yaml (mode 0600).
# The PVE API cannot write snippets (upload/download-url content is iso|vztmpl|import only, Phase 4 §1 fact), so
# the file is written by, in order: local mode on this node (pvesm path); CICUSTOM_LOCAL_PATH, the client-side
# mount of the storage root (files go to <path>/snippets/); ssh, only when ALLOW_SSH=1 (decision 3, opt-in).
# Every placement is then verified through the API content listing (F5a: PVE does not check at set time).
# Usage: upload_cicustom_snippets <node> <vmid>
upload_cicustom_snippets() {
    local node="$1" vmid="$2" storage="$CICUSTOM_STORAGE"
    local how kind src vol path listing missing try msg

    check_storage_supports_snippets "$storage" "$node" || return 1
    if [ "$AUTH_METHOD" = "local" ] && [ "$node" = "${HOSTNAME%%.*}" ]; then
        how="local"
    elif [ -n "$CICUSTOM_LOCAL_PATH" ]; then
        how="mount"
    elif [ "$ALLOW_SSH" = "1" ]; then
        how="ssh"
    else
        msg="--cicustom: the Proxmox API cannot upload snippets; set CICUSTOM_LOCAL_PATH (--cicustom-local-path)"
        msg+=" to the client-side mount of storage '$storage', or opt in to SSH with ALLOW_SSH=1 (--allow-ssh)"
        error_log "$msg"
        return 1
    fi

    for kind in user network; do
        src="user-data.yaml"; [ "$kind" = network ] && src="network-config.yaml"
        vol="$storage:snippets/$kind-$vmid.yaml"
        case "$how" in
            local)
                path=$(pvesm path "$vol" 2>/dev/null) \
                    && (umask 077 && mkdir -p "${path%/*}" && cp "$src" "$path") ;;
            mount)
                path="$CICUSTOM_LOCAL_PATH/snippets/$kind-$vmid.yaml"
                (umask 077 && mkdir -p "${path%/*}" && cp "$src" "$path") ;;
            ssh)
                path="root@$node"
                ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new "root@$node" \
                    "p=\$(pvesm path '$vol') && mkdir -p \"\${p%/*}\" && umask 077 && cat > \"\$p\"" < "$src" ;;
        esac || {
            error_log "Writing $vol failed ($how: $path)"
            return 1
        }
        debug_log "Placed $src -> $vol ($how: $path)"
    done

    # ponytail: NFS attribute caching can hide a new file from the node for up to ~30s; poll the listing that long.
    for try in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
        if ! listing=$(proxmox_api_call GET "/nodes/$node/storage/$storage/content" "content=snippets" \
                2>/dev/null); then
            error_log "Cannot list snippets on $storage (node $node) to verify placement: $(proxmox_last_error)"
            return 1
        fi
        # jq -e: an unparsable listing counts as "both missing", never as verified (Phase 4 review MINOR-2)
        if ! missing=$(jq -er --arg u "$storage:snippets/user-$vmid.yaml" \
                --arg n "$storage:snippets/network-$vmid.yaml" \
                '[.data[].volid] as $v | [$u, $n] | map(select(. as $x | $v | index($x) | not)) | join(" ")' \
                <<< "$listing" 2>/dev/null); then
            missing="$storage:snippets/user-$vmid.yaml $storage:snippets/network-$vmid.yaml"
        fi
        [ -z "$missing" ] && return 0
        [ "$try" -lt 15 ] && sleep 2
    done
    msg="Snippets not visible through the API after placement ($how): $missing"
    [ "$how" = "mount" ] && msg+="; is CICUSTOM_LOCAL_PATH ($CICUSTOM_LOCAL_PATH) the mount of storage '$storage'?"
    error_log "$msg"
    return 1
}
