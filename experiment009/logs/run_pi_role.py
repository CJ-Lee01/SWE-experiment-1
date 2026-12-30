import json
import os
import shutil
import subprocess
import sys
import time

def main():
    role = sys.argv[1]
    cwd = os.path.abspath(sys.argv[2])
    prompt_path = os.path.abspath(sys.argv[3])
    log_path = os.path.abspath(sys.argv[4])
    tools = sys.argv[5] if len(sys.argv) > 5 else "read,write,edit"
    timeout = int(sys.argv[6]) if len(sys.argv) > 6 else 1800

    prompt = open(prompt_path, encoding="utf-8").read()
    node = shutil.which("node") or r"C:\Program Files\nodejs\node.exe"
    launcher = r"C:\Users\chunj\.pi\agent\bin\pi-launcher.js"
    args = [
        node,
        launcher,
        "--print",
        "--model",
        "deepseek/deepseek-flash",
        "--tools",
        tools,
        "--no-context-files",
        "--no-skills",
        "--no-extensions",
        "--no-mcp",
        "--no-prompt-templates",
        "--no-session",
        prompt,
    ]
    started = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    try:
        proc = subprocess.run(
            args,
            cwd=cwd,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
        )
        rc = proc.returncode
        stdout = proc.stdout
        stderr = proc.stderr
        timed_out = False
    except subprocess.TimeoutExpired as exc:
        rc = 124
        stdout = exc.stdout or ""
        stderr = (exc.stderr or "") + f"\nTIMEOUT after {timeout}s\n"
        timed_out = True
    ended = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    os.makedirs(os.path.dirname(log_path), exist_ok=True)
    with open(log_path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(f"role={role}\n")
        fh.write(f"cwd={cwd}\n")
        fh.write(f"model=deepseek/deepseek-flash\n")
        fh.write(f"tools={tools}\n")
        fh.write(f"started_utc={started}\n")
        fh.write(f"ended_utc={ended}\n")
        fh.write(f"exit_code={rc}\n")
        fh.write(f"timed_out={timed_out}\n")
        fh.write("\n===== STDOUT =====\n")
        fh.write(stdout)
        fh.write("\n===== STDERR =====\n")
        fh.write(stderr)
    print(json.dumps({
        "role": role,
        "cwd": cwd,
        "log": log_path,
        "exit_code": rc,
        "timed_out": timed_out,
        "stdout_chars": len(stdout),
        "stderr_chars": len(stderr),
    }))
    sys.exit(rc)

if __name__ == "__main__":
    main()
