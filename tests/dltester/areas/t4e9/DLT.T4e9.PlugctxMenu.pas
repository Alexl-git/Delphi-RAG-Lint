unit DLT.T4e9.PlugctxMenu;

/// <summary>Twin of run_v152_PLUGCTX_menu.ps1: the editor right-click menu of the IDE plugin (lane PLUGCTX): static wiring (EditorLocalMenu in .dpk and .dproj, registered once and unregistered in the Editor teardown and the wizard Destroyed, action list registered and unregistered, every Cmd stub sets Surfaces and Needs), the headless CtxCheck console program (Cmd152 + the stubs that need no ToolsAPI: surfaces / needs per row, the enable truth table, the right-click path, empty Surfaces refused, an editor-only row stays out of the main menu) and the registry (editor-context-menu carries the ide-context Editor surface, every visible editor row has one).</summary>
/// <remarks>FIXDCC: CtxCheck.dpr is the runner's here-string (data\CtxCheck.dpr.fxsrc, %USES% replaced), built with dcc64 through TT4e9.GatedBat in a TC4Fx scratch folder and run there. The runner's optional -Build switch (BPL builds) is not twinned (off in the battery). The runner exits early (1: static failures, compile failure; 2: no rsvars): the remaining ids fail with a "not reached" text. 20 checks -> 20 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_PLUGCTX_menu.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9PlugctxMenuTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9PlugctxMenuCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.DateUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  PLUGIN_SRC = 'src\delphi-plugin';
  HOOK_UNIT = 'DragLint.Plugin.EditorLocalMenu';
  TAIL_LINES = 4;
  STUBS: array[0..5] of string = ('CheckInit', 'DisableRule', 'IdxRange', 'FixMarker', 'FieldRepo', 'ExtractConst');
  IDE_ONLY_KEYS: array[0..2] of string = ('fix-marker', 'disable-rule', 'extract-constant');
  IDE_ONLY_STUBS: array[0..2] of string = ('FixMarker', 'DisableRule', 'ExtractConst');
  EXPECT_KEYS: array[0..5] of string = ('check-init', 'disable-rule', 'extract-constant', 'field-repository', 'fix-marker', 'idx-range');
  EXPECT_SHAPES: array[0..5] of string = ('main+editor|cnSymbol', 'main+editor|cnFinding', 'main+editor|cnNothing', 'main|cnNothing',
    'main+editor|cnFinding', 'main+editor|cnFinding');
  NAMES: array[0..19] of string = (
    'DragLint.Plugin.EditorLocalMenu in .dpk contains', 'DragLint.Plugin.EditorLocalMenu in .dproj',
    'Editor.pas: one RegisterDragLintEditorLocalMenu', 'Editor.pas teardown unregisters', 'wizard Destroyed unregisters',
    'the hook unit registers / unregisters its action list and filters the table (5 patterns)',
    'the hook unit has EDITOR_SUBMENU_CAPTION = ''drag-lint''', 'the hook unit''s Destroyed is not an override',
    'the 6 Cmd stubs set Surfaces and Needs', 'the headless CtxCheck compiles',
    'table shape check-init', 'table shape disable-rule', 'table shape extract-constant', 'table shape field-repository',
    'table shape fix-marker', 'table shape idx-range', 'headless check: exit 0', 'headless check: a pass/fail summary with 0 failed',
    'registry: editor-context-menu carries ide-context Editor ''drag-lint''',
    'registry: every visible editor row has an ide-context Editor surface');

function Ids: TArray<string>;
begin
  Result:= [];
  for var N: string in NAMES do
    Result:= Result + [N];
end;

// the runner's Code(): {...} and // comments removed before the static matches
function CodeOnly(const pText: string): string;
begin
  Result:= TRegEx.Replace(TRegEx.Replace(pText, '\{[^}]*\}', ''), '//[^\r\n]*', '');
end;

function StubIdx(const pName: string; const pList: array of string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pList) do
    if pList[I] = pName then
      Exit(I);
end;

// the runner's table-less source check of an IDE-only stub: "surf|needs"
function SourceShape(const pPlug, pStub: string): string;
begin
  var Src: string:= CodeOnly(TFile.ReadAllText(TPath.Combine(pPlug, 'DragLint.Plugin.Cmd.' + pStub + '.pas')));
  var Sm: TMatch:= TRegEx.Match(Src, 'Command\.Surfaces\s*:=\s*\[([^\]]*)\]');
  var Nm: TMatch:= TRegEx.Match(Src, 'Command\.Needs\s*:=\s*(cn\w+)');
  var Surf: string:= '';
  for var Part: string in Sm.Groups[1].Value.Split([',']) do
  begin
    var T: string:= Part.Trim;
    var Mapped: string:= (if SameText(T, 'csMainMenu') then 'main' else if SameText(T, 'csEditorContext') then 'editor' else T);
    Surf:= Surf + (if Surf = '' then '' else '+') + Mapped;
  end;
  Result:= Surf + '|' + Nm.Groups[1].Value;
end;

procedure TDLT4e9PlugctxMenuTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9plugctx');
  try
    try
      var Nm: TArray<string>:= Ids;
      var Idx: Integer:= 0;
      var Ck: TProc<Boolean, string>:= procedure(pOk: Boolean; pDetail: string)
        begin
          FRec.Add(Nm[Idx], pOk, pDetail);
          Inc(Idx);
        end;
      var Plug: string:= TDLPaths.Repo(PLUGIN_SRC);
      var Dpk: string:= TFile.ReadAllText(TPath.Combine(Plug, 'dclDragLintWizard.dpk'));
      var Dproj: string:= TFile.ReadAllText(TPath.Combine(Plug, 'dclDragLintWizard.dproj'));
      var HookPath: string:= TPath.Combine(Plug, HOOK_UNIT + '.pas');
      if not TFile.Exists(HookPath) then
        raise ET4e9.Create('missing ' + HOOK_UNIT + '.pas');
      var Static: Boolean:= True;
      var Ckb: TProc<Boolean, string>:= procedure(pOk: Boolean; pDetail: string)
        begin
          Ck(pOk, pDetail);
          if not pOk then
            Static:= False;
        end;
      Ckb(C4Rx(Dpk, '(?m)^\s*' + TRegEx.Escape(HOOK_UNIT) + '\s+in\s+''' + TRegEx.Escape(HOOK_UNIT + '.pas') + ''''), 'not in .dpk contains');
      Ckb(C4Rx(Dproj, '<DCCReference Include="' + TRegEx.Escape(HOOK_UNIT + '.pas') + '"/>'), 'not in .dproj');
      var Editor: string:= CodeOnly(TFile.ReadAllText(TPath.Combine(Plug, 'DragLint.Plugin.Editor.pas')));
      var N: Integer:= C4Cnt(Editor, '(?m)^\s*RegisterDragLintEditorLocalMenu\s*;');
      Ckb(N = 1, Format('Editor.pas registers the editor menu %d times, expected 1', [N]));
      Ckb(C4Rx(Editor, '(?m)^\s*UnregisterDragLintEditorLocalMenu\s*;'), 'Editor.pas teardown does not unregister the editor menu');
      var Wizard: string:= CodeOnly(TFile.ReadAllText(TPath.Combine(Plug, 'DragLint.Plugin.Wizard.pas')));
      var Destroyed: TMatch:= TRegEx.Match(Wizard, 'procedure TDragLintWizard\.Destroyed;.*?\r?\nend;', [roSingleLine]);
      Ckb(Destroyed.Success and C4Rx(Destroyed.Value, 'UnregisterDragLintEditorLocalMenu'), 'TDragLintWizard.Destroyed does not unregister the editor menu');
      var Hook: string:= CodeOnly(TFile.ReadAllText(HookPath));
      var Missing: string:= '';
      for var Pat: string in ['GetEditorLocalMenu', '\.RegisterActionList\(', '\.UnregisterActionList\(',
        'Cmd152OnSurface\(\s*Cmd152Table\s*,\s*csEditorContext\s*\)', 'Cmd152Enabled\('] do
        if not C4Rx(Hook, Pat) then
          Missing:= Missing + ' ' + Pat;
      Ckb(Missing = '', 'lacks' + Missing);
      Ckb(C4Rx(Hook, 'EDITOR_SUBMENU_CAPTION\s*=\s*''drag-lint'''), 'lacks EDITOR_SUBMENU_CAPTION = ''drag-lint'' (featuregen harvests it)');
      Ckb(not C4Rx(Hook, '(?m)^\s*procedure\s+Destroyed\s*;\s*override'), 'Destroyed is not virtual (HOWTO pitfall), no override');
      var Bad: string:= '';
      for var S: string in STUBS do
      begin
        var T: string:= CodeOnly(TFile.ReadAllText(TPath.Combine(Plug, 'DragLint.Plugin.Cmd.' + S + '.pas')));
        if not C4Rx(T, 'Command\.Surfaces\s*:=\s*\[') then
          Bad:= Bad + ' Cmd.' + S + ' does not set Command.Surfaces';
        if not C4Rx(T, 'Command\.Needs\s*:=\s*cn') then
          Bad:= Bad + ' Cmd.' + S + ' does not set Command.Needs';
      end;
      Ckb(Bad = '', Bad);
      if not Static then
      begin
        TT4e9.NotReached(FRec, Nm, Idx, 'the runner stops (exit 1) after the static failures');
        Exit;
      end;
      if not TT4eDcc.Available then
      begin
        TT4e9.NotReached(FRec, Nm, Idx, 'FATAL: rsvars not found: ' + T4E_RSVARS);
        Exit;
      end;

      // headless: CtxCheck built from Cmd152 + the stubs that do not need ToolsAPI
      var Work: string:= Fx.Work;
      var UsesText: string:= '  DragLint.Plugin.Cmd152 in ''' + Plug + '\DragLint.Plugin.Cmd152.pas''';
      for var S: string in STUBS do
        if StubIdx(S, IDE_ONLY_STUBS) < 0 then
          UsesText:= UsesText + ','#13#10'  DragLint.Plugin.Cmd.' + S + ' in ''' + Plug + '\DragLint.Plugin.Cmd.' + S + '.pas''';
      TT4e9.PutText(TPath.Combine(Work, 'CtxCheck.dpr'), TT4e9.FixSource('CtxCheck.dpr').Replace('%USES%', UsesText));
      TDirectory.CreateDirectory(TPath.Combine(Work, 'dcu'));
      var B: TDLProcResult:= TT4e9.GatedBat(Work, 'build.bat', ['cd /d "' + Work + '"',
        'dcc64 -B -NSSystem;Winapi;Vcl -E"' + Work + '" -N0"' + Work + '\dcu" -U"' + Plug + ';' + Plug + '\..\core;' + Plug + '\..\lint;' +
        Plug + '\..\project;' + Plug + '\..\sql" CtxCheck.dpr']);
      if not C4Rx(B.StdOut, 'BUILD_EXITCODE=0') then
      begin
        Ck(False, 'headless check did not compile: ' + TT4e9.Tail(B.StdOut, TAIL_LINES));
        TT4e9.NotReached(FRec, Nm, Idx, 'the runner stops (exit 1): the headless check did not compile');
        Exit;
      end;
      Ck(True, '');
      var Exe: string:= TPath.Combine(Work, 'CtxCheck.exe');
      var Rows: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create(TIStringComparer.Ordinal);
      try
        for var L: string in TT4e9.Lines(TDLProcess.Run(Exe, ['--table'], Work).StdOut) do
          if L <> '' then
          begin
            var F: TArray<string>:= L.Split([#9]);
            if Length(F) >= 3 then  // dl:ok magic-literal@5e9c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
              Rows.AddOrSetValue(F[0], F);
          end;
        for var K: Integer:= 0 to High(EXPECT_KEYS) do
        begin
          var Key: string:= EXPECT_KEYS[K];
          var F: TArray<string>;
          if Rows.TryGetValue(Key, F) then
            Ck(F[1] = EXPECT_SHAPES[K], Format('%s is %s, expected %s', [Key, F[1], EXPECT_SHAPES[K]]))
          else if StubIdx(Key, IDE_ONLY_KEYS) >= 0 then
          begin
            var Shape: string:= SourceShape(Plug, IDE_ONLY_STUBS[StubIdx(Key, IDE_ONLY_KEYS)]);
            Ck(Shape = EXPECT_SHAPES[K], Format('%s (source, IDE-only unit) is %s, expected %s', [Key, Shape, EXPECT_SHAPES[K]]));
          end
          else
            Ck(False, 'table lacks ' + Key);
        end;
        var Run: TDLProcResult:= TDLProcess.Run(Exe, [], Work);
        Ck(Run.ExitCode = 0, 'headless check exit ' + Run.ExitCode.ToString + ' ' + Run.Both);
        Ck(C4Rx(Run.Both, '(\d+) passed, 0 failed'), Run.Both);

        // registry: the ide-context Editor surfaces of features\entries
        var Ctx: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
        try  // dl:ok nested-try-depth@5a6d -- REVIEWED 2026-12-08 DTEST4E-LINT: test cleanup nesting mirrors the runner resource scopes
          for var Ef: string in TDirectory.GetFiles(TDLPaths.Repo('features\entries'), '*.json') do
          begin
            var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Ef));
            try
              var Entries: TArray<TJSONValue>:= [];
              if J is TJSONArray then
                for var E: TJSONValue in TJSONArray(J) do
                  Entries:= Entries + [E]
              else if J <> nil then
                Entries:= [J];
              for var Ent: TJSONValue in Entries do
              begin
                var Surfs: TJSONValue:= Ent.FindValue('surfaces');
                if Surfs is TJSONArray then
                  for var Sf: TJSONValue in TJSONArray(Surfs) do
                    if (C4Str(Sf, 'type') = 'ide-context') and (C4Str(Sf, 'host') = 'Editor') then
                      Ctx.AddOrSetValue(C4Str(Sf, 'caption'), C4Str(Ent, 'id'));
              end;
            finally
              J.Free;
            end;
          end;
          var Found: string;
          Ctx.TryGetValue('drag-lint', Found);
          Ck(Found = 'editor-context-menu', 'no entry editor-context-menu with ide-context Editor ''drag-lint'' (found: ''' + Found + ''')');
          var NoEntry: string:= '';
          for var Row: TArray<string> in Rows.Values do
            if (Length(Row) >= 4) and SameText(Row[2], 'True') and (Row[3] <> '') then  // dl:ok magic-literal@0297 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
            begin
              var Cap: string:= TRegEx.Replace(Row[3], '^Editor context > ', '');
              if not Ctx.ContainsKey(Cap) then
                NoEntry:= NoEntry + ' ' + Row[0] + ' (' + Cap + ')';
            end;
          Ck(NoEntry = '', 'visible on the editor menu but no entry has the ide-context Editor surface:' + NoEntry);
        finally
          Ctx.Free;
        end;
      finally
        Rows.Free;
      end;
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9PlugctxMenuTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9PlugctxMenuTest.TT4e9PlugctxMenuCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9PlugctxMenuCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9PlugctxMenuTest);

end.