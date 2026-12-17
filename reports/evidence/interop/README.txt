Interoperability and coexistence check, 2026-12-17 (manual run, same machine, address 192.0.2.2)
- Packages installed side by side: rustdesk-1.5.5 veestadesk-1.5.5 
- Files shipped by both packages: 0 (dpkg -L comparison)
- Server: Veesta Desk Server 1.1.16 (static build), key enforced
- Host: Veesta Desk 1.5.5 (veestadesk --server, root, display :91), ID 6096426
- Controller: unmodified upstream RustDesk 1.5.5 (baseline build of tag 1.5.5), second user, display :92
- Result: session window '6096426 - Remote Desktop - RustDesk' opened; controller log: 'TCP Hole Punched', 'secure_connection ok'; the controller shows the Veesta host's screen (screenshot in this directory).
- Both clients ran at the same time; Veesta Desk used /tmp/VeestaDesk-0 and ~/.config/veestadesk, the upstream client ~/.config/rustdesk.
- Not tested: the opposite direction (Veesta Desk controlling an upstream host) and an upstream server.
