#!/bin/bash
###############################################################
# userdata.sh — Runs on first boot as root
# Installs Docker, pulls images, runs all containers
###############################################################

set -euxo pipefail
exec > /var/log/userdata.log 2>&1

#PROJECT="${project}"
PROJECT="docker-stack"

echo "===== [$PROJECT] Starting bootstrap at $(date) ====="

###############################################################
# 1. System update
###############################################################
dnf update -y

###############################################################
# 2. Install Docker (Amazon Linux 2023)
###############################################################
dnf install -y docker
systemctl enable docker
systemctl start docker

# Allow ec2-user to run Docker without sudo
usermod -aG docker ec2-user

###############################################################
# 3. Install Docker Compose v2 plugin
###############################################################
DOCKER_CONFIG=/usr/local/lib/docker
mkdir -p "$DOCKER_CONFIG/cli-plugins"
curl -SL "https://github.com/docker/compose/releases/download/v2.27.0/docker-compose-linux-x86_64" \
     -o "$DOCKER_CONFIG/cli-plugins/docker-compose"
chmod +x "$DOCKER_CONFIG/cli-plugins/docker-compose"
ln -sf "$DOCKER_CONFIG/cli-plugins/docker-compose" /usr/local/bin/docker-compose

###############################################################
# 4. Install useful supporting packages
###############################################################
dnf install -y \
  git \
  curl \
  wget \
  htop \
  jq \
  tar \
  unzip \
  amazon-cloudwatch-agent

###############################################################
# 5. Create project directory structure
###############################################################
PROJECT_DIR="/opt/$PROJECT"
mkdir -p "$PROJECT_DIR"/{prometheus,grafana/provisioning/{datasources,dashboards},nginx/conf.d}
chown -R ec2-user:ec2-user "$PROJECT_DIR"

###############################################################
# 6. Pull Docker images
###############################################################
echo "--- Pulling Docker images ---"
docker pull nginx:latest
docker pull python:3.12-slim
docker pull prom/prometheus:latest
docker pull grafana/grafana:latest
docker pull prom/node-exporter:latest   # Host metrics → Prometheus

###############################################################
# 7. Write Prometheus config
###############################################################
cat > "$PROJECT_DIR/prometheus/prometheus.yml" <<'EOF'
global:
  scrape_interval:     15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'node_exporter'
    static_configs:
      - targets: ['node-exporter:9100']

  - job_name: 'nginx'
    static_configs:
      - targets: ['nginx-exporter:9113']
EOF

###############################################################
# 8. Write Grafana datasource provisioning
###############################################################
cat > "$PROJECT_DIR/grafana/provisioning/datasources/prometheus.yml" <<'EOF'
apiVersion: 1
datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: false
EOF

###############################################################
# 9. Write Nginx default config
###############################################################
cat > "$PROJECT_DIR/nginx/conf.d/default.conf" <<'EOF'
server {
    listen 80;
    server_name _;

    location / {
        root   /usr/share/nginx/html;
        index  index.html;
    }

    # Expose /stub_status for nginx-exporter
    location /stub_status {
        stub_status;
        allow 172.0.0.0/8;  # Docker network
        deny all;
    }
}
EOF

###############################################################
# 10. Write Docker Compose file
###############################################################
cat > "$PROJECT_DIR/docker-compose.yml" <<'EOF'
version: "3.9"

networks:
  monitoring:
    driver: bridge

volumes:
  prometheus_data:
  grafana_data:

services:

  # ── Nginx ─────────────────────────────────────────────────
  nginx:
    image: nginx:latest
    container_name: nginx
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx/conf.d:/etc/nginx/conf.d:ro
    networks:
      - monitoring

  # ── Python (long-running example app / placeholder) ───────
  python-app:
    image: python:3.12-slim
    container_name: python-app
    restart: unless-stopped
    command: python -c "import http.server, socketserver; socketserver.TCPServer(('', 8080), http.server.SimpleHTTPRequestHandler).serve_forever()"
    networks:
      - monitoring

  # ── Prometheus ────────────────────────────────────────────
  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    restart: unless-stopped
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus/prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - prometheus_data:/prometheus
    command:
      - "--config.file=/etc/prometheus/prometheus.yml"
      - "--storage.tsdb.path=/prometheus"
      - "--storage.tsdb.retention.time=15d"
      - "--web.enable-lifecycle"
    networks:
      - monitoring

  # ── Grafana ───────────────────────────────────────────────
  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    restart: unless-stopped
    ports:
      - "3000:3000"
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=ChangeMe123!
      - GF_USERS_ALLOW_SIGN_UP=false
    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana/provisioning:/etc/grafana/provisioning:ro
    depends_on:
      - prometheus
    networks:
      - monitoring

  # ── Node Exporter (host metrics → Prometheus) ─────────────
  node-exporter:
    image: prom/node-exporter:latest
    container_name: node-exporter
    restart: unless-stopped
    ports:
      - "9100:9100"
    volumes:
      - /proc:/host/proc:ro
      - /sys:/host/sys:ro
      - /:/rootfs:ro
    command:
      - "--path.procfs=/host/proc"
      - "--path.rootfs=/rootfs"
      - "--path.sysfs=/host/sys"
      - "--collector.filesystem.mount-points-exclude=^/(sys|proc|dev|host|etc)($$|/)"
    networks:
      - monitoring
EOF

###############################################################
# 11. Start all containers via Docker Compose
###############################################################
cd "$PROJECT_DIR"
docker-compose up -d

###############################################################
# 12. Create systemd service so stack restarts on reboot
###############################################################
cat > /etc/systemd/system/docker-stack.service <<EOF
[Unit]
Description=$PROJECT Docker Compose Stack
Requires=docker.service
After=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=$PROJECT_DIR
ExecStart=/usr/local/bin/docker-compose up -d
ExecStop=/usr/local/bin/docker-compose down
TimeoutStartSec=180

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable docker-stack.service

###############################################################
# Done
###############################################################
echo "===== Bootstrap complete at $(date) ====="
echo "Services running:"
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
