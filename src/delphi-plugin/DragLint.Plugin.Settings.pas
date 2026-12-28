unit DragLint.Plugin.Settings;

interface

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Plugin.DbProbe.pas), declaration (DragLint.Plugin.DbResolver.pas), DRagLint.Plugin.DbProbe.PickProjectDb (DRagLint.Plugin.DbProbe.pas) (DragLint.Plugin.DbResolver.pas), DragLint.Plugin.DbResolver.PrimaryDbForProject (DragLint.Plugin.DbResolver.pas) (+34 more)</para>
  /// <para>Used in units: DRagLint.Plugin.DbProbe, DragLint.Plugin.DbResolver, DragLint.Plugin.Diagnose, DragLint.Plugin.Editor, DragLint.Plugin.EditViewNotifier, DragLint.Plugin.Help, DragLint.Plugin.HoverTracker, DragLint.Plugin.LiveDiagnostics, DragLint.Plugin.OptionsFrames, DragLint.Plugin.ProjectNotifier, DragLint.Plugin.SaveNotifier, DragLint.Plugin.Settings</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintSettings = record
    ExePath              : string ;
    DbPathTemplate       : string ;
    AutoIndex            : Boolean;
    AutoReindexOnSave    : Boolean;
    AutoDiagnosticsOnSave: Boolean; { v0.42: run syntax/lint diagnostics on save }
    AutoCompileOnSave    : Boolean; { v0.47: out-of-process compile-check on save (surfaces E2003 etc.) }
    AutoCompileBuffer    : Boolean; { v0.47: auto-compile the UNSAVED buffer on idle (ghost-check) -- compiler errors without saving }
    FanOutOnInterfaceEdit: Boolean; { PLAN-lint-tree P3: fan out to dependents when an INTERFACE edit settles. ON by default; set the registry value to 0 to stop it spawning anything, without a rebuild }
    AutoCompileOnStartup : Boolean; { v0.48: compile the project once when it opens, so compiler errors show immediately }
    AutoCompileOnSwitch  : Boolean; { v0.48: compile the current state when you switch to a .pas, even if unchanged }
    AutoJumpToDiagnostics: Boolean; { v0.48: after a compile updates the gutter, scroll the Structure tree to the Diagnostics section if it has any }
    EnableHover          : Boolean;
    EnableCompletion     : Boolean;
    GuardEditorStatusBar : Boolean; { 2.9: hold back a new window of the editor's status bar while it paints (EditorBarGuard) }
    EnableSignature      : Boolean;
    EnableDiagnostics    : Boolean;
    EnableInlineMarkers  : Boolean;
    ShowErrorsInline     : Boolean;
    ShowWarningsInline   : Boolean;
    ShowHintsInline      : Boolean;
    ShowInfoInline       : Boolean;
    ScanLibraries        : Boolean;
    EnableCodeLens       : Boolean;
    EnableWorkspaceMode  : Boolean;
    EnableHoverTooltip   : Boolean;
    { v0.40.3: explicit list of additional DB paths to include in every
      LSP/query invocation (in addition to project + auto-discovered DBs).
      Stored as '|'-delimited string in the registry; presented as a
      one-path-per-line edit in the Settings dialog. }
    IndexDbs        : TArray<string>;
    IncludeLibraryDb: Boolean       ; { default True - merge exe-relative drag-lint-library.sqlite }
    { v1.7: serve KAI's "local model" completion endpoint from inside the IDE.
      OFF BY DEFAULT AND OFF MEANS OFF: nothing binds, no port is opened, no
      thread starts. The owner asked for exactly that -- an unchecked box must
      not leave a listening socket behind.
      WHY IN-PROCESS. KAI drives llm-ls, which POSTs a fill-in-the-middle prompt
      and carries NO file path; llm-ls also truncates to the context window, so
      even the `unit X;` header is usually gone. A separate process therefore
      cannot know what it is completing IN. Hosting the endpoint here does,
      because the OTA answers it directly (TopView.Buffer.FileName + CursorPos). }
    EnableGhostText: Boolean; { default True since 2026-08-19 -- see LoadDefaults }
    GhostTextPort  : Integer; { default 8765; loopback only }
    /// <summary>Where help pages are opened from (spec 2026-10-23-ide-help-line
    /// 3.1): an http(s) root or a file:/// root holding the rendered help tree.</summary>
    /// <remarks>Stored normalised (DLNormaliseHelpRoot); an empty or missing
    /// registry value reads as DL_DEFAULT_HELP_ROOT, so an upgrade changes nothing.</remarks>
    HelpRoot       : string ;
    /// <summary>Symbol Search match position (1.70): 0 anywhere in order (default), 1 contains, 2 starts with.</summary>
    SymbolSearchMode: Integer;
  end; // record

/// <summary>Applies the 2026-08-19 EnableGhostText default to an installation
/// that already stored the old one, exactly once.</summary>
/// <remarks>
/// A CHANGED DEFAULT DOES NOT REACH AN EXISTING USER. DefaultSettings
/// was flipped to True on 2026-08-19, and nothing happened: LoadSettings reads
/// the registry over the top, and
/// HKCU\Software\drag-lint\DelphiPlugin\EnableGhostText was already 0 from
/// the era when the feature shipped off. So the port stayed unbound and KAI
/// kept raising `os error 10061` on every keystroke -- the exact symptom the
/// new default was chosen to end.
/// Once, and once only: a marker value records that the migration ran, so a
/// user who deliberately turns ghost text OFF afterwards keeps it off. Writing
/// the default unconditionally on each load would make the setting impossible
/// to change, which is a worse bug than the one being fixed.
/// Call from Register, BEFORE anything reads settings. Guarded -- a registry
/// failure leaves the stored value alone rather than raising into the
/// IDE's package load.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Wizard.Register (DragLint.Plugin.Wizard.pas)</para>
/// <para>Catches: Exception (empty)</para>
/// <para>Touches: registry</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure MigrateGhostTextDefault;
/// <summary>Deletes stored values of settings the plugin no longer has, so the
/// registry holds only what the Options pages show. Today: AutoDiscoverDbs
/// (retired in 1.70.1 -- sibling-folder index discovery was removed in 1.70, so
/// the check box did nothing).</summary>
/// <param name="pKeyPath">HKCU key to clean; empty (the default) means the
/// plugin's own settings key.</param>
/// <remarks>Idempotent: a value that is not there is skipped. Reversible by
/// construction: the value is deleted, not rewritten, so an older plugin that
/// still knows the setting reads its own default again. Call from Register
/// beside MigrateGhostTextDefault; a key that cannot be opened is left alone.
/// Registry errors are not caught here -- the caller guards the package load.</remarks>
procedure RetireObsoleteSettings(const pKeyPath: string = '');

/// <returns><!-- drag-lint:auto -->TDragLintSettings -- Observed: DefaultSettings.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AutoComplete.TAutoCompleter.OnTick (DragLint.Plugin.AutoComplete.pas), DragLint.Plugin.Cmd.FindUsagesScope.FindUsagesIn (DragLint.Plugin.Cmd.FindUsagesScope.pas), DragLint.Plugin.ConvertLaunch.HandOff (DragLint.Plugin.ConvertLaunch.pas), DragLint.Plugin.ConvertLaunch.InvokeOpenConversionEditor (DragLint.Plugin.ConvertLaunch.pas), DragLint.Plugin.DbResolver.PublishLibraryDefaults (DragLint.Plugin.DbResolver.pas) (+44 more)</para>
/// <para>Calls: DragLint.Plugin.HelpIndex.DLNormaliseHelpRoot, DragLint.Plugin.Settings.DefaultSettings, ExcludeTrailingPathDelimiter, ExtractFilePath, FileExists, GetModuleName, SameText</para>
/// <para>Complexity: 41 (cyclomatic, outer body), 122 lines (full implementation)</para>
/// <para>Touches: registry</para>
/// <seealso cref="DragLint.Plugin.HelpIndex.DLNormaliseHelpRoot"/>
/// <seealso cref="DragLint.Plugin.Settings.DefaultSettings"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadSettings: TDragLintSettings;
/// <param name="ASettings"><!-- drag-lint:auto type -->const TDragLintSettings</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Diagnose.ApplyDiagFix (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.OptionsFrames.TDLPageFrame.Save (DragLint.Plugin.OptionsFrames.pas)</para>
/// <para>Calls: DragLint.Plugin.HelpIndex.DLNormaliseHelpRoot</para>
/// <para>Touches: registry</para>
/// <seealso cref="DragLint.Plugin.HelpIndex.DLNormaliseHelpRoot"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SaveSettings(const ASettings: TDragLintSettings);
/// <returns><!-- drag-lint:auto type -->TDragLintSettings</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Diagnose.DescribeDiagFix (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Settings.LoadSettings (DragLint.Plugin.Settings.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DefaultSettings: TDragLintSettings                      ;
/// <param name="ATemplate"><!-- drag-lint:auto type -->const string</param>
/// <param name="AProjDir"><!-- drag-lint:auto type -->const string</param>
/// <param name="AProjName"><!-- drag-lint:auto type -->const string = ''</param>
/// <returns><!-- drag-lint:auto type -->string</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Plugin.DbProbe.PickProjectDb (DRagLint.Plugin.DbProbe.pas) (DragLint.Plugin.DbResolver.pas), DragLint.Plugin.DbResolver.FindAncestorDb (DragLint.Plugin.DbResolver.pas), DragLint.Plugin.DbResolver.PrimaryDbForProject (DragLint.Plugin.DbResolver.pas), DragLint.Plugin.EditViewNotifier.TDragLintEditServicesNotifier.EditorViewActivated (DragLint.Plugin.EditViewNotifier.pas) (+1 more)</para>
/// <para>Calls: ExcludeTrailingPathDelimiter, StringReplace</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveDbPath(const ATemplate, AProjDir: string; const AProjName: string = ''): string;

/// <summary>The registry key below HKEY_CURRENT_USER that holds everything the plugin stores.</summary>
/// <returns>The key without a delimiter at the end; a build of the tests has a key of its own.</returns>
/// <remarks>Whatever a unit of the plugin keeps between two starts goes into this key or a subkey of it.</remarks>
function PluginSettingsKey: string;

implementation

uses
  System.SysUtils
  , System.Win.Registry
  , Winapi.Windows
  , DRagLint.Core.Model
  , DragLint.Plugin.HelpIndex // dl:unit DragLint.Plugin.HelpIndex accepted -- HelpRoot's default and its normaliser live with the URL rules they serve
  ;

const
  /// <summary>HKCU key every setting in this unit is read from and written to.</summary>
  /// <remarks>DRAGLINT_TEST_REGROOT redirects it to a throwaway sibling key. The
  /// compiled test fixtures (T29, T34, T54, ...) round-trip SaveSettings and end
  /// with SaveSettings(DefaultSettings); built without the define they overwrite
  /// the owner's live IDE plugin configuration. The plugin BPL never defines it.</remarks>
  {$IFDEF DRAGLINT_TEST_REGROOT}
  REG_KEY = 'Software\drag-lint\DelphiPlugin.Test';
  {$ELSE}
  REG_KEY = 'Software\drag-lint\DelphiPlugin';
  {$ENDIF}

function PluginSettingsKey: string;
begin
  Result:= REG_KEY;
end;

function DefaultSettings: TDragLintSettings;
begin
  Result.ExePath              := 'drag-lint.exe';
  { v(project-drag-lint-home): the index now lives in the project's own hidden
    _D-RAG folder beside its .dproj -- '<projname>' resolves to the project
    file's base name (see ResolveDbPath below). The old flat
    '<projdir>\drag-lint.sqlite' is still probed as a fallback (DbProbe.pas,
    DbResolver.FindAncestorDb) so an IDE whose registry still holds the
    pre-relocation template keeps finding an index. }
  Result.DbPathTemplate       := '<projdir>\' + DRAG_HOME_DIR + '\<projname>.sqlite';
  Result.AutoIndex            := True;
  Result.AutoReindexOnSave    := True;
  Result.AutoDiagnosticsOnSave:= True;
  Result.AutoCompileOnSave    := True;
  Result.AutoCompileBuffer    := True;
  Result.FanOutOnInterfaceEdit:= True;
  Result.AutoCompileOnStartup := True;
  Result.AutoCompileOnSwitch  := True;
  Result.AutoJumpToDiagnostics:= True;
  Result.EnableHover          := True;
  Result.EnableCompletion     := True;
  Result.GuardEditorStatusBar := True;
  Result.EnableSignature      := True;
  Result.EnableDiagnostics    := True;
  Result.EnableInlineMarkers  := True;
  Result.ShowErrorsInline     := True;
  Result.ShowWarningsInline   := True;
  Result.ShowHintsInline      := True;
  { OWNER RULING 2026-08-26: info markers ON by default. "Users will unclick
    it in the settings if they don't like too many messages. We also have an
    individual rule unclick, so users can adjust it atomically, but we'd rather
    fight false positives to make it more useful than annoying noise."
    A finding worth emitting is worth showing; hiding a whole severity was
    treating noise as a display problem rather than as a rule problem. }
  Result.ShowInfoInline       := True;
  Result.ScanLibraries        := False;
  Result.EnableCodeLens       := True;
  Result.EnableWorkspaceMode  := True;
  Result.EnableHoverTooltip   := True;
  SetLength(Result.IndexDbs, 0);
  Result.IncludeLibraryDb:= True;
  { ON by default since 2026-08-19, at the owner's request, and the reasoning
    that put it off is worth keeping visible: it opens a listening socket, and a
    feature that starts listening because you installed an update is not one the
    user chose.

    What changed is that NOT listening is not neutral here. KAI is already
    configured to POST to this port, so with nothing bound the IDE raises
      -32603 ... error trying to connect ... (os error 10061)
    on every keystroke it tries to complete. Binding the port and answering an
    EMPTY completion is the quieter and more honest of the two: an empty
    completion is a correct answer, where a plausible invented one could not be
    told from a real suggestion. Loopback only, and Stop() runs on unload. }
  Result.EnableGhostText := True;
  Result.GhostTextPort   := 8765;
  Result.HelpRoot        := DL_DEFAULT_HELP_ROOT;
  Result.SymbolSearchMode:= 0;
end; // function

function LoadSettings: TDragLintSettings;
var
  Reg: TRegistry;
begin
  Result:= DefaultSettings;
  Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(REG_KEY) then
    try
      { An EMPTY stored value is no choice: the default (resolved below) applies. }
      if Reg.ValueExists('ExePath') and (Trim(Reg.ReadString('ExePath')) <> '') then Result.ExePath:= Reg.ReadString('ExePath');
      { A BARE EXE NAME IS A LANDMINE, not a convenience. This machine sets
        NoDefaultCurrentDirectoryInExePath, so a bare 'drag-lint.exe' resolves
        off PATH -- which once meant a frozen two-month-old Win32 build
        answering, and reporting 33,626 findings against a real 14,764. The
        diagnose screen flags it ("BARE NAME -- manifest lookups beside the
        engine cannot resolve"); resolving it here fixes every consumer at
        once instead of each spawn site guessing.

        Resolution mirrors EnsureLspClient: the Win64 exe in the sibling
        dll-win64\ folder, else one beside the BPL. If neither exists the bare
        name survives untouched -- a wrong absolute path would be worse than
        the status quo. }
      if (Result.ExePath <> '') and (ExtractFilePath(Result.ExePath) = '') then
      begin
        var BplDir  : string:= ExtractFilePath(GetModuleName(HInstance));
        { THE TRAILING BACKSLASH IS LOAD-BEARING. Without it the probe below
          tests ...\third_party\dll-win64drag-lint.exe, a path that cannot
          exist, so the Win64 branch never runs and a bare name silently
          resolves to whatever sits beside the BPL. That is how the IDE menu
          came to spawn a 2026-06-10 0.41.0-alpha engine on 2026-08-26: it
          rejected --platform, a flag the CLI has accepted for months.
          EnsureLspClient bakes the separator into its own literal
          (dll-win64\); this line has to append it explicitly. }
        var Win64Dir: string:= ExtractFilePath(ExcludeTrailingPathDelimiter(BplDir)) + 'dll-win64\';
        if FileExists(Win64Dir + Result.ExePath) then Result.ExePath:= Win64Dir + Result.ExePath;
        { THE BPL-DIRECTORY FALLBACK IS DELIBERATELY GONE (2026-08-26). It read
          <bpl-dir>\drag-lint.exe -- 32-bit territory, beside a 32-bit BPL --
          and ExeResolver dropped its own 32-bit step for exactly this reason: a
          fallback that ANSWERS WRONGLY is worse than one that fails, because
          nothing distinguishes a stale engine's reply from a current one until
          it happens to reject a flag. It did, on 2026-08-26.

          If dll-win64 holds no engine the bare name now survives untouched and
          ExeResolver says so loudly, which is the designed failure. }
      end;
      if Reg.ValueExists('DbPathTemplate') then
      begin
        Result.DbPathTemplate:= Reg.ReadString('DbPathTemplate');
        { v0.40.5: migrate the obsolete dot-prefixed default to the new one.
          Previous default '<projdir>\.drag-lint.sqlite' assumed a hidden-file
          convention that turned out to be inconvenient on Windows + never
          actually shipped that way in any user's environment. The new
          default has no dot. Existing registry values get silently rewritten. }
        if SameText(Result.DbPathTemplate, '<projdir>\.drag-lint.sqlite') then Result.DbPathTemplate:= '<projdir>\drag-lint.sqlite';
        { v(2026-08-24): AND ON to the CURRENT default. The migration above
          stopped at the flat '<projdir>\drag-lint.sqlite', which the _D-RAG
          relocation then made obsolete in turn -- so a registry written before
          that relocation was migrated from one dead template to another and
          left there. The plugin's own diagnose screen reports it as
          "pre-_D-RAG template: has no <projname>, so it cannot name a
          per-project index", which is where the owner found it on 2026-08-24.

          Migrating rather than merely warning is the point: a saved value
          SHADOWS a changed default, so shipping a better default fixes nobody
          who already has a registry key. Only the two known dead templates are
          rewritten -- a deliberately customised template is never touched. }
        if SameText(Result.DbPathTemplate, '<projdir>\drag-lint.sqlite') then
          Result.DbPathTemplate:= '<projdir>' + DRAG_HOME_DIR + '\<projname>.sqlite';
      end;
      if Reg.ValueExists('AutoIndex'            ) then Result.AutoIndex            := Reg.ReadInteger('AutoIndex'            ) <> 0;
      if Reg.ValueExists('AutoReindexOnSave'    ) then Result.AutoReindexOnSave    := Reg.ReadInteger('AutoReindexOnSave'    ) <> 0;
      if Reg.ValueExists('AutoDiagnosticsOnSave') then Result.AutoDiagnosticsOnSave:= Reg.ReadInteger('AutoDiagnosticsOnSave') <> 0;
      if Reg.ValueExists('AutoCompileOnSave'    ) then Result.AutoCompileOnSave    := Reg.ReadInteger('AutoCompileOnSave'    ) <> 0;
      if Reg.ValueExists('AutoCompileBuffer'    ) then Result.AutoCompileBuffer    := Reg.ReadInteger('AutoCompileBuffer'    ) <> 0;
      if Reg.ValueExists('FanOutOnInterfaceEdit') then Result.FanOutOnInterfaceEdit:= Reg.ReadInteger('FanOutOnInterfaceEdit') <> 0;
      if Reg.ValueExists('AutoCompileOnStartup' ) then Result.AutoCompileOnStartup := Reg.ReadInteger('AutoCompileOnStartup' ) <> 0;
      if Reg.ValueExists('AutoCompileOnSwitch'  ) then Result.AutoCompileOnSwitch  := Reg.ReadInteger('AutoCompileOnSwitch'  ) <> 0;
      if Reg.ValueExists('AutoJumpToDiagnostics') then Result.AutoJumpToDiagnostics:= Reg.ReadInteger('AutoJumpToDiagnostics') <> 0;
      if Reg.ValueExists('EnableHover'          ) then Result.EnableHover          := Reg.ReadInteger('EnableHover'          ) <> 0;
      if Reg.ValueExists('EnableCompletion'     ) then Result.EnableCompletion     := Reg.ReadInteger('EnableCompletion'     ) <> 0;
      if Reg.ValueExists('GuardEditorStatusBar' ) then Result.GuardEditorStatusBar := Reg.ReadInteger('GuardEditorStatusBar' ) <> 0;
      if Reg.ValueExists('EnableSignature'      ) then Result.EnableSignature      := Reg.ReadInteger('EnableSignature'      ) <> 0;
      if Reg.ValueExists('EnableDiagnostics'    ) then Result.EnableDiagnostics    := Reg.ReadInteger('EnableDiagnostics'    ) <> 0;
      if Reg.ValueExists('EnableInlineMarkers'  ) then Result.EnableInlineMarkers  := Reg.ReadInteger('EnableInlineMarkers'  ) <> 0;
      if Reg.ValueExists('ShowErrorsInline'     ) then Result.ShowErrorsInline     := Reg.ReadInteger('ShowErrorsInline'     ) <> 0;
      if Reg.ValueExists('ShowWarningsInline'   ) then Result.ShowWarningsInline   := Reg.ReadInteger('ShowWarningsInline'   ) <> 0;
      if Reg.ValueExists('ShowHintsInline'      ) then Result.ShowHintsInline      := Reg.ReadInteger('ShowHintsInline'      ) <> 0;
      if Reg.ValueExists('ShowInfoInline'       ) then Result.ShowInfoInline       := Reg.ReadInteger('ShowInfoInline'       ) <> 0;
      if Reg.ValueExists('ScanLibraries'        ) then Result.ScanLibraries        := Reg.ReadInteger('ScanLibraries'        ) <> 0;
      if Reg.ValueExists('EnableCodeLens'       ) then Result.EnableCodeLens       := Reg.ReadInteger('EnableCodeLens'       ) <> 0;
      if Reg.ValueExists('EnableWorkspaceMode'  ) then Result.EnableWorkspaceMode  := Reg.ReadInteger('EnableWorkspaceMode'  ) <> 0;
      if Reg.ValueExists('EnableHoverTooltip'   ) then Result.EnableHoverTooltip   := Reg.ReadInteger('EnableHoverTooltip'   ) <> 0;
      { v0.40.3: explicit DB list + auto-discovery flags. }
      if Reg.ValueExists('IndexDbs') then
      begin
        var Joined:= Reg.ReadString('IndexDbs');
        if Joined <> '' then
        begin
          var Parts:= Joined.Split(['|'], TStringSplitOptions.ExcludeEmpty);
          SetLength(Result.IndexDbs, Length(Parts));
          for var I:= 0 to High(Parts) do Result.IndexDbs[I]:= Parts[I];
        end;
      end;
      if Reg.ValueExists('IncludeLibraryDb') then Result.IncludeLibraryDb:= Reg.ReadInteger('IncludeLibraryDb') <> 0;
      if Reg.ValueExists('EnableGhostText' ) then Result.EnableGhostText := Reg.ReadInteger('EnableGhostText' ) <> 0;
      { A port of 0 (or junk) would bind an arbitrary OS-assigned port that the
        KAI dialog could never be pointed at. Fall back to the default rather
        than listening somewhere nobody can reach. }
      if Reg.ValueExists('GhostTextPort') then
      begin
        Result.GhostTextPort:= Reg.ReadInteger('GhostTextPort');
        if (Result.GhostTextPort < 1024) or (Result.GhostTextPort > 65535) then Result.GhostTextPort:= 8765;
      end;
      { Empty on disk normalises to the default root -- never to a blank URL. }
      if Reg.ValueExists('SymbolSearchMode') then Result.SymbolSearchMode:= Reg.ReadInteger('SymbolSearchMode');
      if Reg.ValueExists('HelpRoot') then Result.HelpRoot:= DLNormaliseHelpRoot(Reg.ReadString('HelpRoot'));
    finally
      Reg.CloseKey;
    end; // try
  finally
    Reg.Free;
  end; // try
end; // function

procedure MigrateGhostTextDefault;
const
  MIGRATED_VALUE = 'GhostTextDefaultMigrated';
var
  Reg: TRegistry;
begin
  Reg:= TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    try
      Reg.RootKey:= HKEY_CURRENT_USER;
      { Create the key if it is absent: a fresh install has no stored 0 to
        override, but stamping the marker there too means this never runs again
        and the code path stays a one-shot everywhere. }
      if not Reg.OpenKey(REG_KEY, True) then Exit;
      try
        if Reg.ValueExists(MIGRATED_VALUE) then Exit;   { already done }
        { Only a stored OFF is rewritten. An absent value already picks up the
          new default through DefaultSettings, and a stored 1 needs nothing. }
        if Reg.ValueExists('EnableGhostText') and (Reg.ReadInteger('EnableGhostText') = 0) then
          Reg.WriteInteger('EnableGhostText', 1);
        Reg.WriteInteger(MIGRATED_VALUE, 1);
      finally
        Reg.CloseKey;
      end; // try
    except
      { Best effort. A machine where this cannot be written is one where ghost
        text stays off -- which is the state it was already in. }
    end; // try
  finally
    { The Exits above are why this is a try/finally and not a trailing Free:
      both of them leave the procedure, and neither is an error path. }
    Reg.Free;
  end; // try
end; // procedure

procedure RetireObsoleteSettings(const pKeyPath: string);
const
  /// <summary>Value names of settings the plugin no longer has.</summary>
  RETIRED: array[0..0] of string = ('AutoDiscoverDbs'); { 1.70.1: sibling discovery removed in 1.70 }
var
  Reg: TRegistry;
begin
  Reg:= TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKey(if pKeyPath = '' then REG_KEY else pKeyPath, False) then
    try
      for var Name in RETIRED do
        if Reg.ValueExists(Name) then Reg.DeleteValue(Name);
    finally
      Reg.CloseKey;
    end; // try
  finally
    Reg.Free;
  end; // try
end; // procedure

{ The ExePath to write. The DEFAULT (bare 'drag-lint.exe') or an empty value is applied only when nothing is stored:
  a save that carries the default (a record built from DefaultSettings, or one read while the key could not be opened)
  must not overwrite a specific engine the user chose. A different, explicit path always wins. }
function ExePathToWrite(const pNew, pStored: string): string;
begin
  Result:= pNew;
  if (Trim(pNew) = '') or SameText(pNew, DefaultSettings.ExePath) then
    Result:= if Trim(pStored) <> '' then pStored else DefaultSettings.ExePath;
end; // function

procedure SaveSettings(const ASettings: TDragLintSettings);
var
  Reg: TRegistry;
begin
  Reg:= TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKey(REG_KEY, True) then
    try
      Reg.WriteString('ExePath'       , ExePathToWrite(ASettings.ExePath, if Reg.ValueExists('ExePath') then Reg.ReadString('ExePath') else '') );
      Reg.WriteString('DbPathTemplate', ASettings.DbPathTemplate);
      Reg.WriteInteger('AutoIndex'            , Ord(ASettings.AutoIndex            ));
      Reg.WriteInteger('AutoReindexOnSave'    , Ord(ASettings.AutoReindexOnSave    ));
      Reg.WriteInteger('AutoDiagnosticsOnSave', Ord(ASettings.AutoDiagnosticsOnSave));
      Reg.WriteInteger('AutoCompileOnSave'    , Ord(ASettings.AutoCompileOnSave    ));
      Reg.WriteInteger('AutoCompileBuffer'    , Ord(ASettings.AutoCompileBuffer    ));
      Reg.WriteInteger('FanOutOnInterfaceEdit', Ord(ASettings.FanOutOnInterfaceEdit));
      Reg.WriteInteger('AutoCompileOnStartup' , Ord(ASettings.AutoCompileOnStartup ));
      Reg.WriteInteger('AutoCompileOnSwitch'  , Ord(ASettings.AutoCompileOnSwitch  ));
      Reg.WriteInteger('AutoJumpToDiagnostics', Ord(ASettings.AutoJumpToDiagnostics));
      Reg.WriteInteger('EnableHover'          , Ord(ASettings.EnableHover          ));
      Reg.WriteInteger('EnableCompletion'     , Ord(ASettings.EnableCompletion     ));
      Reg.WriteInteger('GuardEditorStatusBar' , Ord(ASettings.GuardEditorStatusBar ));
      Reg.WriteInteger('EnableSignature'      , Ord(ASettings.EnableSignature      ));
      Reg.WriteInteger('EnableDiagnostics'    , Ord(ASettings.EnableDiagnostics    ));
      Reg.WriteInteger('EnableInlineMarkers'  , Ord(ASettings.EnableInlineMarkers  ));
      Reg.WriteInteger('ShowErrorsInline'     , Ord(ASettings.ShowErrorsInline     ));
      Reg.WriteInteger('ShowWarningsInline'   , Ord(ASettings.ShowWarningsInline   ));
      Reg.WriteInteger('ShowHintsInline'      , Ord(ASettings.ShowHintsInline      ));
      Reg.WriteInteger('ShowInfoInline'       , Ord(ASettings.ShowInfoInline       ));
      Reg.WriteInteger('ScanLibraries'        , Ord(ASettings.ScanLibraries        ));
      Reg.WriteInteger('EnableCodeLens'       , Ord(ASettings.EnableCodeLens       ));
      Reg.WriteInteger('EnableWorkspaceMode'  , Ord(ASettings.EnableWorkspaceMode  ));
      Reg.WriteInteger('EnableHoverTooltip'   , Ord(ASettings.EnableHoverTooltip   ));
      { v0.40.3: persist explicit DB list and auto-discovery flags. }
      var Joined:= '';
      for var I:= 0 to High(ASettings.IndexDbs) do
      begin
        if I > 0 then Joined:= Joined + '|';
        Joined:= Joined + ASettings.IndexDbs[I];
      end;
      Reg.WriteString('IndexDbs', Joined);
      Reg.WriteInteger('IncludeLibraryDb', Ord(ASettings.IncludeLibraryDb));
      Reg.WriteInteger('EnableGhostText' , Ord(ASettings.EnableGhostText ));
      Reg.WriteInteger('GhostTextPort'   ,     ASettings.GhostTextPort    );
      Reg.WriteString('HelpRoot', DLNormaliseHelpRoot(ASettings.HelpRoot));
      Reg.WriteInteger('SymbolSearchMode', ASettings.SymbolSearchMode);
    finally
      Reg.CloseKey;
    end; // try
  finally
    Reg.Free;
  end; // try
end; // procedure

function ResolveDbPath(const ATemplate, AProjDir: string; const AProjName: string = ''): string;
begin
  Result:= StringReplace(ATemplate, '<projdir>', ExcludeTrailingPathDelimiter(AProjDir), [rfReplaceAll, rfIgnoreCase]);
  Result:= StringReplace(Result, '<projname>', AProjName, [rfReplaceAll, rfIgnoreCase]);
end;

end.
