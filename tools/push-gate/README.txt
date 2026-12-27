Shotsearch push gate (laptop side)
==================================

What this does
--------------
Lets the VM push code to this laptop over a temporary cloudflared tunnel,
without the VM ever holding a GitHub credential. The laptop forwards only
branches named agent/* to GitHub.

One-time setup on the laptop
----------------------------
1. Install Git for Windows (git --version works).
2. Install cloudflared:
     winget install -e --id Cloudflare.cloudflared
   (or put cloudflared.exe next to this file)
3. Install Python 3:
     winget install -e --id Python.Python.3.13
   (if you already have Python, `py --version` or `python --version` works)
4. Sign in to GitHub once, so pushes from the hook work without a prompt:
     git ls-remote https://github.com/diljithprdev/shotsearch.git
   A browser window opens; sign in and approve. Running it again should print
   nothing (or refs) without asking.

Every session
-------------
1. Double-click start-gate.bat
2. Wait for "TUNNEL IS OPEN". Copy the https://vm:... URL it prints.
3. Paste that URL into the OpenCode chat with the VM.
4. Keep the window open while the VM pushes. Ctrl+C stops the gate and closes
   the tunnel; the secret dies with it.

What the VM can and cannot do
-----------------------------
- Can push new commits to refs/heads/agent/* (force-push to its own agent/*
  branch is allowed).
- Cannot push main or any other ref, cannot delete branches, cannot touch any
  other repository, cannot read your GitHub token.
- The VM's push output shows "gate: forwarding ... to github" or the GitHub
  error if the forward failed.

Files
-----
gate.py             the gate server (Python standard library only)
start-gate.bat      Windows launcher (creates the bare repo, starts gate + tunnel)
hooks/pre-receive   whitelist: only refs/heads/agent/*, no deletes
hooks/post-receive  forwards accepted branches to GitHub
shotsearch.git/     created automatically on first start (the bare repo)
