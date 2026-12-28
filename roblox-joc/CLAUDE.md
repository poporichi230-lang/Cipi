# Vault Breakers (joc Roblox)

Citește întâi PLAN.md. Răspunde în română, scurt, fără jargon. Proprietarul nu e programator: fă singur tot ce poți.

- Cere „da” înainte de orice costă bani sau Robux, de publicare și de reclame.
- Nu controla Roblox Studio prin ecran (îngheață). Folosește uneltele MCP `Roblox_Studio`, configurate în `.mcp.json`.
  Dacă lipsesc: Studio deschis, apoi Assistant → ⋯ → Settings → MCP Servers → Enable Studio as MCP server.
- Sursa adevărului e codul din `src/`. Când schimbi ceva în Studio, schimbă și aici, apoi refă `VaultBreakers.rbxl`.
- Construire: `rojo build -o VaultBreakers.rbxl`. Teste: `lune run tests/run` (au nevoie de fișierul construit).
- Serverul decide banii și premiile; ecranul jucătorului doar arată.
- Citește scripturile din modelele gratuite înainte să le inserezi.

## Primul lucru de făcut pe laptop

Jocul a fost testat doar pe un Roblox simulat, niciodată în Studio. Deschide `VaultBreakers.rbxl`, pornește Play prin MCP,
citește consola, joacă bucla o dată (spart, vândut, cumpărat, poartă, seif), fă capturi și pe ecran de telefon, repară ce apare.
