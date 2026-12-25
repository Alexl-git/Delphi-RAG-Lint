# Installer test checklist (clean VM, no RAD Studio) -- setup 2.6 and later

Run on a Windows x64 VM that has never had drag-lint or RAD Studio on it. Take a
snapshot first and revert to it before each pass, so every pass starts clean
(except where a pass says it continues another). Each step says what to look for;
anything else is a finding. The default setup uses installed layout v2: the index
manifest is `%APPDATA%\drag-lint\drag-lint.json`, not a file beside the engine.

All commands are for PowerShell on the VM. Copy `drag-lint-setup-<version>.exe`
to `C:\setup\` and write its version number where `<version>` stands.

## 0. Before installing: record the starting state, make a sample project

```
reg export HKCU\Software C:\setup\before-hkcu.reg /y
[void][IO.Directory]::CreateDirectory('C:\sample')
[IO.File]::WriteAllText('C:\sample\App.dpr', "program App;`r`n{`$APPTYPE CONSOLE}`r`nuses`r`n  Unit1 in 'Unit1.pas';`r`nbegin`r`n  Writeln(Four);`r`nend.`r`n")
[IO.File]::WriteAllText('C:\sample\Unit1.pas', "unit Unit1;`r`ninterface`r`nfunction Twice(pValue: Integer): Integer;`r`nfunction Four: Integer;`r`nimplementation`r`nfunction Twice(pValue: Integer): Integer;`r`nbegin`r`n  Result := pValue * 2;`r`nend;`r`nfunction Four: Integer;`r`nbegin`r`n  Result := Twice(2);`r`nend;`r`nend.`r`n")
[IO.File]::WriteAllText('C:\sample\App.dproj', "<Project xmlns=`"http://schemas.microsoft.com/developer/msbuild/2003`">`r`n<PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup>`r`n<ItemGroup><DCCReference Include=`"Unit1.pas`"/></ItemGroup>`r`n</Project>`r`n")
```

## Pass A -- "Just for me", everything ticked (default)

1. Double-click `C:\setup\drag-lint-setup-<version>.exe`. In the install-mode box
   choose **Install for me only**. No admin prompt appears.
2. Accept the licence, keep the proposed folder, **Next**.
3. **Select Components** page: **Full installation**. These four lines are greyed
   out and not ticked: **IDE plugin for RAD Studio 13 (32-bit IDE) -- RAD Studio 13
   not found**, the 64-bit one (**-- 64-bit IDE not found**), and the two **YADF
   IDE plugin** lines the same way. These are ticked: **drag-lint engine, rules and
   tools** (fixed), **ConvRulesEditor**, **DL Console**, **drag-lint-graph**,
   **Graphviz dot**, **YADF formatter**.
4. **Additional Tasks** page: **Register draglint:// links** is ticked, **Register
   drag-lint as an MCP server** is not. Leave both as they are.
5. **Install**. On the last page leave **Open YADFSetup** unticked, **Finish**.
   No PowerShell 7 page appeared at any point.
6. Check the files:

   ```
   $app = "$env:LOCALAPPDATA\Programs\drag-lint"
   'bin\drag-lint.exe','bin\drag-lint-config.exe','bin\dl-project-setup.exe','bin\drag-lint-switch.exe','bin\drag-lint-open.exe','bin\drag-lint-view.exe','bin\WebView2Loader.dll','bin\sqlite3.dll','bin\tree-sitter.dll','bin\tree-sitter-delphi13.dll','bin\tree-sitter-dfm.dll','bin\vcruntime140.dll','bin\casts.castlib','bin\convrules\sample.rules','bin\convrules\BDE-to-FireDAC.rules','bin\convrules\vendor\README.md','bin\help\dl\index.json','bin\rules','bin\modules\x86','bin\ConvRulesEditor.exe','bin\dl-console.exe','bin\console-commands.json','bin\dl-field-repo.exe','bin\dl-field-repo-std.exe','bin\drag_lint_graph.exe','bin\graphviz\bin\dot.exe','yadf\YADF.exe','yadf\YADFSetup.exe','licenses','docs\Wiki-Blocks-Authoring.md','report-pairs.example.json' | Where-Object { -not (Test-Path "$app\$_") }
   Get-ChildItem $app -Recurse -Include *.bpl,*.ps1,dl-data-fake* | ForEach-Object FullName
   Test-Path "$app\bin\x64"; Test-Path "$app\bin\drag-lint.json"
   ```

   Expected: the first two commands print nothing; then `False` and `False`.
7. Check the manifest and the environment:

   ```
   Get-Content "$env:APPDATA\drag-lint\drag-lint.json"
   Get-ItemProperty HKCU:\Environment | Select-Object DRAGLINT_LAYOUT
   ```

   Expected: `"sections":[]` and an `outDir` of `%LOCALAPPDATA%\\drag-lint\\library`;
   `DRAGLINT_LAYOUT` is empty.
8. The engine runs with nothing from a build machine:

   ```
   cd "$app\bin"
   .\drag-lint.exe --version
   .\drag-lint.exe manifest where
   .\drag-lint.exe rules --json | Select-Object -First 1
   .\drag-lint.exe resolve-dbs --platform Win64; $LASTEXITCODE
   ```

   Expected: `<version>`; layout v2, origin appdata, exists yes; a JSON line;
   exit code `0` and no WARNING. No line starts with `drag-lint: note: retired rule`.
9. Index, lint and ask about the sample:

   ```
   .\drag-lint.exe register-project C:\sample\App.dproj --apply
   .\drag-lint.exe index --all --only App
   .\drag-lint.exe lint-all --project C:\sample\App.dproj
   .\drag-lint.exe ask who-calls --target Unit1.Twice --project C:\sample\App.dproj --plain
   .\drag-lint.exe ask --help
   ```

   Expected: each ends without an error; `lint-all` may say that no platform
   library is there; `who-calls` names `Unit1.Four`; `ask --help` lists the questions.
10. Charts: `.\drag-lint.exe ask who-calls --target Unit1.Twice --project C:\sample\App.dproj --open`.
    A page or picture opens and shows a drawing (Graphviz found beside the engine).
11. **Start** menu > **drag-lint** > **DL Console**: the window opens, **Run** is
    enabled, the command list shows the verbs in groups, a flag with help text has a
    **?** button. Then start these from `$app\bin` and `$app\yadf`:
    `drag-lint-config.exe`, `ConvRulesEditor.exe`, `drag_lint_graph.exe`,
    `YADF.exe --help`, `YADFSetup.exe`. Each starts without a "missing DLL" or
    "package not found" box.
12. Registry:

    ```
    reg query HKCU\Software\YADF /v ExePath
    reg query HKCU\Software\drag-lint /s
    reg query HKCU\Software\Classes\draglint /s
    Test-Path HKCU:\Software\Embarcadero
    ```

    Expected: `ExePath` points at `...\drag-lint\yadf\YADF.exe`; under
    `Software\drag-lint` there is `Installer` (`ProtocolRegisteredBy`,
    `YadfExePath`); `draglint` is registered; `False`.
13. `.\drag-lint.exe protocol status; $LASTEXITCODE` prints exit code `0`.
    `Start-Process 'draglint://open?file=C%3A%5Ctmp%5Cx.pas&line=1'` runs the
    handler (with no IDE it reports that nothing is listening; that is fine).

### Uninstall pass A

14. Close every drag-lint window. **Settings > Apps > Installed apps > drag-lint
    <version> > ... > Uninstall**.
15. Check:

    ```
    Test-Path "$env:LOCALAPPDATA\Programs\drag-lint"
    Test-Path "$env:APPDATA\drag-lint\drag-lint.json"
    Test-Path C:\sample\_D-RAG\App.sqlite
    reg export HKCU\Software C:\setup\after-hkcu.reg /y
    fc.exe C:\setup\before-hkcu.reg C:\setup\after-hkcu.reg > C:\setup\reg-diff.txt
    ```

    Expected: `False`, `True` (your manifest is kept), `True` (indexes are kept).
    In `reg-diff.txt` there is no `drag-lint`, `YADF`, `draglint` or `Embarcadero`
    key; only Windows' own changes. The Start menu group **drag-lint** is gone.
    If the first line is `True`, list what is left in the folder.

## Pass A2 -- selection types and foreign parts (revert the snapshot, repeat step 0)

- [ ] On this VM (no RAD Studio) the components page preselects **No RAD Studio 13**, and no IDE plugin is ticked.
- [ ] *Full installation* and *Custom* are offered; choosing Full leaves the plugin lines disabled.
- [ ] With the WebView2 Runtime present its line reads "already installed" and cannot be ticked.
- [ ] The ready page lists the optional parts not found (Firebird client, BDE, Git) with their pages.
- [ ] Without VS Code: one message naming `vscode\drag-lint.vsix`; the file is there.
- [ ] With VS Code installed first: `code --list-extensions` shows `drag-lint.drag-lint`; open a `.pas`
      file in VS Code and the drag-lint language server starts from the installed engine
      (`%LOCALAPPDATA%\drag-lint\installed-engine` names `<install>\bin\drag-lint.exe`).
- [ ] After uninstall the extension and `installed-engine` are gone.
- [ ] If a VM without the WebView2 Runtime can be had: tick it, watch it install, open a chart.

## Pass B -- "All users" (revert the snapshot, repeat step 0)

1. Run setup, choose **Install for all users**; Windows asks for admin rights.
2. It installs under `C:\Program Files\drag-lint`; in steps 6 to 13 of pass A use
   `$app = "$env:ProgramFiles\drag-lint"`.
3. Sign in as a **standard user** (second account). Run steps 8 and 9 of pass A.
   Indexing works without write access to `C:\Program Files\drag-lint`.
4. Note which user got the starter manifest: `Test-Path "$env:APPDATA\drag-lint\drag-lint.json"`
   for the installing admin and for the standard user (before and after step 3).
   Setup writes it for the admin account only; `register-project --apply` creates
   the other user's file.
5. Uninstall as in pass A steps 14 and 15.

## Pass C -- silent install (revert, repeat step 0)

1. ```
   Start-Process C:\setup\drag-lint-setup-<version>.exe -Wait -ArgumentList '/CURRENTUSER /VERYSILENT /SUPPRESSMSGBOXES /LOG=C:\setup\setup.log'
   ```
2. Run steps 6, 7, 8 and 12 of pass A. Same results, nothing under
   `HKCU\Software\Embarcadero`.
3. Uninstall silently, then step 15 of pass A:

   ```
   Start-Process "$env:LOCALAPPDATA\Programs\drag-lint\unins000.exe" -Wait -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES'
   ```

## Pass D -- update over a running install (revert, repeat step 0)

1. Install as in pass A. If you have the previous release's setup, install that one
   instead. Run step 9 of pass A.
2. Put two files into the rules folder that stand for leftovers, and one of your own:

   ```
   $app = "$env:LOCALAPPDATA\Programs\drag-lint"
   [IO.File]::WriteAllText("$app\bin\rules\type-alias-not-distinct.json", '{}')
   [IO.File]::WriteAllText("$app\bin\rules\type-alias-not-distinct.scm", '')
   [IO.File]::WriteAllText("$app\bin\rules\fresh-instance-as-argument.json", '{}')
   [IO.File]::WriteAllText("$app\bin\rules\fresh-instance-as-argument.scm", '')
   [IO.File]::WriteAllText("$app\bin\rules\my-own-note.txt", 'mine')
   $manifest = Get-FileHash "$env:APPDATA\drag-lint\drag-lint.json"
   ```

3. A running engine from the install. Open a second PowerShell window and leave it running:

   ```
   & "$env:LOCALAPPDATA\Programs\drag-lint\bin\drag-lint.exe" index --project C:\sample\App.dproj --db C:\sample\watch-installed.sqlite --watch
   ```

4. A running engine from another folder. In a third window:

   ```
   Copy-Item "$env:LOCALAPPDATA\Programs\drag-lint\bin" C:\enginecopy -Recurse
   & C:\enginecopy\drag-lint.exe index --project C:\sample\App.dproj --db C:\sample\watch-copy.sqlite --watch
   ```

5. In the first window `& "$app\bin\drag-lint.exe" stop-now --dry-run` lists both.
6. Run the new setup over the install with a log:

   ```
   Start-Process C:\setup\drag-lint-setup-<version>.exe -Wait -ArgumentList '/LOG=C:\setup\update.log'
   ```

   Expected: no "files in use" page. The **second** window's watch ends by itself;
   the **third** window's watch keeps running.
7. `Select-String -Path C:\setup\update.log -Pattern 'stop-now|engine hold'` shows
   `stop-now ended with exit code 0` and `engine hold ended, exit code 0`.
8. Check:

   ```
   Get-ChildItem "$app\bin\rules\*" -Include type-alias-not-distinct.*,fresh-instance-as-argument.*
   Test-Path "$app\bin\rules\my-own-note.txt"
   (Get-FileHash "$env:APPDATA\drag-lint\drag-lint.json").Hash -eq $manifest.Hash
   & "$app\bin\drag-lint.exe" --version
   & "$app\bin\drag-lint.exe" ide-release --status
   ```

   Expected: the first prints nothing (`[InstallDelete]` removed all four); `True`;
   `True`; the new version; no hold (setup ended its own).
9. **Settings > Apps** shows drag-lint once.
10. Stop the copy: `& "$app\bin\drag-lint.exe" stop-now`. The third window ends.
11. **Cancelled setup ends its hold.** Start setup again, go to the **Ready to
    Install** page, press **Cancel**, confirm. `& "$app\bin\drag-lint.exe"
    ide-release --status` shows no hold.
12. **Uninstall refuses while a program runs that cannot be stopped.** Open
    `$app\bin\dl-console.exe` and leave it open, then uninstall (Settings > Apps).
    Expected: a box naming `dl-console.exe (pid n)` and saying nothing was removed;
    `Test-Path "$app\bin\drag-lint.exe"` is `True`; `ide-release --status` shows no hold.
13. Close the console. Start the watch of step 3 again and uninstall **silently**
    while it runs:

    ```
    Start-Process "$app\unins000.exe" -Wait -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /LOG=C:\setup\uninstall.log'
    Test-Path $app
    ```

    Expected: the watch window ends; `False`; the log has
    `stop-now ended with exit code 0`. `%LOCALAPPDATA%\drag-lint\engine-hold.d`
    holds no `drag-lint-setup` file.

## Section L -- installed layout v2, upgrade and way back

The click-level page of 2.1 is `C:\TEMP\DL-2.1-VM-LAYOUT.html`. Fresh v2 installs
are passes A and B above. Revert the snapshot before L4.

L4. **Upgrade from a flat v1 install** (needs a setup built with
    `Build-Installer.ps1 -LayoutV1`: install it, register a project, index it, then
    run the default setup over it): `bin\drag-lint.json` is gone and
    `bin\drag-lint.json.migrated-<yyyy-mm-dd>` holds the old text byte for byte;
    `%APPDATA%\drag-lint\drag-lint.json` lists the same sections with absolute paths;
    `drag-lint index --all --dry-run --json` names the SAME database paths as before
    the upgrade; no starter file overwrote the migrated one.
L5. **Fatal log:** `drag-lint query --no-such-flag` writes
    `%LOCALAPPDATA%\drag-lint\logs\drag-lint-fatal.log`, nothing beside the exe.
L6. **Way back:** `setx DRAGLINT_LAYOUT v1`, new window: `manifest where` says v1 and
    reads beside the exe (no file there after L4: copy the `.migrated-` file back by
    hand to restore v1).
L7. **Uninstall** keeps `%APPDATA%\drag-lint` and `%LOCALAPPDATA%\drag-lint`; it never
    wrote `HKCU\Environment\DRAGLINT_LAYOUT`.
L7a. **Migrate note (zip upgrade, no setup):** with a flat `bin\drag-lint.json` and no
    roaming file, any verb prints one stderr line
    `drag-lint: note: installed layout v2 is the default since 2.1 ...`;
    `manifest where` shows `migrate: pending`; nothing moved. After
    `manifest migrate --apply` the note is gone.
L7b. **`--target-compiler 5`** on the migrated install:
    `drag-lint lint C:\sample\Unit1.pas --target-compiler 5` exits 0 or 1
    (findings), never 2, and reads the roaming manifest.
L8. **IDE plugin reads the same manifest** (needs RAD Studio 13, so on the dev box or
    a VM with the IDE). With `DRAGLINT_LAYOUT` unset and the default setup done, start
    the IDE fresh: *drag-lint > Diagnose* shows `Manifest (beside BPL)` =
    `%APPDATA%\drag-lint\drag-lint.json` and the library line resolves
    `library-Win64.sqlite` under `%LOCALAPPDATA%\drag-lint\library`; Find Usages in a
    registered project answers from its database; *Tools > Options > drag-lint >
    Linter* with no project open saves `max_return_cases` into the roaming file.
    `setx DRAGLINT_LAYOUT v1`, restart the IDE: Diagnose names the BPL-folder file.

## Not covered on this VM (needs RAD Studio 13)

On a machine with RAD Studio 13: plugin lines are enabled, `Known Packages` gets one
value per ticked plugin, the IDE loads both drag-lint and YADF plugins,
*drag-lint > Reports* calls `drag-lint ask`, setup refuses while `bds.exe` runs, and
uninstall removes only those values. If a developer build of the plugin is registered,
setup warns about the duplicate before installing; a `/VERYSILENT` install skips that
plugin and logs `plugin slot 0 skipped`.

## What to send back

`C:\setup\` (the logs, the two `.reg` exports, `reg-diff.txt`) and one line per step
that did something other than what it says here.
