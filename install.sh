#!/bin/sh
set -eu

# ==========================================
#             LKF INSTALLER
# ==========================================

REPO="daniel-0000-arroyo/lfk_archives"
BRANCH="main"

BASE_URL="https://raw.githubusercontent.com/$REPO/$BRANCH"

DEFAULT_NAME="LKF"
BIN_DIR="$HOME/.local/bin"

clear 2>/dev/null || true

echo "=========================================="
echo "              LKF INSTALLER"
echo "=========================================="
echo ""
echo "Repositorio: $REPO"
echo "Bienvenido al instalador de LKF."
echo ""

# ==========================================
# 1. ELEGIR NOMBRE
# ==========================================

while true; do

    printf "Nombre de la aplicacion [LKF]: "

    if ! read -r APP_NAME; then
        echo "ERROR: No se pudo leer el nombre."
        exit 1
    fi

    APP_NAME="${APP_NAME:-$DEFAULT_NAME}"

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

COMMAND_NAME=$(
    printf '%s' "$APP_NAME" |
    tr '[:upper:]' '[:lower:]'
)

APP_DIR="$HOME/$APP_NAME"
LAUNCHER="$BIN_DIR/$COMMAND_NAME"

echo ""
echo "=========================================="
echo "             CONFIGURACION"
echo "=========================================="
echo ""
echo "Nombre: $APP_NAME"
echo "Directorio: $APP_DIR"
echo "Comando: $COMMAND_NAME"
echo ""

# ==========================================
# 2. COMPROBAR HERRAMIENTAS
# ==========================================

echo "[1/7] Comprobando herramientas..."

if ! command -v curl >/dev/null 2>&1; then
    echo "ERROR: curl no esta instalado."
    exit 1
fi

install_python() {

    if ! command -v apk >/dev/null 2>&1; then
        echo "ERROR: No se encontro apk."
        return 1
    fi

    if [ "$(id -u)" -eq 0 ]; then
        apk add python3 py3-pip py3-virtualenv

    elif command -v sudo >/dev/null 2>&1; then
        sudo apk add python3 py3-pip py3-virtualenv

    elif command -v doas >/dev/null 2>&1; then
        doas apk add python3 py3-pip py3-virtualenv

    else
        echo "ERROR: No hay permisos para instalar Python."
        return 1
    fi
}

if ! command -v python3 >/dev/null 2>&1; then
    echo "Python no encontrado."
    install_python
fi

python3 --version

# ==========================================
# 3. CREAR DIRECTORIOS
# ==========================================

echo ""
echo "[2/7] Preparando directorios..."

mkdir -p "$APP_DIR"
mkdir -p "$BIN_DIR"

cd "$APP_DIR"

# ==========================================
# 4. DESCARGAR APLICACION
# ==========================================

echo ""
echo "[3/7] Descargando LKF desde GitHub..."

curl -fSL \
    "$BASE_URL/app.py" \
    -o app.py.new

if ! curl -fSL \
    "$BASE_URL/requirements.txt" \
    -o requirements.txt.new; then

    rm -f app.py.new requirements.txt.new

    echo "ERROR: Fallo al descargar dependencias."
    exit 1
fi

mv app.py.new app.py
mv requirements.txt.new requirements.txt

echo "Descarga completada."

# ==========================================
# 5. CREAR ENTORNO VIRTUAL
# ==========================================

echo ""
echo "[4/7] Configurando Python..."

if [ ! -x ".venv/bin/python" ]; then

    if ! python3 -m venv .venv; then

        echo "Intentando utilizar virtualenv..."

        if ! python3 -m virtualenv .venv; then
            echo "ERROR: No se pudo crear el entorno."
            exit 1
        fi

    fi
fi

echo "Instalando dependencias..."

.venv/bin/python -m pip install -r requirements.txt

echo "Dependencias instaladas."

# ==========================================
# 6. CREAR LANZADOR
# ==========================================

echo ""
echo "[5/7] Creando comando..."

cat > "$LAUNCHER" <<EOF
#!/bin/sh

APP_DIR="\$HOME/$APP_NAME"

if [ ! -f "\$APP_DIR/app.py" ]; then
    echo "ERROR: No se encontro la aplicacion."
    exit 1
fi

cd "\$APP_DIR"

exec "\$APP_DIR/.venv/bin/python" app.py "\$@"
EOF

chmod +x "$LAUNCHER"

echo "Comando creado: $COMMAND_NAME"

# ==========================================
# 7. CONFIGURAR PATH
# ==========================================

echo ""
echo "[6/7] Configurando PATH..."

PATH_LINE='export PATH="$HOME/.local/bin:$PATH"'

add_path_to_file() {

    CONFIG_FILE="$1"

    touch "$CONFIG_FILE"

    if ! grep -Fqx "$PATH_LINE" "$CONFIG_FILE"; then
        printf '\n# LKF - Application launcher\n' >> "$CONFIG_FILE"
        printf '%s\n' "$PATH_LINE" >> "$CONFIG_FILE"
    fi
}

add_path_to_file "$HOME/.profile"

if [ -f "$HOME/.bashrc" ]; then
    add_path_to_file "$HOME/.bashrc"
fi

add_path_to_file "$HOME/.ashrc"

ENV_LINE='export ENV="$HOME/.ashrc"'

if ! grep -Fqx "$ENV_LINE" "$HOME/.profile"; then
    printf '\n# LKF - Ash configuration\n' >> "$HOME/.profile"
    printf '%s\n' "$ENV_LINE" >> "$HOME/.profile"
fi

case ":$PATH:" in
    *":$BIN_DIR:"*)
        ;;
    *)
        PATH="$BIN_DIR:$PATH"
        export PATH
        ;;
esac

echo "PATH configurado."

# ==========================================
# 8. VERIFICAR INSTALACION
# ==========================================

echo ""
echo "[7/7] Verificando instalacion..."

if [ ! -x "$LAUNCHER" ]; then
    echo "ERROR: No se pudo crear el lanzador."
    exit 1
fi

if [ ! -f "$APP_DIR/app.py" ]; then
    echo "ERROR: No se encontro app.py."
    exit 1
fi

echo "Verificacion completada."

# ==========================================
# 9. INSTRUCCIONES FINALES
# ==========================================

show_instructions() {

    echo ""
    echo "=========================================="
    echo "        LKF - INSTALLATION GUIDE"
    echo "=========================================="
    echo ""
    echo "INSTALACION COMPLETADA"
    echo ""
    echo "Nombre: $APP_NAME"
    echo "Repositorio: $REPO"
    echo "Directorio: $APP_DIR"
    echo "Comando: $COMMAND_NAME"
    echo ""

    echo "------------------------------------------"
    echo " 1. EJECUTAR LA APLICACION"
    echo "------------------------------------------"
    echo ""
    echo "Abre una terminal y escribe:"
    echo ""
    echo "   $COMMAND_NAME"
    echo ""
    echo "Si el comando no funciona todavia:"
    echo ""
    echo '   . "$HOME/.profile"'
    echo ""
    echo "Despues ejecuta:"
    echo ""
    echo "   $COMMAND_NAME"
    echo ""

    echo "------------------------------------------"
    echo " 2. EJECUCION DIRECTA"
    echo "------------------------------------------"
    echo ""
    echo "Tambien puedes ejecutar:"
    echo ""
    echo "   $LAUNCHER"
    echo ""

    echo "------------------------------------------"
    echo " 3. ACTUALIZAR LA APLICACION"
    echo "------------------------------------------"
    echo ""
    echo "Para actualizar, descarga nuevamente"
    echo "el instalador desde GitHub:"
    echo ""
    echo "   curl -fSL $BASE_URL/install.sh -o install.sh"
    echo ""
    echo "Revisa el archivo descargado:"
    echo ""
    echo "   cat install.sh"
    echo ""
    echo "Y ejecutalo:"
    echo ""
    echo "   sh install.sh"
    echo ""
    echo "Selecciona el mismo nombre de instalacion."
    echo ""

    echo "------------------------------------------"
    echo " 4. UBICACION DE LOS ARCHIVOS"
    echo "------------------------------------------"
    echo ""
    echo "Directorio:"
    echo ""
    echo "   $APP_DIR"
    echo ""
    echo "Archivo principal:"
    echo ""
    echo "   $APP_DIR/app.py"
    echo ""

    echo "------------------------------------------"
    echo " 5. DESINSTALAR"
    echo "------------------------------------------"
    echo ""
    echo "Para eliminar esta instalacion:"
    echo ""
    echo "   rm -ri \"$APP_DIR\""
    echo ""
    echo "Para eliminar su lanzador:"
    echo ""
    echo "   rm -i \"$LAUNCHER\""
    echo ""
    echo "Nota: estas acciones eliminan los"
    echo "archivos indicados, no Python."
    echo ""

    echo "------------------------------------------"
    echo " 6. AYUDA"
    echo "------------------------------------------"
    echo ""
    echo "Si la aplicacion no inicia, prueba:"
    echo ""
    echo "   $APP_DIR/.venv/bin/python $APP_DIR/app.py"
    echo ""
    echo "Comprueba tambien tu conexion a Internet"
    echo "y la disponibilidad de la API."
    echo ""

    echo "=========================================="
    echo "              LKF READY"
    echo "=========================================="
    echo ""
}

show_instructions

# ==========================================
# 10. INICIAR APLICACION
# ==========================================

echo ""
printf "Deseas iniciar $APP_NAME ahora? [S/n]: "

if ! read -r START_NOW; then
    START_NOW="n"
fi

case "$START_NOW" in

    n|N|no|NO)
        echo ""
        echo "Instalacion finalizada."
        echo ""
        echo "Para iniciar: $COMMAND_NAME"
        ;;

    *)
        echo ""
        echo "Iniciando $APP_NAME..."
        echo ""

        "$LAUNCHER"
        ;;

esac
