unit DLT.V290pszero29.Ps5Stderr;

/// <summary>The scripts left under tests\ behave the same under Windows PowerShell 5.1 and 7: no unwrapped native call with a
/// redirected stderr (5.1 turns each stderr line into a terminating error), ConvertFrom-Json is enumerated, the handle of
/// Start-Process -PassThru is cached, a wrapped call behind a pipe forwards its input. The shapes themselves are run under 5.1.</summary>
/// <remarks>Twin of tests\autotest\run_v152_PS5STDERR.ps1: 17 checks = 17 tests, the same labels. PowerShell's own parser gives the
/// syntax tree of every script as plain rows; the four scans over it are Delphi, each with its control text. Since 2.11 no script is
/// left there, so the four scans of tests\ have only their control texts; the shells are started through DLT.T220psfhelp.Common, whose
/// row in parity\PWSH-SPAWN-ALLOWED.txt covers them. Category v290pszero29.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_PS5STDERR.ps1 twin.</summary>
  [TestFixture]
  [Category('v290pszero29')]
  TDLPz29Ps5StderrTest = class
  strict private
    FRec: TC4Rec;
    FWork: string;
    procedure CheckScans;
    procedure CheckServe;
    procedure CheckShapes;
  public
    /// <summary>Scans the scripts, feeds serve and runs the shapes once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">The runner's label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure Pz29Ps5StderrCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.NetEncoding,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T220psfhelp.Common,
  DLT.V290pszero29.Common;

type
  { one node of a PowerShell syntax tree; Info is what the scans need of its class }
  TPsNode = record
    Parent: Integer;
    Kind: string;
    StartAt: Integer;
    EndAt: Integer;
    Line: Integer;
    Info: string;
  end;

  { a script text with its tree; node 0 is the root }
  TPsTree = record
    Text: string;
    Broken: Boolean;
    Nodes: TArray<TPsNode>;
    function TextOf(pNode: Integer): string;
    function Kids(pNode: Integer): TArray<Integer>;
    function CommandName(pNode: Integer): string;
    function Where_(pNode: Integer): string;
    function IsWrap(pNode: Integer): Boolean;
    function BlockVariables: TArray<string>;
  end;

  TPsScan = reference to function(const pTree: TPsTree): TArray<string>;

const
  ID_G = 'G no unwrapped redirected-stderr native call in tests\';
  ID_GC = 'GC the scan flags an unwrapped call and only that one';
  ID_G2 = 'G2 every ConvertFrom-Json in tests\ is followed by ForEach-Object { $_ } (or says -NoEnumerate)';
  ID_G2C = 'G2C the scan flags the two bare shapes and neither fixed one';
  ID_G4 = 'G4 every $p = Start-Process ... -PassThru in tests\ is followed by $null = $p.Handle';
  ID_G4C = 'G4C the scan flags the uncached form and not the cached one';
  ID_G5 = 'G5 every piped wrap in tests\ forwards its input ($input | <native call>)';
  ID_G5C = 'G5C the scan flags the unforwarded piped wrap only';
  ID_S5 = 'S5 the forwarding wrap feeds serve: initialize is answered';
  ID_S5C = 'S5C control: without $input the native call gets no request, no answer';
  ID_B = 'B wrapped call survives stderr under PS5 and yields plain text';
  ID_BC = 'BC control: the unwrapped call still throws under PS5';
  ID_B2 = 'B2 fixed shapes under PS5: JSON [] -> 0, [a,b] -> 2; @(helper) of one object -> 1';
  ID_B2C = 'B2C control: under PS5 the bare JSON shape gives 1 for [a,b] and a scalar object has no Count';
  ID_B3 = 'B3 the stderr-to-file shape writes the plain stderr lines under PS5 and keeps stdout';
  ID_B3C = 'B3C control: a bare 2>FILE under PS5 writes ErrorRecord text';
  ID_B4 = 'B4 Start-Process -PassThru with the handle cached reports the exit code under PS5';

  BARE_NATIVE = '^(cmd|python|python3|pwsh|powershell|git|hg|reg|node|where|taskkill|tasklist|robocopy|icacls|msbuild|.*\.exe)$';
  WRAP_HEAD = '{ $ErrorActionPreference = ''Continue''; ';
  PARSE_ERROR = 'PARSE-ERROR';
  LATIN1 = 28591;
  HANDLE_REACH = 60;
  REQUEST = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}';
  ANSWERED = '"id"\s*:\s*1';

  K_BLOCK = 'ScriptBlockExpressionAst';
  K_COMMAND = 'CommandAst';
  K_PIPELINE = 'PipelineAst';
  K_VARIABLE = 'VariableExpressionAst';
  K_STRING = 'StringConstantExpressionAst';
  K_ASSIGN = 'AssignmentStatementAst';

  { Prints the tree of every file in a list: FILE <broken>, then parent, class, start, end, line, info per node, parents first. }
  TREE_PS1 = '''
    param([string]$List, [string]$Out)
    $ErrorActionPreference = 'Stop'
    $enc = [Text.Encoding]::GetEncoding(28591)
    $rows = New-Object System.Collections.Generic.List[string]
    foreach ($f in [IO.File]::ReadAllLines($List)) {
      $tok = $null; $err = $null
      $ast = [Management.Automation.Language.Parser]::ParseInput($enc.GetString([IO.File]::ReadAllBytes($f)), [ref]$tok, [ref]$err)
      $rows.Add('FILE' + "`t" + $err.Count)
      $ids = New-Object 'System.Collections.Generic.Dictionary[object,int]'
      foreach ($n in $ast.FindAll({ $true }, $true)) {
        $p = if ($n.Parent) { $ids[$n.Parent] } else { -1 }
        $ids[$n] = $ids.Count
        $kind = $n.GetType().Name
        $i = switch ($kind) {
          'CommandAst' { "$($n.InvocationOperator)" }
          'CommandParameterAst' { $n.ParameterName }
          'ParameterAst' { "$($n.StaticType)|$($n.Name.VariablePath.UserPath)" }
          'VariableExpressionAst' { $n.VariablePath.UserPath }
          'StringConstantExpressionAst' { $n.Value }
          'FileRedirectionAst' { "$($n.FromStream)" }
          'MergingRedirectionAst' { "$($n.FromStream)" }
          default { '' }
        }
        $rows.Add((@($p, $kind, $n.Extent.StartOffset, $n.Extent.EndOffset, $n.Extent.StartLineNumber, [Uri]::EscapeDataString("$i")) -join "`t"))
      }
    }
    [IO.File]::WriteAllLines($Out, $rows)
    ''';

  SERVE_PS1 = '''
    param([string]$Exe, [string]$Db)
    $req = '#REQUEST#'
    $o = $req | & { $ErrorActionPreference = 'Continue'; #FORWARD#& $Exe serve --db $Db 2>$null } | Out-String
    'CTL-OUT [' + $o.Trim() + ']'
    ''';

  SHAPES_PS1 = '''
    $ErrorActionPreference = 'Stop'
    try {
      $w = & { $ErrorActionPreference = 'Continue'; & cmd /c "echo out-line & echo err-line 1>&2" 2>&1 | ForEach-Object { "$_" } } | Out-String
      "WRAPPED-OK [" + (($w -split "`r?`n" | Where-Object { $_ }) -join '|') + "]"
    } catch { "WRAPPED-THREW" }
    try { $u = & cmd /c "echo err-line 1>&2" 2>&1; "UNWRAPPED-OK" } catch { "UNWRAPPED-THREW" }
    "JSON-FIXED " + @(('[]' | ConvertFrom-Json) | ForEach-Object { $_ }).Count + " " + @(('[{"a":1},{"a":2}]' | ConvertFrom-Json) | ForEach-Object { $_ }).Count
    "JSON-BARE " + @('[{"a":1},{"a":2}]' | ConvertFrom-Json).Count
    function One { return @([pscustomobject]@{ a = 1 }) }
    "COUNT-FIXED " + @(One).Count + " BARE [" + (One).Count + "]"
    $err = Join-Path $PSScriptRoot 'b3.txt'
    $o3 = & { $ErrorActionPreference = 'Continue'; $dlErrFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($err); [IO.File]::WriteAllText($dlErrFile, ''); & cmd /c "echo o1& echo e1 1>&2" 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { [IO.File]::AppendAllText($dlErrFile, "$_" + [Environment]::NewLine) } else { $_ } } }
    "ERRFILE-FIXED [" + ([IO.File]::ReadAllText($err) -replace "`r`n", '|') + "] OUT [" + ($o3 -join '|') + "]"
    $null = & { $ErrorActionPreference = 'Continue'; & cmd /c "echo e1 1>&2" 2>$err }
    "ERRFILE-BARE-HAS-RECORD-TEXT " + ([IO.File]::ReadAllText($err) -match 'CategoryInfo|NativeCommandError')
    $p4 = Start-Process cmd -ArgumentList '/c', 'ping -n 2 127.0.0.1 >nul & exit 3' -NoNewWindow -PassThru; $null = $p4.Handle
    $null = $p4.WaitForExit(30000)
    "EXIT-FIXED [" + $p4.ExitCode + "]"
    ''';

  { the control texts of the four scans: a line that must be found beside lines that must not }
  CONTROL_STDERR = '''
    $x = & $Exe index a --db b 2>&1
    & { $ErrorActionPreference = 'Continue'; & $Exe y 2>$null }
    ''';
  CONTROL_JSON = '''
    $a = @($o | ConvertFrom-Json)
    $b = $o | ConvertFrom-Json | Where-Object { $_ }
    $c = $o | ConvertFrom-Json | ForEach-Object { $_ }
    $d = $o | ConvertFrom-Json -NoEnumerate
    ''';
  CONTROL_HANDLE = '''
    $p = Start-Process cmd -PassThru
    $q = Start-Process cmd -PassThru; $null = $q.Handle
    ''';
  CONTROL_INPUT = '''
    $a = $r | & { $ErrorActionPreference = 'Continue'; & $Exe serve 2>$null }
    $b = $r | & { $ErrorActionPreference = 'Continue'; $input | & $Exe serve 2>$null }
    $c = & { $ErrorActionPreference = 'Continue'; & $Exe lint x 2>$null }
    ''';

function TPsTree.TextOf(pNode: Integer): string;
begin
  Result:= Text.Substring(Nodes[pNode].StartAt, Nodes[pNode].EndAt - Nodes[pNode].StartAt);
end;

function TPsTree.Kids(pNode: Integer): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= pNode + 1 to High(Nodes) do
    if Nodes[I].Parent = pNode then
      Result:= Result + [I];
end;

{ The name of a command that is written out; empty for a call through a variable and for other nodes. }
function TPsTree.CommandName(pNode: Integer): string;
begin
  Result:= '';
  if Nodes[pNode].Kind <> K_COMMAND then
    Exit;
  var Parts: TArray<Integer>:= Kids(pNode);
  if (Parts <> nil) and (Nodes[Parts[0]].Kind = K_STRING) then
    Result:= Nodes[Parts[0]].Info;
end;

function TPsTree.Where_(pNode: Integer): string;
begin
  Result:= 'line ' + IntToStr(Nodes[pNode].Line) + ': ' + TextOf(pNode);
end;

function TPsTree.IsWrap(pNode: Integer): Boolean;
begin
  Result:= (Nodes[pNode].Kind = K_BLOCK) and TextOf(pNode).StartsWith(WRAP_HEAD);
end;

{ Variables that hold a script block: parameters of that type and assignments of a block. }
function TPsTree.BlockVariables: TArray<string>;
const
  BLOCK_TYPE = 'scriptblock|';
begin
  Result:= nil;
  for var I: Integer:= 0 to High(Nodes) do
    if Nodes[I].Kind = 'ParameterAst' then
    begin
      if Nodes[I].Info.StartsWith(BLOCK_TYPE, True) or Nodes[I].Info.StartsWith('System.Management.Automation.' + BLOCK_TYPE, True) then
        Result:= Result + [Nodes[I].Info.Substring(Nodes[I].Info.IndexOf('|') + 1)];
    end
    else if Nodes[I].Kind = K_ASSIGN then
    begin
      var Sides: TArray<Integer>:= Kids(I);
      if (Length(Sides) > 1) and (Nodes[Sides[0]].Kind = K_VARIABLE) and TextOf(Sides[1]).TrimLeft.StartsWith('{') then
        Result:= Result + [Nodes[Sides[0]].Info];
    end;
end;

function HasName(const pNames: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var N: string in pNames do
    if SameText(N, pName) then
      Exit(True);
end;

{ Native calls with a redirected stderr outside the wrap. Not native: a dot call, a script block, a variable that holds one, a bare
  command that is no known program. }
function FindUnwrapped(const pTree: TPsTree): TArray<string>;
begin
  Result:= nil;
  var Blocks: TArray<string>:= pTree.BlockVariables;
  for var I: Integer:= 0 to High(pTree.Nodes) do
  begin
    if pTree.Nodes[I].Kind <> K_COMMAND then
      Continue;
    var Parts: TArray<Integer>:= pTree.Kids(I);
    var Redirected: Boolean:= False;
    for var P: Integer in Parts do
      if pTree.Nodes[P].Kind.EndsWith('RedirectionAst') and ((pTree.Nodes[P].Info = 'Error') or (pTree.Nodes[P].Info = 'All')) then
        Redirected:= True;
    if not Redirected or (pTree.Nodes[I].Info = 'Dot') then
      Continue;
    var First: TPsNode:= pTree.Nodes[Parts[0]];
    if pTree.Nodes[I].Info = 'Unknown' then
    begin
      if (First.Kind <> K_STRING) or not TPsSubject.Match(First.Info, BARE_NATIVE) then
        Continue;
    end
    else if (First.Kind = K_BLOCK) or ((First.Kind = K_VARIABLE) and HasName(Blocks, First.Info)) then
      Continue;
    var Outer: Integer:= pTree.Nodes[I].Parent;
    while (Outer >= 0) and (pTree.Nodes[Outer].Kind <> K_BLOCK) do
      Outer:= pTree.Nodes[Outer].Parent;
    if (Outer < 0) or not pTree.IsWrap(Outer) then
      Result:= Result + [pTree.Where_(I)];
  end;
end;

{ ConvertFrom-Json that is neither followed by the ForEach-Object that enumerates nor says -NoEnumerate. }
function FindJsonArrayWrap(const pTree: TPsTree): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pTree.Nodes) do
  begin
    if pTree.Nodes[I].Kind <> K_PIPELINE then
      Continue;
    var Steps: TArray<Integer>:= pTree.Kids(I);
    for var S: Integer:= 0 to High(Steps) do
      if SameText(pTree.CommandName(Steps[S]), 'ConvertFrom-Json') and not TPsSubject.Match(pTree.TextOf(Steps[S]), '-NoEnumerate') and
        not ((S < High(Steps)) and TPsSubject.Match(pTree.TextOf(Steps[S + 1]), '^ForEach-Object\s*\{\s*\$_\s*\}$')) then
        Result:= Result + ['line ' + IntToStr(pTree.Nodes[Steps[S]].Line) + ': ' + pTree.TextOf(I)];
  end;
end;

{ $p = Start-Process ... -PassThru as a statement of its own, without $null = $p.Handle right behind it. }
function FindUncachedHandle(const pTree: TPsTree): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pTree.Nodes) do
  begin
    if pTree.Nodes[I].Kind <> K_ASSIGN then
      Continue;
    var Sides: TArray<Integer>:= pTree.Kids(I);
    if (Length(Sides) < 2) or (pTree.Nodes[Sides[0]].Kind <> K_VARIABLE) or (pTree.Nodes[Sides[1]].Kind <> K_PIPELINE) then
      Continue;
    var Call: Integer:= pTree.Kids(Sides[1])[0];
    if not SameText(pTree.CommandName(Call), 'Start-Process') then
      Continue;
    var PassThru: Boolean:= False;
    for var P: Integer in pTree.Kids(Call) do
      if (pTree.Nodes[P].Kind = 'CommandParameterAst') and SameText(pTree.Nodes[P].Info, 'PassThru') then
        PassThru:= True;
    var Holder: string:= pTree.Nodes[pTree.Nodes[I].Parent].Kind;
    if not PassThru or ((Holder <> 'StatementBlockAst') and (Holder <> 'NamedBlockAst')) then
      Continue;
    var Name: string:= pTree.TextOf(Sides[0]);
    if not TPsSubject.Match(pTree.Text.Substring(pTree.Nodes[I].EndAt, HANDLE_REACH), '^\s*;?\s*\$null\s*=\s*' + TRegEx.Escape(Name) + '\.Handle') then
      Result:= Result + ['line ' + IntToStr(pTree.Nodes[I].Line) + ': ' + Name + ' = Start-Process ... -PassThru'];
  end;
end;

{ A wrap that stands behind a pipe and whose last statement does not start with $input. }
function FindUnforwardedPipe(const pTree: TPsTree): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pTree.Nodes) do
  begin
    if not pTree.IsWrap(I) then
      Continue;
    var Call: Integer:= pTree.Nodes[I].Parent;
    if (pTree.Nodes[Call].Kind <> K_COMMAND) or (pTree.Nodes[Call].Info <> 'Ampersand') then
      Continue;
    var Pipe: Integer:= pTree.Nodes[Call].Parent;
    if (pTree.Nodes[Pipe].Kind <> K_PIPELINE) or (pTree.Kids(Pipe)[0] = Call) then
      Continue;
    var Block: TArray<Integer>:= pTree.Kids(pTree.Kids(I)[0]);   { the script block, then its (end) block }
    var Statements: TArray<Integer>:= pTree.Kids(Block[High(Block)]);
    var Last: Integer:= Statements[High(Statements)];
    if (pTree.Nodes[Last].Kind = K_PIPELINE) and (pTree.TextOf(pTree.Kids(Last)[0]) = '$input') then
      Continue;
    Result:= Result + ['line ' + IntToStr(pTree.Nodes[I].Line) + ': ' + pTree.TextOf(Pipe)];
  end;
end;

function ReadLatin1(const pPath: string): string;
begin
  var Enc: TEncoding:= TEncoding.GetEncoding(LATIN1);
  try
    Result:= Enc.GetString(TFile.ReadAllBytes(pPath));
  finally
    Enc.Free;
  end;
end;

{ The trees of pFiles, by one PowerShell child. }
function ReadTrees(const pWork: string; const pFiles: TArray<string>): TArray<TPsTree>;
const
  F_PARENT = 0;
  F_KIND = 1;
  F_START = 2;
  F_END = 3;
  F_LINE = 4;
  F_INFO = 5;
begin
  Result:= nil;
  var Script: string:= TPath.Combine(pWork, 'tree.ps1');
  var List: string:= TPath.Combine(pWork, 'files.txt');
  var Rows: string:= TPath.Combine(pWork, 'tree.tsv');
  TDLWorkDir.WriteAsciiCrlf(Script, TREE_PS1);
  TFile.WriteAllLines(List, pFiles);
  var R: TDLProcResult:= PsfRunScript(PsfPwshExe, Script, ['-List', List, '-Out', Rows], pWork);
  if R.ExitCode <> 0 then
    raise EInvalidOpException.Create('the scripts under tests\ could not be parsed: ' + R.Both);
  for var Line: string in TFile.ReadAllLines(Rows) do
  begin
    var F: TArray<string>:= Line.Split([#9]);
    if F[0] = 'FILE' then
    begin
      var Tree: TPsTree:= Default(TPsTree);
      Tree.Text:= ReadLatin1(pFiles[Length(Result)]);
      Tree.Broken:= F[1] <> '0';
      Result:= Result + [Tree];
      Continue;
    end;
    var N: TPsNode;
    N.Parent:= StrToInt(F[F_PARENT]);
    N.Kind:= F[F_KIND];
    N.StartAt:= StrToInt(F[F_START]);
    N.EndAt:= StrToInt(F[F_END]);
    N.Line:= StrToInt(F[F_LINE]);
    N.Info:= TNetEncoding.URL.Decode(F[F_INFO].Replace('+', '%2B'));
    Result[High(Result)].Nodes:= Result[High(Result)].Nodes + [N];
  end;
end;

function ScanOf(const pTree: TPsTree; const pScan: TPsScan): TArray<string>;
begin
  if pTree.Broken then
    Result:= [PARSE_ERROR]
  else
    Result:= pScan(pTree);
end;

procedure TDLPz29Ps5StderrTest.CheckScans;
type
  TScanRow = record
    IdTree: string;
    IdControl: string;
    Control: string;
    Lines: TArray<Integer>;
    Scan: TPsScan;
  end;

  function Row(const pIdTree, pIdControl, pControl: string; const pLines: TArray<Integer>; const pScan: TPsScan): TScanRow;
  begin
    Result.IdTree:= pIdTree;
    Result.IdControl:= pIdControl;
    Result.Control:= pControl;
    Result.Lines:= pLines;
    Result.Scan:= pScan;
  end;

const
  SHOWN = 10;
begin
  var Scans: TArray<TScanRow>:= [Row(ID_G, ID_GC, CONTROL_STDERR, TArray<Integer>.Create(1), FindUnwrapped), Row(ID_G2, ID_G2C, CONTROL_JSON, TArray<Integer>.Create(1, 2), FindJsonArrayWrap),
    Row(ID_G4, ID_G4C, CONTROL_HANDLE, TArray<Integer>.Create(1), FindUncachedHandle), Row(ID_G5, ID_G5C, CONTROL_INPUT, TArray<Integer>.Create(1), FindUnforwardedPipe)];
  var Files: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('tests'), '*.ps1', TSearchOption.soAllDirectories);
  var Own: Integer:= Length(Files);
  for var S: TScanRow in Scans do
  begin
    var F: string:= TPath.Combine(FWork, 'control' + IntToStr(Length(Files)) + '.ps1');
    TDLWorkDir.WriteAsciiCrlf(F, S.Control);
    Files:= Files + [F];
  end;
  var Trees: TArray<TPsTree>:= ReadTrees(FWork, Files);
  for var I: Integer:= 0 to High(Scans) do
  begin
    var Bad: TArray<string>:= nil;
    for var T: Integer:= 0 to Own - 1 do
      for var Hit: string in ScanOf(Trees[T], Scans[I].Scan) do
        if Length(Bad) < SHOWN then
          Bad:= Bad + [Files[T] + ' ' + Hit];
    FRec.Add(Scans[I].IdTree, Bad = nil, IntToStr(Own) + ' scripts: ' + string.Join(' | ', Bad));
    var Hits: TArray<string>:= ScanOf(Trees[Own + I], Scans[I].Scan);
    var Ok: Boolean:= Length(Hits) = Length(Scans[I].Lines);
    for var L: Integer:= 0 to High(Hits) do
      Ok:= Ok and Hits[L].StartsWith('line ' + IntToStr(Scans[I].Lines[L]) + ':');
    FRec.Add(Scans[I].IdControl, Ok, string.Join(' | ', Hits));
  end;
end;

{ A request piped through the wrap into serve; the control loses it because it reads the empty stdin of the child instead. }
procedure TDLPz29Ps5StderrTest.CheckServe;
const
  UNIT_TEXT = 'unit U1;'#13#10#13#10'interface'#13#10#13#10'procedure P;'#13#10#13#10'implementation'#13#10#13#10'procedure P;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
begin
  var Src: string:= TPath.Combine(FWork, 's5');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'U1.pas'), UNIT_TEXT, TEncoding.ASCII);
  var Db: string:= TPath.Combine(FWork, 's5.sqlite');
  TDLProcess.Run(TDLPaths.EngineExe, ['index', Src, '--db', Db], FWork);
  for var Forward: Boolean in TArray<Boolean>.Create(True, False) do
  begin
    var Script: string:= TPath.Combine(FWork, 'serve' + BoolToStr(Forward, True) + '.ps1');
    TDLWorkDir.WriteAsciiCrlf(Script, SERVE_PS1.Replace('#REQUEST#', REQUEST).Replace('#FORWARD#', if Forward then '$input | ' else ''));
    var R: TDLProcResult:= PsfRunScript(PsfPwshExe, Script, ['-Exe', TDLPaths.EngineExe, '-Db', Db], FWork);
    var Answered_: Boolean:= TPsSubject.Match(R.StdOut, ANSWERED);
    if Forward then
      FRec.Add(ID_S5, Answered_, R.Both)
    else
      FRec.Add(ID_S5C, TPsSubject.Match(R.StdOut, 'CTL-OUT \[') and not Answered_, R.Both);
  end;
end;

procedure TDLPz29Ps5StderrTest.CheckShapes;
const
  SKIPPED = 'SKIP B/BC powershell.exe not present on this machine';
begin
  if PsfPs51Exe = '' then
  begin
    for var Id: string in [ID_B, ID_BC, ID_B2, ID_B2C, ID_B3, ID_B3C, ID_B4] do
      FRec.Add(Id, True, SKIPPED);
    Exit;
  end;
  var Script: string:= TPath.Combine(FWork, 'shapes.ps1');
  TDLWorkDir.WriteAsciiCrlf(Script, SHAPES_PS1);
  var T: string:= PsfRunScript(PsfPs51Exe, Script, [], FWork).StdOut;
  FRec.Add(ID_B, TPsSubject.Match(T, 'WRAPPED-OK \[(out-line \|err-line|err-line \|out-line) \]'), T);
  FRec.Add(ID_BC, TPsSubject.Match(T, 'UNWRAPPED-THREW'), T);
  FRec.Add(ID_B2, TPsSubject.Match(T, 'JSON-FIXED 0 2') and TPsSubject.Match(T, 'COUNT-FIXED 1 '), T);
  FRec.Add(ID_B2C, TPsSubject.Match(T, 'JSON-BARE 1') and TPsSubject.Match(T, 'BARE \[\]'), T);
  FRec.Add(ID_B3, TPsSubject.Match(T, 'ERRFILE-FIXED \[e1 ?\|\] OUT \[o1\]'), T);
  FRec.Add(ID_B3C, TPsSubject.Match(T, 'ERRFILE-BARE-HAS-RECORD-TEXT True'), T);
  FRec.Add(ID_B4, TPsSubject.Match(T, 'EXIT-FIXED \[3\]'), T);
end;

procedure TDLPz29Ps5StderrTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FWork:= TDLWorkDir.New('pz29ps5');
  try
    CheckScans;
    CheckServe;
    CheckShapes;
  finally
    TDLWorkDir.Drop(FWork);
  end;
end;

procedure TDLPz29Ps5StderrTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPz29Ps5StderrTest.Pz29Ps5StderrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Pz29Ps5StderrCheck', [ID_G, ID_GC, ID_G2, ID_G2C, ID_G4, ID_G4C, ID_G5, ID_G5C, ID_S5, ID_S5C, ID_B, ID_BC, ID_B2, ID_B2C, ID_B3, ID_B3C, ID_B4]);
  TDUnitX.RegisterTestFixture(TDLPz29Ps5StderrTest);

end.
