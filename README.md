# AIChatApp

Нативное iOS-приложение (`AIChatApp`) для работы с домашним ИИ-сервером (Open WebUI + Ollama + гостевой API-шлюз).

## Структура репозитория

- `ios/` — Xcode-проект (`AIChatApp.xcodeproj`) на SwiftUI:
  - `Views/WebView.swift` — встроенный WKWebView с поддержкой cookie-сессии домена `ai.iloveputinnnn.ru`
  - `Views/SettingsSheetView.swift` — настройка адреса ИИ-сервера
  - `Services/AppConfig.swift` — хранение конфигурации и URL по умолчанию
- `server/` — серверные компоненты:
  - `damian-guest/server.py` — лёгкий Python HTTP-сервер (`127.0.0.1:18096`), проксирующий гостевые запросы к локальному Ollama с квотированием по IP/дням (SQLite).

## Как приложение обращается к серверу

- По умолчанию `AppConfig.swift` обращается к `https://ai.iloveputinnnn.ru`.
- На сервере Nginx маршрутизирует запросы так:
  - Авторизованные пользователи (с cookie `token`) проксируются на Open WebUI (`http://127.0.0.1:3080`, WebSocket включён).
  - Неавторизованные пользователи перенаправляются на `/guest/`, где работает интерфейс на базе `damian-guest/server.py`:
    - `GET /guest/api/models` — список доступных моделей Ollama
    - `POST /guest/api/chat` — отправка сообщений в чат с лимитом запросов.
