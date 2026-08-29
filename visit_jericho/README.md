# visit_jericho

Flutter frontend for Visit Jericho.

## Android USB backend connection

If you run the app on a physical Android phone over USB, `http://localhost:3000` in `.env` points to the phone itself, not your Windows PC. Use one of these approaches:

1. Preferred for USB debugging:

```bash
adb reverse tcp:3000 tcp:3000
```

Then keep `API_BASE_URL=http://localhost:3000`.

2. If you do not want to use `adb reverse`, set `API_BASE_URL` to your PC LAN IP, for example:

```env
API_BASE_URL=http://192.168.1.20:3000
```

Make sure the Node backend is running and Windows Firewall allows port `3000`.
