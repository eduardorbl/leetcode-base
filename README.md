# C++ LeetCode Project – Fast Build/Test on Windows (MSYS2 UCRT64 + VS Code)

A minimal, **repeatable** workflow to build, run, and compare C++ solutions that read from **stdin** and write to **stdout** — with a colorized test runner, first-difference highlighting, timeouts, and tight VS Code integration.

> Works on **Windows 11** with **MSYS2 UCRT64** (GCC) and **PowerShell 5.1+** (or PowerShell 7+).

---

## ✨ Highlights

* **Zero boilerplate per problem**: put your solution in `main.cpp`, tests in `input/` + `output/`.
* **Automated test runner** (`run_tests.ps1`):

  * Compiles only when needed (or `-Rebuild`).
  * Runs all inputs and compares with expected outputs.
  * **RELAXED compare** by default (normalizes EOL + trims trailing spaces).
  * **STRICT compare** available.
  * Prints **first mismatch** with **colored caret** at the differing character.
  * **Timeout** per case.
  * Optional previews for **stdout/expected/input** (suppressed for huge files).
* **VS Code integration**:

  * Tasks for **Build / Run / Test**.
  * Debug with **GDB** from MSYS2 UCRT64.
* **Robust on Windows**:

  * ASCII-safe script (avoid “smart quotes”, em dashes).
  * PowerShell-friendly paths and execution.

---

## 📦 Folder Structure

```
project-root/
├── main.cpp          # Your solution: read from std::cin, write to std::cout
├── run_tests.ps1     # PowerShell test runner (colorized, diff, timeouts)
├── input/            # Inputs: *.txt (each file is one test case)
├── output/           # Expected outputs: *.txt (names must match input/)
└── .vscode/          # VS Code configs (optional but recommended)
    ├── tasks.json
    ├── launch.json
    ├── c_cpp_properties.json
    └── settings.json
```

---

## ✅ Prerequisites

* **MSYS2 UCRT64** toolchain (recommended if you already use MSYS2):

  * Use the **MSYS2 UCRT64** environment (modern compatibility).
  * GCC (g++), GDB, CMake, Ninja are typically installed via `pacman`.
* **PowerShell** 5.1+ (Windows PowerShell) or **PowerShell 7+**.
* **VS Code** with **C/C++** extension (`ms-vscode.cpptools`) for IntelliSense/Debug.

> **Verify toolchain**

```powershell
& "C:\msys64\ucrt64\bin\g++.exe" --version
& "C:\msys64\ucrt64\bin\gdb.exe" --version
```

---

## 🚀 Quick Start

1. Put your solution in **`main.cpp`** (read from `std::cin`, print to `std::cout`).
2. Create tests:

   * `input\case1.txt` ↔ `output\case1.txt` (filenames **must** match).
3. Run all tests:

   ```powershell
   powershell -File .\run_tests.ps1
   ```
4. See a colorized report per test and a summary at the end.

---

## 🧪 Test Conventions

* For each `input\NAME.txt`, create `output\NAME.txt`.
* The runner feeds the **entire** input file to your program’s **stdin**.
* **RELAXED** compare (default): normalizes line endings and trims trailing spaces on each line (friendlier for Windows ↔ Unix).
* Switch to **STRICT** to compare byte-for-byte:

  ```powershell
  powershell -File .\run_tests.ps1 -Strict
  ```

---

## 🛠️ Script Features (run_tests.ps1)

* **Builds if needed** (based on timestamps) or with `-Rebuild`.
* Auto-discovers `*.cpp` in the project root if `-Sources` aren’t specified.
* Colored **first difference** with line number and a caret pointing at the mismatch.
* Optional **input preview** on failure (suppressed if too large).
* Per-case **timeout** with a clear `[TIMEOUT]` mark.
* Clear status per test: **PASS / FAIL / MISSING / TIMEOUT**.

---

## 🔧 Command-Line Options

| Option                  | Type     |                        Default | Description                                                                           |
| ----------------------- | -------- | -----------------------------: | ------------------------------------------------------------------------------------- |
| `-InputDir`             | string   |                        `input` | Directory containing input files.                                                     |
| `-OutputDir`            | string   |                       `output` | Directory containing expected outputs.                                                |
| `-Exe`                  | string   |                     `main.exe` | Output executable name.                                                               |
| `-Sources`              | string[] |                `@("main.cpp")` | Source files to compile; if omitted and none found, compiles **all `*.cpp`** in root. |
| `-Compiler`             | string   | `C:\msys64\ucrt64\bin\g++.exe` | Path to `g++`. If not found, the script will try `g++.exe` in `PATH`.                 |
| `-CppStd`               | string   |                        `c++17` | C++ standard passed to `-std=`.                                                       |
| `-CxxFlags`             | string[] |         `-O2 -g -Wall -Wextra` | Extra compile flags.                                                                  |
| `-TimeoutMs`            | int      |                         `5000` | Timeout per test case (milliseconds).                                                 |
| `-Rebuild`              | switch   |                            off | Force rebuild even if up-to-date.                                                     |
| `-Strict`               | switch   |                            off | Disable normalization; compare raw bytes.                                             |
| `-Pattern`              | string   |                        `*.txt` | Glob pattern for input files.                                                         |
| `-ShowInputPreview`     | switch   |                            off | Show input content when a test fails (or expected is missing).                        |
| `-MaxPreviewBytes`      | int      |                         `4096` | Max bytes to show for stdout/expected preview.                                        |
| `-MaxPreviewLines`      | int      |                           `60` | Max lines to show for stdout/expected preview.                                        |
| `-MaxLinePreviewChars`  | int      |                          `160` | Max characters per diff line preview window.                                          |
| `-MaxInputPreviewBytes` | int      |                         `1024` | Max bytes to show in input preview.                                                   |

### Examples

* Rebuild and compile with multiple sources:

  ```powershell
  powershell -File .\run_tests.ps1 -Rebuild -Sources main.cpp,utils.cpp
  ```
* Increase timeout to 10 seconds:

  ```powershell
  powershell -File .\run_tests.ps1 -TimeoutMs 10000
  ```
* Use different input pattern:

  ```powershell
  powershell -File .\run_tests.ps1 -Pattern "*.in"
  ```
* Show input preview on failures:

  ```powershell
  powershell -File .\run_tests.ps1 -ShowInputPreview
  ```

---

## 🧰 Manual Build/Run (PowerShell)

If you ever need to compile outside the script:

```powershell
# Make sure to use the call operator & for quoted paths in PowerShell
& "C:\msys64\ucrt64\bin\g++.exe" -std=c++17 -O2 -g -Wall -Wextra ".\main.cpp" -o ".\main.exe"
.\main.exe
```

> Or inject MSYS2 UCRT64 into PATH for this session:

```powershell
$env:PATH = "C:\msys64\ucrt64\bin;$env:PATH"
g++ -std=c++17 -O2 -g -Wall -Wextra .\main.cpp -o .\main.exe
```

---

## 🧩 Example `main.cpp`

```cpp
#include <bits/stdc++.h>
using namespace std;

int main() {
    ios::sync_with_stdio(false);
    cin.tie(nullptr);

    // Example: sum two integers
    long long a, b;
    if (!(cin >> a >> b)) return 0;
    cout << (a + b) << "\n";
    return 0;
}
```

**Example tests**

```
input/sum1.txt     -> "1 2\n"
output/sum1.txt    -> "3\n"

input/sum2.txt     -> "40 2\n"
output/sum2.txt    -> "42\n"
```

Run:

```powershell
powershell -File .\run_tests.ps1
```

---

## 🖥️ VS Code Integration

These files live in `.vscode/`. (They’re already prepared cleanly with MSYS2 UCRT64 paths.)

### `.vscode/tasks.json`

* **Build (main.exe)** – compiles `main.cpp`.
* **Run (integrated)** – runs `main.exe` in the terminal.
* **Test (compare)** – runs the PowerShell test runner.

```json
{
  "version": "2.0.0",
  "tasks": [
    {
      "label": "Build (main.exe)",
      "type": "shell",
      "command": "C:\\msys64\\ucrt64\\bin\\g++.exe",
      "args": [
        "-std=c++17",
        "-O2",
        "-g",
        "main.cpp",
        "-o",
        "main.exe"
      ],
      "options": { "cwd": "${workspaceFolder}" },
      "group": { "kind": "build", "isDefault": true },
      "problemMatcher": "$gcc"
    },
    {
      "label": "Run (integrated)",
      "type": "shell",
      "command": "powershell.exe",
      "args": [
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-Command",
        "& { if (Test-Path .\\main.exe) { $env:PATH = 'C:\\msys64\\ucrt64\\bin;' + $env:PATH; .\\main.exe } else { Write-Error 'main.exe not found. Run the Build task first.' } }"
      ],
      "options": { "cwd": "${workspaceFolder}" },
      "group": "test"
    },
    {
      "label": "Test (compare)",
      "type": "shell",
      "command": "powershell.exe",
      "args": [
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        "${workspaceFolder}\\run_tests.ps1"
      ],
      "options": { "cwd": "${workspaceFolder}" },
      "group": "test",
      "dependsOn": "Build (main.exe)"
    },
    {
      "label": "Clean (main.exe)",
      "type": "shell",
      "command": "powershell.exe",
      "args": [
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-Command",
        "& { if (Test-Path .\\main.exe) { Remove-Item .\\main.exe -Force } }"
      ],
      "options": { "cwd": "${workspaceFolder}" },
      "group": "build",
      "problemMatcher": []
    }
  ]
}
```

### `.vscode/launch.json`

* **Launch (gdb, integrated)** – debug `main.exe` with MSYS2 GDB.
* **Attach to Process (gdb)** – attach to a running process.

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Launch (gdb, integrated)",
      "type": "cppdbg",
      "request": "launch",
      "program": "${workspaceFolder}\\main.exe",
      "args": [],
      "cwd": "${workspaceFolder}",
      "environment": [
        { "name": "PATH", "value": "C:\\msys64\\ucrt64\\bin;${env:PATH}" }
      ],
      "externalConsole": false,
      "MIMode": "gdb",
      "miDebuggerPath": "C:\\msys64\\ucrt64\\bin\\gdb.exe",
      "preLaunchTask": "Build (main.exe)",
      "setupCommands": [
        {
          "text": "-enable-pretty-printing",
          "description": "Enable GDB pretty printing",
          "ignoreFailures": true
        }
      ]
    },
    {
      "name": "Attach to Process (gdb)",
      "type": "cppdbg",
      "request": "attach",
      "program": "${workspaceFolder}\\main.exe",
      "processId": "${command:pickProcess}",
      "MIMode": "gdb",
      "miDebuggerPath": "C:\\msys64\\ucrt64\\bin\\gdb.exe",
      "setupCommands": [
        {
          "text": "-enable-pretty-printing",
          "description": "Enable GDB pretty printing",
          "ignoreFailures": true
        }
      ]
    }
  ]
}
```

### `.vscode/c_cpp_properties.json`

```json
{
  "version": 4,
  "configurations": [
    {
      "name": "MSYS2 UCRT64 (gcc)",
      "includePath": ["${workspaceFolder}/**"],
      "defines": [],
      "compilerPath": "C:\\msys64\\ucrt64\\bin\\g++.exe",
      "cStandard": "c11",
      "cppStandard": "c++17",
      "intelliSenseMode": "gcc-x64",
      "browse": { "path": ["${workspaceFolder}"], "limitSymbolsToIncludedHeaders": true }
    }
  ]
}
```

### `.vscode/settings.json`

```json
{
  "C_Cpp.default.compilerPath": "C:\\msys64\\ucrt64\\bin\\g++.exe",
  "C_Cpp.default.intelliSenseMode": "gcc-x64",
  "C_Cpp.default.cppStandard": "c++17",
  "terminal.integrated.profiles.windows": {
    "MSYS2 UCRT64": {
      "path": "C:\\msys64\\usr\\bin\\bash.exe",
      "args": ["-li"],
      "env": { "MSYSTEM": "UCRT64" },
      "icon": "terminal-bash"
    }
  },
  "terminal.integrated.defaultProfile.windows": "MSYS2 UCRT64",
  "files.eol": "\n",
  "files.encoding": "utf8",
  "editor.tabSize": 2,
  "editor.rulers": [100]
}
```

---

## 🐞 Troubleshooting

### PowerShell says: `Token '-std' unexpected`

You forgot the call operator `&` before a quoted path. Use:

```powershell
& "C:\msys64\ucrt64\bin\g++.exe" -std=c++17 ...
```

### Parse errors or “Unexpected token” in PowerShell scripts

Usually caused by **smart quotes** (“ ”), **em dashes** (—), or invisible Unicode.
Fix:

* Replace curly quotes with plain `"` or `'`.
* Replace em dashes with `-`.
* Save the file as **UTF-8** (without BOM) or **ASCII** in VS Code.

### Build failed but no error shown

Make sure your `run_tests.ps1` includes build-log capture (we shipped a version that prints the **compiler output** on failure). If needed, compile manually:

```powershell
& "C:\msys64\ucrt64\bin\g++.exe" -std=c++17 -O2 -g -Wall -Wextra .\*.cpp -o ".\main.exe"
```

### `undefined reference` during link

You likely forgot to include an extra `.cpp`. Pass them via `-Sources` or compile all `*.cpp`.

### CRLF vs LF differences

Use default **RELAXED** mode. For byte-exact checks, pass `-Strict`.

---

## 🧭 Example Workflow

1. Edit `main.cpp`.
2. Add `input/example.txt` and `output/example.txt` (matching names).
3. Run:

   ```powershell
   powershell -File .\run_tests.ps1
   ```
4. If a test fails, the runner shows the **first mismatch** with a colored caret and (optionally) a small input preview.

---

## 📝 Tips

* Add more tests freely — the runner picks up everything matching `-Pattern`.
* Want always to compile all `.cpp`? Omit `-Sources`; the runner will auto-discover root `*.cpp`.
* For large outputs, previews are automatically suppressed with a helpful note (configurable limits).

---

**Happy coding!**
