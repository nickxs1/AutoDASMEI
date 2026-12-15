
#!/data/data/com.termux/files/usr/bin/bash

set -e

echo "======================================"
echo " INSTALADOR TAILSCALE - TERMUX ARM64"
echo "======================================"

pkg update -y
pkg upgrade -y
pkg install -y proot wget tar

VERSION="1.106.5"
ARQUIVO="tailscale_${VERSION}_arm64.tgz"
URL="https://pkgs.tailscale.com/stable/${ARQUIVO}"
PASTA="$HOME/tailscale_${VERSION}_arm64"

mkdir -p "$HOME/.tailscale"

cd "$HOME"

if [ ! -f "$ARQUIVO" ]; then
    echo "[1/5] Baixando Tailscale..."
    wget -O "$ARQUIVO" "$URL"
fi

if [ ! -x "$PASTA/tailscaled" ] || [ ! -x "$PASTA/tailscale" ]; then
    echo "[2/5] Extraindo arquivos..."
    mkdir -p "$PASTA"
    tar -xzf "$ARQUIVO" -C "$PASTA" --strip-components=1
fi

if [ ! -x "$PASTA/tailscaled" ] || [ ! -x "$PASTA/tailscale" ]; then
    echo "ERRO: binários não encontrados em $PASTA"
    exit 1
fi

echo "[3/5] Criando script de inicialização..."

cat > "$HOME/iniciar_tailscale.sh" <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash

PASTA="$HOME/tailscale_1.106.5_arm64"
DAEMON="$PASTA/tailscaled"
SOCKET="$HOME/.tailscale/tailscaled.sock"
STATE="$HOME/.tailscale/tailscaled.state"
PIDFILE="$HOME/.tailscale/tailscaled.pid"
LOG="$HOME/tailscaled.log"

mkdir -p "$HOME/.tailscale"

# Evita iniciar duas instâncias
if [ -f "$PIDFILE" ]; then
    PID=$(cat "$PIDFILE")
    if kill -0 "$PID" 2>/dev/null; then
        echo "Tailscale já está em execução. PID: $PID"
        exit 0
    fi
fi

# Remove socket antigo
rm -f "$SOCKET"

echo "Iniciando Tailscale..."

nohup proot "$DAEMON" \
    --tun=userspace-networking \
    --state="$STATE" \
    --socket="$SOCKET" \
    --socks5-server=127.0.0.1:1055 \
    >> "$LOG" 2>&1 &

PID=$!
echo "$PID" > "$PIDFILE"

sleep 3

if kill -0 "$PID" 2>/dev/null; then
    echo "Tailscale iniciado com sucesso!"
    echo "PID: $PID"
    echo "Socket: $SOCKET"
    echo "Log: $LOG"
else
    echo "Falha ao iniciar. Verifique: $LOG"
    rm -f "$PIDFILE"
    exit 1
fi
EOF

echo "[4/5] Criando scripts auxiliares..."

cat > "$HOME/parar_tailscale.sh" <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash

PIDFILE="$HOME/.tailscale/tailscaled.pid"

if [ -f "$PIDFILE" ]; then
    PID=$(cat "$PIDFILE")
    kill "$PID" 2>/dev/null || true
    rm -f "$PIDFILE"
    echo "Tailscale parado."
else
    echo "PID não encontrado."
fi
EOF

cat > "$HOME/status_tailscale.sh" <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash

SOCKET="$HOME/.tailscale/tailscaled.sock"
BIN="$HOME/tailscale_1.106.5_arm64/tailscale"

"$BIN" --socket="$SOCKET" status
EOF

cat > "$HOME/conectar_tailscale.sh" <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash

"$HOME/tailscale_1.106.5_arm64/tailscale" \
    --socket="$HOME/.tailscale/tailscaled.sock" up
EOF

chmod +x "$HOME/"{iniciar,parar,status,conectar}_tailscale.sh

echo "[5/5] Preparando inicialização automática..."

mkdir -p "$HOME/.termux/boot"

cat > "$HOME/.termux/boot/01-tailscale" <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash

# Mantém o Android acordado
termux-wake-lock

# Aguarda a inicialização do Termux
sleep 10

# Inicia o Tailscale
"$HOME/iniciar_tailscale.sh"
EOF

chmod +x "$HOME/.termux/boot/01-tailscale"

echo ""
echo "======================================"
echo " INSTALAÇÃO CONCLUÍDA!"
echo "======================================"
echo ""
echo "Iniciar:   ~/iniciar_tailscale.sh"
echo "Conectar:  ~/conectar_tailscale.sh"
echo "Status:    ~/status_tailscale.sh"
echo "Parar:     ~/parar_tailscale.sh"
echo ""
echo "Log:       ~/tailscaled.log"
echo ""
echo "IMPORTANTE: instale e configure o Termux:Boot."
