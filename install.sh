#!/bin/sh
set -eu

# ==========================================
#             LKF INSTALLER
# ==========================================

# CONFIGURACION
REPO="TU_USUARIO/TU_REPOSITORIO"
BRANCH="main"

BASE_URL="https://raw.githubusercontent.com/$REPO/$BRANCH"

BIN_DIR="$HOME/.local/bin"

clear 2>/dev/null || true

echo "=========================================="
echo "              LKF INSTALLER"
echo "=========================================="
echo ""
echo "Bienvenido al instalador de LKF"
echo ""

# ==========================================
# 1. ELEGIR NOMBRE
# ==========================================

while true; do

    printf "Nombre de la aplicacion [LKF]: "

    if ! read -r APP_NAME; then
        echo "No se pudo leer el nombre."
        exit 1
    fi

    APP_NAME="${APP_NAME:-LKF}"

    case "$APP_NAME" in
        *[!a-zA-Z0-9_-]*)
            echo "Nombre invalido."
            echo "Utiliza letras, numeros, _ o -."
            ;;

        -*)
            echo "El nombre no puede empezar por -."
            ;;

        *)
            break
            ;;
    esac

done

COMMAND_NAME=$(printf '%s' "$APP_NAME" | tr '[:upper:]' '[:lower:]')

APP_DIR="$HOME/$APP_NAME"

echo ""
echo "=========================================="
echo " CONFIGURACION"
echo "=========================================="
echo ""
echo "Nombre: $APP_NAME"
echo "Carpeta: $APP_DIR"
echo "Comando: $COMMAND_NAME"
echo ""

# ==========================================
# 2. COMPROBAR DEPENDENCIAS DEL SISTEMA
# ==========================================

echo "[1/6] Comprobando herramientas..."

if ! command -v curl >/dev/null 2>&1; then
    echo "ERROR: curl no esta instalado."
    exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then

    echo "Python no encontrado."
    echo "Intentando instalar Python..."

    if command -v apk >/dev/null 2>&1; then

        if [ "$(id -u)" -eq 0 ]; then
            apk add python3 py3-pip py3-virtualenv
        elif command -v sudo >/dev/null 2>&1; then
            sudo apk add python3 py3-pip py3-virtualenv
        elif command -v doas >/dev/null 2>&1; then
            doas apk add python3 py3-pip py3-virtualenv
        else
            echo "ERROR: Se necesitan permisos para instalar Python."
            exit 1
        fi

    else
        echo "ERROR: No se encontro apk."
        exit 1
    fi

fi

echo "Python encontrado:"
python3 --version

# ==========================================
# 3. CREAR DIRECTORIOS
# ==========================================

echo ""
echo "[2/6] Preparando directorios..."

mkdir -p "$APP_DIR"
mkdir -p "$BIN_DIR"

cd "$APP_DIR"

# ==========================================
# 4. DESCARGAR ARCHIVOS
# ==========================================

echo ""
echo "[3/6] Descargando aplicacion..."

curl -fSL \
    "$BASE_URL/app.py" \
    -o app.py.new

curl -fSL \
    "$BASE_URL/requirements.txt" \
    -o requirements.txt.new

mv app.py.new app.py
mv requirements.txt.new requirements.txt

echo "Archivos descargados."

# ==========================================
# 5. ENTORNO VIRTUAL
# ==========================================

echo ""
echo "[4/6] Preparando Python..."

if [ ! -x ".venv/bin/python" ]; then

    if ! python3 -m venv .venv; then

        echo "Intentando utilizar virtualenv..."

        if ! python3 -m virtualenv .venv; then
            echo "ERROR: No se pudo crear el entorno virtual."
            exit 1
        fi

    fi

fi

echo ""
echo "[5/6] Instalando dependencias..."

.venv/bin/python -m pip install -r requirements.txt

# ==========================================
# 6. CREAR COMANDO DE EJECUCION
# ==========================================

echo ""
echo "[6/6] Creando lanzador..."

LAUNCHER="$BIN_DIR/$COMMAND_NAME"

cat > "$LAUNCHER" <<EOF
#!/bin/sh

APP_DIR="\$HOME/$APP_NAME"

if [ ! -f "\$APP_DIR/app.py" ]; then
    echo "ERROR: No se encontro $APP_NAME."
    exit 1
fi

cd "\$APP_DIR"

exec "\$APP_DIR/.venv/bin/python" app.py "\$@"
EOF

chmod +x "$LAUNCHER"

# ==========================================
# 7. FINALIZAR INSTALACION
# ==========================================

echo ""
echo "=========================================="
echo "       INSTALACION COMPLETADA"
echo "=========================================="
echo ""
echo "Aplicacion: $APP_NAME"
echo "Directorio: $APP_DIR"
echo "Comando disponible: $COMMAND_NAME"
echo ""
echo "Para iniciar la aplicacion:"
echo ""
echo "  $LAUNCHER"
echo ""

case ":$PATH:" in
    *":$BIN_DIR:"*)
        echo "Tambien puedes escribir: $COMMAND_NAME"
        ;;
    *)
        echo "Para usar el comando corto en esta terminal:"
        echo "  export PATH=\"\$HOME/.local/bin:\$PATH\""
        echo ""
        echo "Despues podras escribir: $COMMAND_NAME"
        ;;
esac

# ==========================================
# 8. EJECUTAR APLICACION
# ==========================================

echo ""
printf "Iniciar ahora? [S/n]: "

if ! read -r START_NOW; then
    START_NOW="n"
fi

case "$START_NOW" in
    n|N|no|NO)
        echo "Instalacion finalizada."
        ;;

    *)
        echo ""
        echo "Iniciando $APP_NAME..."
        echo ""

        exec "$LAUNCHER"
        ;;
esac