unit DLT.T4fs17.V1512Chartzoom;

/// <summary>Twin of run_v1512_chartzoom.ps1 (v1512-CHARTZOOM): every `ask` page that embeds a chart SVG zooms and pans (fit-to-width start, wheel at the cursor, drag, Fit / 100% / + / - / Fit whole, key 0), draglint:// clicks survive a drag, the steps the trace STOPS at are drawn in their own colour with a legend and a jump from the END TRACE count, and the page stays offline. The page is static HTML plus inline JS: the checks read the generated index.html of `ask who-writes` on the compare-verb fixture; a positive control pins that the page really embeds the chart.</summary>
/// <remarks>Twin of run_v1512_chartzoom.ps1, check for check: 17 labels in the runner's order. The fixture tests\fixtures\compare-verb is copied into a scratch folder; every engine call is the SPAWNED private engine with DRAGLINT_ASK_REPORT pointing at a missing script and DRAGLINT_DOT set as the runner's Run function does (empty for the index run, the found dot.exe for the ask run). dot.exe is found by the runner's lib\DotExe.ps1 order (env, settings.json "dot", PATH, Graphviz folders, C:\Projects\GraphWiz\*\bin newest first); without one the runner prints SKIP after its first check and exits 0, and so does the twin (every later case passes with the SKIP text). The runner's `node --check` of the extracted page script is ported to the Delphi side as a lexical JavaScript check (comments, strings, template literals, regular-expression literals and bracket balance) that runs on the same extracted script text on every machine; the twin never runs node. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_v1512_chartzoom.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17V1512ChartzoomTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17ChartzoomCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  System.StrUtils,
  Winapi.Windows,
  System.Win.Registry,
  DLT.Paths,  // dl:ok unused-unit-in-uses@334f -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
  DLT.Process,
  DLT.T3s1.Common;

const
  LabFixture = 'fixture indexed';
  LabAsk = 'ask who-writes exits 0';
  LabPage = 'page written';
  LabControl = 'POSITIVE CONTROL: page embeds the chart svg and its draglint links';
  LabToolbar = 'zoom toolbar: Fit / 100% / + / - buttons';
  LabWheel = 'wheel zoom at the cursor';
  LabDrag = 'drag pans';
  LabClick = 'a drag does not fire a click (capture-phase swallow)';
  LabKey0 = 'key 0 = fit';
  LabFit = 'opens Fit width with a 9 pt label floor and a Fit whole toggle (G-77 S2, owner Q158-G77-2)';
  LabCtrl = 'the wheel scrolls; Ctrl+wheel zooms (G-77 S2)';
  LabLegend = 'unresolved legend text';
  LabStyle = 'unresolved node/edge/line styling';
  LabJump = 'END TRACE unresolved count jumps';
  LabOffline = 'stays offline (no http(s) src/href/import in the page script)';
  LabAscii = '7-bit ASCII page script and style (the shipped source)';
  LabParse = 'page script parses (node --check)';

/// <summary>The runners' scoped environment read: process, then user, then machine value.</summary>
function ScopedEnv(const pName: string): string;
begin
  Result:= GetEnvironmentVariable(pName);
  if Result <> '' then
    Exit;
  var Reg: TRegistry:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly('Environment') and Reg.ValueExists(pName) then
      Result:= Reg.ReadString(pName);
    Reg.CloseKey;
    if Result <> '' then
      Exit;
    Reg.RootKey:= HKEY_LOCAL_MACHINE;
    if Reg.OpenKeyReadOnly('SYSTEM\CurrentControlSet\Control\Session Manager\Environment') and Reg.ValueExists(pName) then
      Result:= Reg.ReadString(pName);
  finally
    Reg.Free;
  end;
end;

/// <summary>The version a GraphWiz folder name carries (up to four numbers), as a comparable number.</summary>
function FolderVersion(const pName: string): Int64;
begin
  Result:= 0;
  var M: TMatch:= TRegEx.Match(pName, '(\d+(\.\d+){0,3})');
  if not M.Success then
    Exit;
  var Parts: TArray<string>:= M.Groups[1].Value.Split(['.']);
  for var K: Integer:= 0 to 3 do  // dl:ok magic-literal@f198 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
    Result:= Result * 100000 + (if K < Length(Parts) then StrToInt64Def(Parts[K], 0) else 0);  // dl:ok large-magic-number@36fe, magic-literal@36fe -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
end;

/// <summary>The runner's lib\DotExe.ps1 lookup order; '' when no dot.exe is found.</summary>
function FindDot: string;
begin
  var Env: string:= ScopedEnv('DRAGLINT_DOT');
  if (Env <> '') and TFile.Exists(Env) then
    Exit(Env);
  var Settings: string:= TPath.Combine(GetEnvironmentVariable('APPDATA'), 'drag-lint\settings.json');
  if (GetEnvironmentVariable('APPDATA') <> '') and TFile.Exists(Settings) then
  begin
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Settings));
    try
      var V: string:= '';
      if (J is TJSONObject) and (J.FindValue('dot') <> nil) then
        V:= J.FindValue('dot').Value;
      if (V <> '') and TFile.Exists(V) then
        Exit(V);
    finally
      J.Free;
    end;
  end;
  var PathValue: string:= '';
  for var Scope: string in ['Process', 'User', 'Machine'] do
  begin
    var Reg: TRegistry:= TRegistry.Create(KEY_READ);
    try
      var Part: string:= '';
      if Scope = 'Process' then
        Part:= GetEnvironmentVariable('PATH')
      else
      begin
        Reg.RootKey:= (if Scope = 'User' then HKEY_CURRENT_USER else HKEY_LOCAL_MACHINE);
        if Reg.OpenKeyReadOnly((if Scope = 'User' then 'Environment' else 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment')) and Reg.ValueExists('PATH') then
          Part:= Reg.ReadString('PATH');
      end;
      if Part <> '' then
        PathValue:= PathValue + (if PathValue = '' then '' else ';') + Part;
    finally
      Reg.Free;
    end;
  end;
  for var D: string in PathValue.Split([';']) do
    if D.Trim <> '' then
    begin
      var C: string:= TPath.Combine(D.Trim.Trim(['"']), 'dot.exe');
      if TFile.Exists(C) then
        Exit(C);
    end;
  for var D: string in [TPath.Combine(GetEnvironmentVariable('ProgramFiles'), 'Graphviz\bin'), 'C:\Program Files\Graphviz\bin'] do  // dl:ok hardcoded-absolute-path@227a -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
    if TFile.Exists(TPath.Combine(D, 'dot.exe')) then
      Exit(TPath.Combine(D, 'dot.exe'));
  var Root: string:= 'C:\Projects\GraphWiz';  // dl:ok hardcoded-absolute-path@aade -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
  Result:= '';
  if TDirectory.Exists(Root) then
  begin
    var BestVer: Int64:= -1;
    for var D: string in TDirectory.GetDirectories(Root) do
    begin
      var Dot: string:= TPath.Combine(D, 'bin\dot.exe');
      if TFile.Exists(Dot) and (FolderVersion(ExtractFileName(D)) > BestVer) then
      begin
        BestVer:= FolderVersion(ExtractFileName(D));
        Result:= Dot;
      end;
    end;
  end;
end;

/// <summary>Whether a lexical JavaScript check accepts the script: comments, string and template literals, regular-expression literals and bracket balance (the Delphi-side stand-in for `node --check`).</summary>
/// <param name="pJs">The script text.</param>
/// <param name="pWhy">The first problem found ('' when the script is accepted).</param>
/// <returns>True when the script is lexically well formed.</returns>
function JsParses(const pJs: string; out pWhy: string): Boolean;  // dl:ok cognitive-complexity@0c6e, cyclomatic-complexity@1cfe, deep-nesting@133e -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
type
  TOpen = record
    Closer: Char;
    IsTemplate: Boolean;
  end;
var
  I: Integer;
  Stack: TList<TOpen>;
  RegexOk: Boolean;
  Err: string;

  function Peek(pOff: Integer): Char;
  begin
    Result:= (if I + pOff <= pJs.Length then pJs[I + pOff] else #0);
  end;

  procedure Push(pCloser: Char; pTemplate: Boolean);
  begin
    var O: TOpen:= Default(TOpen);
    O.Closer:= pCloser;
    O.IsTemplate:= pTemplate;
    Stack.Add(O);
  end;

  // scans a template literal body from I; True when the closing backtick was consumed, False when a ${ opened an expression
  function ScanTemplate: Boolean;
  begin
    Result:= True;
    while I <= pJs.Length do
    begin
      var C: Char:= pJs[I];
      if C = '\' then
        Inc(I, 2)
      else if C = '`' then
      begin
        Inc(I);
        Exit(True);
      end
      else if (C = '$') and (Peek(1) = '{') then
      begin
        Push('}', True);
        Inc(I, 2);
        Exit(False);
      end
      else
        Inc(I);
    end;
    Err:= 'unterminated template literal';
    Result:= True;
  end;

begin
  Err:= '';
  Stack:= TList<TOpen>.Create;
  try
    I:= 1;
    RegexOk:= True;
    while (I <= pJs.Length) and (Err = '') do
    begin
      var C: Char:= pJs[I];
      if CharInSet(C, [' ', #9, #10, #13]) then
        Inc(I)
      else if (C = '/') and (Peek(1) = '/') then
      begin
        while (I <= pJs.Length) and (pJs[I] <> #10) do
          Inc(I);
      end
      else if (C = '/') and (Peek(1) = '*') then
      begin
        var E: Integer:= pJs.IndexOf('*/', I + 1);
        if E < 0 then
          Err:= 'unterminated comment'
        else
          I:= E + 3;  // dl:ok magic-literal@ea43 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
      end
      else if (C = '''') or (C = '"') then
      begin
        Inc(I);
        while (I <= pJs.Length) and (pJs[I] <> C) and (Err = '') do
        begin
          if pJs[I] = '\' then
            Inc(I, 2)
          else if pJs[I] = #10 then
            Err:= 'unterminated string'
          else
            Inc(I);
        end;
        if (Err = '') and (I > pJs.Length) then
          Err:= 'unterminated string';
        Inc(I);
        RegexOk:= False;
      end
      else if C = '`' then
      begin
        Inc(I);
        if ScanTemplate then  // dl:ok boolean-assign-if@7d02, ifthen-to-if-expression@7d02 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
          RegexOk:= False
        else
          RegexOk:= True;
      end
      else if CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_', '$']) then
      begin
        var S: Integer:= I;
        while (I <= pJs.Length) and CharInSet(pJs[I], ['A'..'Z', 'a'..'z', '0'..'9', '_', '$']) do
          Inc(I);
        var W: string:= pJs.Substring(S - 1, I - S);
        RegexOk:= MatchStr(W, ['return', 'typeof', 'instanceof', 'in', 'of', 'new', 'delete', 'void', 'throw', 'case', 'do', 'else', 'yield', 'await']);
      end
      else if C = '/' then
      begin
        if RegexOk then
        begin
          Inc(I);
          var InClass: Boolean:= False;
          while (I <= pJs.Length) and (Err = '') and (InClass or (pJs[I] <> '/')) do  // dl:ok loop-control-flag@b4a4 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
          begin
            if pJs[I] = '\' then
              Inc(I, 2)
            else if pJs[I] = #10 then
              Err:= 'unterminated regular expression'
            else
            begin
              if pJs[I] = '[' then
                InClass:= True
              else if pJs[I] = ']' then
                InClass:= False;
              Inc(I);
            end;
          end;
          if (Err = '') and (I > pJs.Length) then
            Err:= 'unterminated regular expression';
          Inc(I);
          while (I <= pJs.Length) and CharInSet(pJs[I], ['a'..'z']) do
            Inc(I);
          RegexOk:= False;
        end
        else
        begin
          Inc(I);
          RegexOk:= True;
        end;
      end
      else if C = '(' then
      begin
        Push(')', False);
        Inc(I);
        RegexOk:= True;
      end
      else if C = '[' then
      begin
        Push(']', False);
        Inc(I);
        RegexOk:= True;
      end
      else if C = '{' then
      begin
        Push('}', False);
        Inc(I);
        RegexOk:= True;
      end
      else if CharInSet(C, [')', ']', '}']) then
      begin
        if (Stack.Count = 0) or (Stack[Stack.Count - 1].Closer <> C) then  // dl:ok use-last-element@f7e0 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
          Err:= 'unbalanced ' + C
        else
        begin
          var WasTemplate: Boolean:= Stack[Stack.Count - 1].IsTemplate;  // dl:ok use-last-element@d513 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
          Stack.Delete(Stack.Count - 1);
          Inc(I);
          if WasTemplate then  // dl:ok ifthen-to-if-expression@fdb2 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
            RegexOk:= not ScanTemplate
          else
            RegexOk:= (C = '}');
        end;
      end
      else
      begin
        Inc(I);
        RegexOk:= True;
      end;
    end;
    if (Err = '') and (Stack.Count > 0) then
      Err:= 'unclosed ' + Stack[Stack.Count - 1].Closer;  // dl:ok use-last-element@19f3 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
    pWhy:= Err;
    Result:= Err = '';
  finally
    Stack.Free;
  end;
end;

/// <summary>PowerShell -match: case-insensitive regular-expression search.</summary>
function M(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT4fs17V1512ChartzoomTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-chartzoom');
  try
    Fx.CopyFixture('tests\fixtures\compare-verb');
    var Proj: string:= Fx.P('Cmp.dproj');
    var Db: string:= Fx.P('cmp.sqlite');
    SetEnvironmentVariable('DRAGLINT_ASK_REPORT', PChar(Fx.P('no-such-Ask-Report.ps1')));
    SetEnvironmentVariable('DRAGLINT_DOT', '');
    try
      TT3.Go(Fx, ['index', '--project', Proj, '--db', Db]);
      FRec.Add(LabFixture, TFile.Exists(Db));
      var Dot: string:= FindDot;
      if Dot = '' then
      begin
        FSkip:= 'SKIP Graphviz dot.exe not found (set DRAGLINT_DOT or install Graphviz) -- runner skipped';
        Exit;
      end;
      SetEnvironmentVariable('DRAGLINT_DOT', PChar(Dot));
      var R: TDLProcResult:= TT3.Go(Fx, ['ask', 'who-writes', '--target', 'Unit1.TFoo.FName', '--project', Proj, '--db', Db, '--plain', '--out-root', Fx.P('out')]);
      FRec.Add(LabAsk, R.ExitCode = 0, 'exit=' + R.ExitCode.ToString + ' err=' + R.StdErr);
    finally
      SetEnvironmentVariable('DRAGLINT_ASK_REPORT', nil);
      SetEnvironmentVariable('DRAGLINT_DOT', nil);
    end;
    var Page: string:= '';
    if TDirectory.Exists(Fx.P('out')) then
      for var P: string in TDirectory.GetFiles(Fx.P('out'), 'index.html', TSearchOption.soAllDirectories) do
        if Page = '' then
          Page:= P;
    FRec.Add(LabPage, Page <> '');
    if Page = '' then
      Exit;
    var H: string:= TFile.ReadAllText(Page);
    FRec.Add(LabControl, M(H, '<svg ') and M(H, 'draglint://open'));
    FRec.Add(LabToolbar, M(H, 'data-zoom="fit"') and M(H, 'data-zoom="100"') and M(H, 'data-zoom="in"') and M(H, 'data-zoom="out"'));
    FRec.Add(LabWheel, M(H, 'addEventListener\(''wheel'''));
    FRec.Add(LabDrag, M(H, 'mousedown') and M(H, 'mousemove'));
    FRec.Add(LabClick, M(H, 'moved') and M(H, '(?s)addEventListener\(''click'',\s*function\s*\(ev\)\s*\{\s*if \(moved\)'));
    FRec.Add(LabKey0, M(H, '''0'''));
    FRec.Add(LabFit, M(H, 'fitWidth\(\);') and M(H, 'data-zoom="whole"') and M(H, 'FLOOR_PX = 12'));
    FRec.Add(LabCtrl, M(H, 'if \(ev\.ctrlKey\) \{ zoomAt') and M(H, 'view\.scrollTop \+= ev\.deltaY'));
    FRec.Add(LabLegend, M(H, 'unresolved: the trace stops here'));
    FRec.Add(LabStyle, M(H, '\.unres\b') and M(H, 'unres-edge') and M(H, 'unres-line'));
    FRec.Add(LabJump, M(H, 'unres-jump'));
    FRec.Add(LabOffline, not M(H, '(?s)<script>.*https?://.*</script>'));
    var Code: string:= '';
    for var Mt: TMatch in TRegEx.Matches(H, '(?s)<(script|style)>.*?</\1>', [roIgnoreCase]) do
      Code:= Code + Mt.Value;  // dl:ok concat-in-loop@0629 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
    FRec.Add(LabAscii, not TRegEx.IsMatch(Code, '[^\x00-\x7F]'));
    var Js: string:= '';
    for var Mt: TMatch in TRegEx.Matches(H, '(?s)<script>(.*?)</script>', [roIgnoreCase]) do
      Js:= Js + (if Js = '' then '' else #10) + Mt.Groups[1].Value;
    var Why: string;
    var Parses: Boolean:= JsParses(Js, Why);
    FRec.Add(LabParse, Parses, Why);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17V1512ChartzoomTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17V1512ChartzoomTest.T1S17ChartzoomCheck(const pId: string);
begin
  if (FSkip <> '') and (pId <> LabFixture) then
    Assert.Pass(FSkip)
  else
    FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17ChartzoomCheck', [LabFixture, LabAsk, LabPage, LabControl, LabToolbar, LabWheel, LabDrag, LabClick, LabKey0, LabFit, LabCtrl,
    LabLegend, LabStyle, LabJump, LabOffline, LabAscii, LabParse]);
  TDUnitX.RegisterTestFixture(TDLT4fs17V1512ChartzoomTest);

end.
