#!/usr/bin/env python3
"""
Cliente de mensajería - Un solo archivo
"""

import asyncio
import json
import sys
import os
from datetime import datetime
from getpass import getpass

import httpx
import websockets
from websockets.exceptions import ConnectionClosed

# ======================
# Configuración
# ======================
API_URL = os.getenv("API_URL", "https://mensajeria-cli.onrender.com")
WS_URL = API_URL.replace("http://", "ws://").replace("https://", "wss://")

# ======================
# Estado global
# ======================
username = None
current_chat = None
stop_event = asyncio.Event()


# ======================
# Terminal helpers
# ======================
def clear_line():
    sys.stdout.write("\r\033[K")
    sys.stdout.flush()


def print_message(from_user: str, content: str, timestamp: str = None):
    clear_line()
    time_str = ""
    if timestamp:
        try:
            dt = datetime.fromisoformat(timestamp.replace("Z", "+00:00"))
            time_str = dt.strftime("%H:%M")
        except Exception:
            pass

    if from_user == username:
        prefix = f"[{time_str}] Tú"
    else:
        prefix = f"[{time_str}] {from_user}"

    print(f"{prefix}: {content}")
    show_prompt()


def print_system(text: str):
    clear_line()
    print(f"* {text}")
    show_prompt()


def show_prompt():
    if current_chat:
        sys.stdout.write(f"[{current_chat}] > ")
    else:
        sys.stdout.write("> ")
    sys.stdout.flush()


# ======================
# API calls
# ======================
async def api_register(user: str, password: str) -> tuple[bool, str]:
    async with httpx.AsyncClient(timeout=15) as client:
        try:
            r = await client.post(f"{API_URL}/register", json={
                "username": user,
                "password": password
            })
            if r.status_code == 200:
                return True, "Registrado correctamente"
            return False, r.json().get("detail", r.text)
        except Exception as e:
            return False, str(e)


async def api_login(user: str, password: str) -> tuple[bool, str]:
    async with httpx.AsyncClient(timeout=15) as client:
        try:
            r = await client.post(f"{API_URL}/login", json={
                "username": user,
                "password": password
            })
            if r.status_code == 200:
                return True, "Login correcto"
            return False, r.json().get("detail", "Error de login")
        except Exception as e:
            return False, str(e)


async def api_get_users():
    async with httpx.AsyncClient(timeout=15) as client:
        r = await client.get(f"{API_URL}/users")
        if r.status_code == 200:
            return r.json()
        return []


async def api_send(to: str, content: str) -> bool:
    async with httpx.AsyncClient(timeout=15) as client:
        r = await client.post(
            f"{API_URL}/send",
            params={"from_user": username},
            json={"to": to, "content": content}
        )
        return r.status_code == 200


# ======================
# WebSocket
# ======================
async def websocket_handler():
    uri = f"{WS_URL}/ws/{username}"

    while not stop_event.is_set():
        try:
            async with websockets.connect(uri, ping_interval=20, ping_timeout=20) as ws:
                print_system("Conectado")

                async for raw in ws:
                    if stop_event.is_set():
                        break
                    try:
                        data = json.loads(raw)
                        if data.get("type") == "message":
                            # Mostrar siempre si no hay chat abierto,
                            # o si el mensaje es del chat actual
                            if (current_chat is None or
                                data["from"] == current_chat or
                                data["to"] == current_chat):
                                print_message(
                                    data["from"],
                                    data["content"],
                                    data.get("created_at")
                                )
                    except Exception:
                        pass

        except ConnectionClosed:
            print_system("Conexión perdida. Reconectando...")
            await asyncio.sleep(2)
        except Exception as e:
            print_system(f"Error de conexión: {e}. Reintentando...")
            await asyncio.sleep(3)


# ======================
# Input loop
# ======================
async def input_loop():
    global current_chat
    loop = asyncio.get_event_loop()

    while not stop_event.is_set():
        show_prompt()
        try:
            line = await loop.run_in_executor(None, sys.stdin.readline)
        except Exception:
            break

        if not line:
            break

        line = line.strip()
        if not line:
            continue

        if line.startswith("/"):
            parts = line.split(maxsplit=1)
            cmd = parts[0].lower()

            if cmd in ("/quit", "/exit"):
                stop_event.set()
                break

            elif cmd == "/users":
                users = await api_get_users()
                print_system("Usuarios:")
                for u in users:
                    status = "online" if u.get("is_online") else "offline"
                    print(f"  {u['username']} ({status})")

            elif cmd == "/chat":
                if len(parts) < 2:
                    print_system("Uso: /chat <username>")
                    continue
                current_chat = parts[1].strip()
                print_system(f"Chat iniciado con {current_chat}")

            elif cmd == "/close":
                current_chat = None
                print_system("Chat cerrado")

            elif cmd == "/help":
                print_system("Comandos disponibles:")
                print("  /users          → listar usuarios")
                print("  /chat <user>    → hablar con alguien")
                print("  /close          → cerrar chat actual")
                print("  /quit           → salir")

            else:
                print_system("Comando desconocido. Escribe /help")

        else:
            if not current_chat:
                print_system("Primero elige con quién hablar → /chat <username>")
                continue

            content = line
            ok = await api_send(current_chat, content)
            if ok:
                print_message(username, content)
            else:
                print_system("Error al enviar el mensaje")


# ======================
# Auth flow
# ======================
async def auth_flow() -> bool:
    global username

    print("=== Messaging Client ===\n")
    print("1. Iniciar sesión")
    print("2. Registrarse")
    choice = input("Elige (1/2): ").strip()

    user = input("Usuario: ").strip()
    password = getpass("Contraseña: ").strip()

    if not user or not password:
        print("Usuario y contraseña son obligatorios")
        return False

    if choice == "2":
        ok, msg = await api_register(user, password)
        print(msg)
        if not ok:
            return False
        # Después de registrar, hacemos login automático
        ok, msg = await api_login(user, password)
        if not ok:
            print(msg)
            return False
    else:
        ok, msg = await api_login(user, password)
        print(msg)
        if not ok:
            return False

    username = user
    return True


# ======================
# Main
# ======================
async def main():
    if not await auth_flow():
        return

    print(f"\nBienvenido, {username}")
    print("Escribe /help para ver los comandos\n")

    ws_task = asyncio.create_task(websocket_handler())
    input_task = asyncio.create_task(input_loop())

    await stop_event.wait()

    ws_task.cancel()
    input_task.cancel()
    print("\nSesión cerrada.")


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\nSaliendo...")