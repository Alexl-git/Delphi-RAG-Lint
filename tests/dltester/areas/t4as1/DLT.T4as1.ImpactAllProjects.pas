unit DLT.T4as1.ImpactAllProjects;

/// <summary>Twin of run_impact_all_projects.ps1: `impact --all-projects` answers over every manifest database, implementors included, with a row for each section that could not answer (not-indexed, unreadable, stale), never silently short; the library section carries no caller keys; --all-projects with --db is refused; the plain verb keeps its shape; docs do not over-promise.</summary>
/// <remarks>Same 41 checks as the runner (J, A, C, D, L, T, M, N, X, R, S, P, U ids, W1/W2 per doc page). The engine is a PRIVATE COPY under the scratch folder with its own drag-lint.json (the runner's eng\; the lane engine dir is never written), SPAWNED, cwd = the scratch folder. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_impact_all_projects.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1ImpactAllProjectsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ImpactAllCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4as1.Common;

type
  /// <summary>The engine copy of one run and its scratch folder.</summary>
  TXi = record
    Fx: TC4Fx;
    Eng: string;
    Exe: string;
    LastExit: Integer;
    function Run(const pArgs: array of string): string;
    function Json(const pArgs: array of string): TJSONValue;
    procedure Manifest(const pNames: array of string);
  end;

function TXi.Run(const pArgs: array of string): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(Exe, pArgs, Fx.Work, 180000);  // dl:ok large-magic-number@0562, magic-literal@0562 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
  LastExit:= R.ExitCode;
  Result:= R.StdOut;
end;

function TXi.Json(const pArgs: array of string): TJSONValue;
begin
  var A: TArray<string>:= nil;
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--format', 'json'];
  var Raw: string:= Run(A);
  var B: Integer:= Raw.IndexOf('{');
  Result:= (if B < 0 then nil else TJSONObject.ParseJSONValue(Raw.Substring(B)));
end;

procedure TXi.Manifest(const pNames: array of string);
begin
  var J: string:= Fx.Work.Replace('\', '\\');
  var Secs: string:= '';
  for var N: string in pNames do
  begin
    if Secs <> '' then
      Secs:= Secs + ','#13#10;  // dl:ok concat-in-loop@67ee -- REVIEWED 2026-12-06 DTEST4A: a handful of short strings for a failure message or fixture text, not a hot path
    if N = 'LIB' then
      Secs:= Secs + '  { "name": "LIB", "source": "registry-libraries", "platforms": ["Win64"], "include": ["' + J + '\\lib"], "db": "' + J + '\\LIB.sqlite" }'
    else if N = 'BAD' then
      Secs:= Secs + '  { "name": "BAD", "include": ["' + J + '\\D\\D.dpr"], "db": "' + J + '\\BAD.sqlite" }'  // dl:ok hardcoded-absolute-path@8c82 -- REVIEWED 2026-12-06 DTEST4A: JSON text of the fixture manifest holding the scratch folder, not a file-system path used by the twin
    else
      Secs:= Secs + '  { "name": "' + N + '", "include": ["' + J + '\\' + N + '\\' + N + '.dpr"], "db": "' + J + '\\' + N + '.sqlite" }';
  end;
  TFile.WriteAllText(TPath.Combine(Eng, 'drag-lint.json'), '{ "indexes": { "sections": ['#13#10 + Secs + #13#10']}}'#13#10, TEncoding.ASCII);
end;

/// <summary>The section row of a name.</summary>
function Sec(pDoc: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= nil;
  if pDoc = nil then
    Exit;
  var S: TJSONValue:= pDoc.FindValue('sections');
  if S is TJSONArray then
    for var E: TJSONValue in TJSONArray(S) do
      if C4Str(E, 'name') = pName then
        Exit(E);
end;

/// <summary>Implementor qualified names of a section, joined by comma.</summary>
function ImplNames(pRow: TJSONValue): string;
begin
  Result:= '';
  if pRow = nil then
    Exit;
  var I: TJSONValue:= pRow.FindValue('implementors');
  if I is TJSONArray then
    for var E: TJSONValue in TJSONArray(I) do
      Result:= Result + (if Result = '' then '' else ',') + C4Str(E, 'qname');
end;

/// <summary>Callers at depth 1 of a section.</summary>
function Callers1(pRow: TJSONValue): Integer;
begin
  Result:= 0;
  if pRow = nil then
    Exit;
  var L: TJSONValue:= pRow.FindValue('levels');
  if (L is TJSONArray) and (TJSONArray(L).Count > 0) then
    Result:= C4Int(TJSONArray(L).Items[0], 'callers');
end;

/// <summary>Whether a JSON object has a key.</summary>
function HasKey(pRow: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pRow is TJSONObject) and (TJSONObject(pRow).GetValue(pKey) <> nil);
end;

/// <summary>True when the JSON boolean at a key equals pWant (false when absent).</summary>
function BoolIs(pRow: TJSONValue; const pKey: string; pWant: Boolean): Boolean;
begin
  var V: TJSONValue:= (if pRow = nil then nil else pRow.FindValue(pKey));
  Result:= (V <> nil) and ((V is TJSONTrue) = pWant) and ((V is TJSONTrue) or (V is TJSONFalse));
end;

/// <summary>Count of entries of an array key.</summary>
function ArrCount(pRow: TJSONValue; const pKey: string): Integer;
begin
  var V: TJSONValue:= (if pRow = nil then nil else pRow.FindValue(pKey));
  Result:= (if V is TJSONArray then TJSONArray(V).Count else 0);
end;

/// <summary>Declarations rows with a section (and optionally a kind).</summary>
function DeclCount(pDoc: TJSONValue; const pSection, pKind: string): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= (if pDoc = nil then nil else pDoc.FindValue('declarations'));
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if (C4Str(E, 'section') = pSection) and ((pKind = '') or (C4Str(E, 'kind') = pKind)) then
        Inc(Result);
end;

/// <summary>Writes a source file (lines joined with CRLF).</summary>
procedure W(pFx: TC4Fx; const pName: string; const pLines: array of string);
begin
  pFx.Put(pName, TT4.Ln(pLines));
end;

procedure TDLT4as1ImpactAllProjectsTest.SetupFixture;  // dl:ok cyclomatic-complexity@0fcb -- REVIEWED 2026-12-06 DTEST4A: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var X: TXi;
  X.Fx:= TC4Fx.Create('t4as1impact');
  var Docs: TArray<TJSONValue>:= nil;
  try
    X.Eng:= X.Fx.P('eng');
    TDirectory.CreateDirectory(X.Eng);
    var EngDir: string:= ExtractFileDir(TT4.Exe);
    for var F: string in TDirectory.GetFiles(EngDir) do
      if SameText(ExtractFileName(F), 'drag-lint.exe') or SameText(ExtractFileExt(F), '.dll') or SameText(ExtractFileExt(F), '.castlib') then
        TFile.Copy(F, TPath.Combine(X.Eng, ExtractFileName(F)), True);
    if TDirectory.Exists(TPath.Combine(EngDir, 'rules')) then
      for var F: string in TDirectory.GetFiles(TPath.Combine(EngDir, 'rules'), '*', TSearchOption.soAllDirectories) do
      begin
        var Dst: string:= TPath.Combine(TPath.Combine(X.Eng, 'rules'), F.Substring(Length(TPath.Combine(EngDir, 'rules')) + 1));
        TDirectory.CreateDirectory(ExtractFileDir(Dst));
        TFile.Copy(F, Dst, True);
      end;
    X.Exe:= TPath.Combine(X.Eng, 'drag-lint.exe');

    W(X.Fx, 'shared\uShared.pas', ['unit uShared;', 'interface', 'type', '  IShared = interface [''{11111111-1111-1111-1111-111111111111}'']', '    procedure Ping;', '  end;',
      'procedure UseShared(const pS: IShared);', 'implementation', 'procedure UseShared(const pS: IShared);', 'begin', '  pS.Ping;', 'end;', 'end.']);
    for var P: string in ['A', 'B', 'C'] do
    begin
      var UsesList: string:= (if P = 'A' then 'uShared, uLibIntf' else 'uShared');
      var Lib: TArray<string>:= nil;
      var LibB: TArray<string>:= nil;
      if P = 'A' then
      begin
        Lib:= ['  TLibImpl = class(TInterfacedObject, ILibThing)', '  public', '    procedure Thing;', '  end;'];
        LibB:= ['procedure TLibImpl.Thing;', 'begin', 'end;', 'procedure AThing(const pT: ILibThing);', 'begin', '  pT.Thing;', 'end;'];
      end;
      var Src: TArray<string>:= ['unit u' + P + ';', 'interface', 'uses ' + UsesList + ';', 'type', '  T' + P + 'Impl = class(TInterfacedObject, IShared)', '  public', '    procedure Ping;', '  end;'];
      Src:= Src + Lib;
      Src:= Src + ['procedure Call' + P + ';', 'implementation', 'procedure T' + P + 'Impl.Ping;', 'begin', 'end;'];
      Src:= Src + LibB;
      Src:= Src + ['procedure Call' + P + ';', 'var', '  S: IShared;', 'begin', '  S:= T' + P + 'Impl.Create;', '  S.Ping;', '  UseShared(S);', 'end;', 'end.'];
      W(X.Fx, P + '\u' + P + '.pas', Src);
      W(X.Fx, P + '\' + P + '.dpr', ['program ' + P + ';', 'uses', '  uShared in ''..\shared\uShared.pas'',', '  u' + P + ' in ''u' + P + '.pas'';', 'begin', '  Call' + P + ';', 'end.']);
    end;
    W(X.Fx, 'D\uD.pas', ['unit uD;', 'interface', 'procedure Ping;', 'procedure DoD;', 'implementation', 'procedure Ping;', 'begin', 'end;', 'procedure DoD;', 'begin', '  Ping;', 'end;', 'end.']);
    W(X.Fx, 'D\D.dpr', ['program D;', 'uses', '  uD in ''uD.pas'';', 'begin', '  DoD;', 'end.']);
    W(X.Fx, 'lib\uLibIntf.pas', ['unit uLibIntf;', 'interface', 'type', '  ILibThing = interface [''{22222222-2222-2222-2222-222222222222}'']', '    procedure Thing;', '  end;',
      'procedure LibCaller(const pT: ILibThing);', 'implementation', 'procedure LibCaller(const pT: ILibThing);', 'begin', '  pT.Thing;', 'end;', 'end.']);

    X.Manifest(['A', 'B', 'C', 'D', 'BAD', 'LIB']);
    for var P: string in ['A', 'B', 'D'] do
      X.Run(['index', '--project', X.Fx.P(P + '\' + P + '.dpr'), '--db', X.Fx.P(P + '.sqlite')]);
    X.Run(['index', X.Fx.P('lib'), '--db', X.Fx.P('LIB.sqlite')]);
    var Junk: TBytes:= nil;
    SetLength(Junk, 4096);  // dl:ok magic-literal@eecf -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FillChar(Junk[0], 4096, $5A);  // dl:ok magic-literal@e99c -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    TFile.WriteAllBytes(X.Fx.P('BAD.sqlite'), Junk);

    var Doc: TJSONValue:= X.Json(['impact', '--qname', 'uShared.IShared.Ping', '--all-projects']);
    Docs:= Docs + [Doc];
    FRec.Add('J1 --all-projects answers JSON with sections[]', (Doc <> nil) and (ArrCount(Doc, 'sections') > 0), 'exit=' + IntToStr(X.LastExit));
    FRec.Add('J2 exit 0: the target was found', X.LastExit = 0, 'exit=' + IntToStr(X.LastExit));
    var A: TJSONValue:= Sec(Doc, 'A');
    var B: TJSONValue:= Sec(Doc, 'B');
    var C: TJSONValue:= Sec(Doc, 'C');
    var D: TJSONValue:= Sec(Doc, 'D');
    var Bad: TJSONValue:= Sec(Doc, 'BAD');
    var L: TJSONValue:= Sec(Doc, 'LIB');
    FRec.Add('A1 project A counts callers', Callers1(A) >= 1, 'callers=' + IntToStr(Callers1(A)));
    FRec.Add('A2 project B counts callers (a second DB was really asked)', Callers1(B) >= 1, 'callers=' + IntToStr(Callers1(B)));
    FRec.Add('A3 A lists its implementor', TRegEx.IsMatch(ImplNames(A), 'uA\.TAImpl\.Ping'), ImplNames(A));
    FRec.Add('A4 B lists its implementor', TRegEx.IsMatch(ImplNames(B), 'uB\.TBImpl\.Ping'), ImplNames(B));
    FRec.Add('A5 B does not list A''s implementor (each DB answers for itself)', not ImplNames(B).Contains('TAImpl'), ImplNames(B));
    FRec.Add('C1 C, never built, is a not-indexed row', (C <> nil) and (C4Str(C, 'state') = 'not-indexed'), C4Str(C, 'state'));
    FRec.Add('C2 ... naming its database and the command that indexes it', (C <> nil) and TRegEx.IsMatch(C4Str(C, 'db'), 'C\.sqlite') and TRegEx.IsMatch(C4Str(C, 'repair'), 'index --all --only C\b'), C4Str(C, 'repair'));
    FRec.Add('C3 BAD, a junk file, is an unreadable row with a reason', (Bad <> nil) and (C4Str(Bad, 'state') = 'unreadable') and (C4Str(Bad, 'reason') <> ''), C4Str(Bad, 'state'));
    FRec.Add('C4 complete=false while a section did not answer', BoolIs(Doc, 'complete', False));
    FRec.Add('D1 D cannot see the target: declared=false, no levels', (D <> nil) and BoolIs(D, 'target_declared', False) and (ArrCount(D, 'levels') = 0));
    FRec.Add('D2 ... and its own Ping is counted as by-name, not added', (D <> nil) and (C4Int(D, 'by_name_refs') >= 1), 'by_name_refs=' + IntToStr(C4Int(D, 'by_name_refs')));
    FRec.Add('L1 the library row carries no caller keys at all (authority rule)', (L <> nil) and not HasKey(L, 'levels') and not HasKey(L, 'implementors'));
    FRec.Add('L2 declarations come from the DBs that hold the unit', (DeclCount(Doc, 'A', '') >= 1) and (DeclCount(Doc, 'LIB', '') = 0));

    Doc:= X.Json(['impact', '--qname', 'uShared.IShared', '--all-projects']);
    Docs:= Docs + [Doc];
    FRec.Add('T1 an interface TYPE lists the implementing classes per DB', TRegEx.IsMatch(ImplNames(Sec(Doc, 'A')), 'uA\.TAImpl') and TRegEx.IsMatch(ImplNames(Sec(Doc, 'B')), 'uB\.TBImpl'),
      ImplNames(Sec(Doc, 'A')) + ' / ' + ImplNames(Sec(Doc, 'B')));

    Doc:= X.Json(['impact', '--qname', 'uLibIntf.ILibThing.Thing', '--all-projects']);
    Docs:= Docs + [Doc];
    A:= Sec(Doc, 'A');
    B:= Sec(Doc, 'B');
    L:= Sec(Doc, 'LIB');
    FRec.Add('M1 the library answers the declaration', (DeclCount(Doc, 'LIB', 'library') >= 1) and BoolIs(L, 'target_declared', True));
    FRec.Add('M2 the library''s own LibCaller is not counted', not HasKey(L, 'levels'));
    FRec.Add('M3 project A, which sees it through the library, counts its caller', (Callers1(A) >= 1) and BoolIs(A, 'target_declared', False), 'callers=' + IntToStr(Callers1(A)));
    var ByName: Integer:= 0;
    if A <> nil then  // dl:ok collapsible-if@9156 -- REVIEWED 2026-12-06 DTEST4A: the nested if mirrors the runner step by step; collapsing would blur the check it transcribes
      if A.FindValue('implementors') is TJSONArray then
        for var E: TJSONValue in TJSONArray(A.FindValue('implementors')) do
          if TRegEx.IsMatch(C4Str(E, 'qname'), 'uA\.TLibImpl') and (C4Str(E, 'edge') = 'by-name') then
            Inc(ByName);
    FRec.Add('M4 ... and finds its implementor by the interface name, tagged by-name', ByName = 1, ImplNames(A));
    FRec.Add('M5 B, which never names ILibThing, has no implementor', ImplNames(B) = '', ImplNames(B));

    Doc:= X.Json(['impact', '--qname', 'uNoSuch.TNope.Zap', '--all-projects']);
    Docs:= Docs + [Doc];
    FRec.Add('N1 a symbol nowhere: exit 1, found=false', (X.LastExit = 1) and BoolIs(Doc, 'found', False), 'exit=' + IntToStr(X.LastExit));
    var Txt: string:= X.Run(['impact', '--qname', 'uShared.IShared.Ping', '--all-projects']);
    FRec.Add('X1 text names the unindexed project on its own line', TRegEx.IsMatch(Txt, '(?m)^\s+C \[project\] .*NOT INDEXED'));
    FRec.Add('X2 text ends in a coverage line saying INCOMPLETE', TRegEx.IsMatch(Txt, '(?m)^Coverage: \d+ of 6 .*INCOMPLETE'));
    FRec.Add('X3 text says what it cannot see', Txt.Contains('manifest does not name'));
    FRec.Add('X4 the unreadable row is on a line too', TRegEx.IsMatch(Txt, '(?m)^\s+BAD \[project\] .*UNREADABLE'));
    FRec.Add('X5 a section with nothing to say shares one line, and is still named', TRegEx.IsMatch(Txt, '(?m)^\s+no declaration, no reference: .*\bLIB\b'));
    FRec.Add('X6 ... while a section with an answer keeps its block', TRegEx.IsMatch(Txt, '(?m)^\s+A \[project\] ') and TRegEx.IsMatch(Txt, '(?m)^\s+Depth 1:'));

    X.Run(['impact', '--qname', 'uShared.IShared.Ping', '--all-projects', '--db', X.Fx.P('A.sqlite')]);
    FRec.Add('R1 --all-projects with --db is refused, exit 2', X.LastExit = 2, 'exit=' + IntToStr(X.LastExit));
    var Plain: TJSONValue:= X.Json(['impact', '--qname', 'uShared.IShared.Ping', '--db', X.Fx.P('A.sqlite')]);
    Docs:= Docs + [Plain];
    FRec.Add('R2 without the flag: one DB, no sections key', (Plain <> nil) and not HasKey(Plain, 'sections') and (ArrCount(Plain, 'levels') > 0));
    Docs:= Docs + [X.Json(['impact', '--qname', 'uShared.IShared.Ping', '--all-projects', '--depth', '0'])];
    FRec.Add('R3 depth 0 returns nothing, exit 1, as the plain verb does', X.LastExit = 1, 'exit=' + IntToStr(X.LastExit));

    var UB: string:= X.Fx.P('B\uB.pas');
    TFile.AppendAllText(UB, '// edited after indexing'#13#10, TEncoding.ASCII);
    TFile.SetLastWriteTime(UB, Now + 5 / 1440);  // dl:ok large-magic-number@967d, magic-literal@967d -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    X.Manifest(['A', 'B', 'D', 'LIB']);
    Doc:= X.Json(['impact', '--qname', 'uShared.IShared.Ping', '--all-projects']);
    Docs:= Docs + [Doc];
    FRec.Add('S1 B, edited after indexing, answers but says stale_files', (C4Str(Sec(Doc, 'B'), 'state') = 'answered') and (C4Int(Sec(Doc, 'B'), 'stale_files') >= 1), 'stale_files=' + IntToStr(C4Int(Sec(Doc, 'B'), 'stale_files')));
    FRec.Add('S2 ... which alone makes complete=false, and names the repair', BoolIs(Doc, 'complete', False) and TRegEx.IsMatch(C4Str(Sec(Doc, 'B'), 'repair'), '--only B\b'), C4Str(Sec(Doc, 'B'), 'repair'));

    X.Run(['index', '--project', X.Fx.P('B\B.dpr'), '--db', X.Fx.P('B.sqlite')]);
    X.Run(['index', '--project', X.Fx.P('C\C.dpr'), '--db', X.Fx.P('C.sqlite')]);
    X.Manifest(['A', 'B', 'C', 'D', 'LIB']);
    Doc:= X.Json(['impact', '--qname', 'uShared.IShared.Ping', '--all-projects']);
    Docs:= Docs + [Doc];
    FRec.Add('P1 every section current: complete=true', BoolIs(Doc, 'complete', True));
    FRec.Add('P2 ... and C, now built, answers with its implementor', TRegEx.IsMatch(ImplNames(Sec(Doc, 'C')), 'uC\.TCImpl\.Ping'), ImplNames(Sec(Doc, 'C')));
    Txt:= X.Run(['impact', '--qname', 'uShared.IShared.Ping', '--all-projects']);
    FRec.Add('P3 text: no INCOMPLETE and no NOT INDEXED', not Txt.Contains('INCOMPLETE') and not Txt.Contains('NOT INDEXED'));

    var J: string:= X.Fx.Work.Replace('\', '\\');
    TFile.WriteAllText(TPath.Combine(X.Eng, 'drag-lint.json'), '{ "indexes": { "sections": ['#13#10'  { "name": "A", "include": ["' + J + '\\A\\A.dpr"], "db": "' + J + '\\A.sqlite" },'#13#10 +  // dl:ok hardcoded-absolute-path@5a57 -- REVIEWED 2026-12-06 DTEST4A: JSON text of the fixture manifest holding the scratch folder, not a file-system path used by the twin
      '  { "name": "A2", "include": ["' + J + '\\A\\A.dpr"], "db": "' + J + '\\A.sqlite" }'#13#10']}}'#13#10, TEncoding.ASCII);  // dl:ok hardcoded-absolute-path@2ef4 -- REVIEWED 2026-12-06 DTEST4A: JSON text of the fixture manifest holding the scratch folder, not a file-system path used by the twin
    Doc:= X.Json(['impact', '--qname', 'uShared.IShared.Ping', '--all-projects']);
    Docs:= Docs + [Doc];
    var Secs: TJSONValue:= (if Doc = nil then nil else Doc.FindValue('sections'));
    FRec.Add('U1 two sections sharing a DB are one row naming both', (Secs is TJSONArray) and (TJSONArray(Secs).Count = 1) and (C4Str(TJSONArray(Secs).Items[0], 'name') = 'A, A2'),
      (if Secs is TJSONArray then C4Str(TJSONArray(Secs).Items[0], 'name') else ''));

    for var Pg: string in ['docs\wiki\Impact-Blast-Radius-symbol.md', 'features\entries\impact-blast-radius-symbol.json'] do
    begin
      var T: string:= TFile.ReadAllText(TDLPaths.Repo(Pg), TEncoding.ASCII);
      FRec.Add('W1 ' + Pg + ' documents --all-projects', T.Contains('--all-projects'));
      FRec.Add('W2 ' + Pg + ' does not claim it is automatic', not TRegEx.IsMatch(T, '(?i)(completely|fully|entirely)\s+automatic'));
    end;
  finally
    for var Dc: TJSONValue in Docs do
      Dc.Free;
    X.Fx.Free;
  end;
end;

procedure TDLT4as1ImpactAllProjectsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1ImpactAllProjectsTest.T1ImpactAllCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function Ids: TArray<string>;
begin
  Result:= ['J1 --all-projects answers JSON with sections[]', 'J2 exit 0: the target was found', 'A1 project A counts callers', 'A2 project B counts callers (a second DB was really asked)',
    'A3 A lists its implementor', 'A4 B lists its implementor', 'A5 B does not list A''s implementor (each DB answers for itself)', 'C1 C, never built, is a not-indexed row',
    'C2 ... naming its database and the command that indexes it', 'C3 BAD, a junk file, is an unreadable row with a reason', 'C4 complete=false while a section did not answer',
    'D1 D cannot see the target: declared=false, no levels', 'D2 ... and its own Ping is counted as by-name, not added', 'L1 the library row carries no caller keys at all (authority rule)',
    'L2 declarations come from the DBs that hold the unit', 'T1 an interface TYPE lists the implementing classes per DB', 'M1 the library answers the declaration',
    'M2 the library''s own LibCaller is not counted', 'M3 project A, which sees it through the library, counts its caller', 'M4 ... and finds its implementor by the interface name, tagged by-name',
    'M5 B, which never names ILibThing, has no implementor', 'N1 a symbol nowhere: exit 1, found=false', 'X1 text names the unindexed project on its own line',
    'X2 text ends in a coverage line saying INCOMPLETE', 'X3 text says what it cannot see', 'X4 the unreadable row is on a line too',
    'X5 a section with nothing to say shares one line, and is still named', 'X6 ... while a section with an answer keeps its block', 'R1 --all-projects with --db is refused, exit 2',
    'R2 without the flag: one DB, no sections key', 'R3 depth 0 returns nothing, exit 1, as the plain verb does', 'S1 B, edited after indexing, answers but says stale_files',
    'S2 ... which alone makes complete=false, and names the repair', 'P1 every section current: complete=true', 'P2 ... and C, now built, answers with its implementor',
    'P3 text: no INCOMPLETE and no NOT INDEXED', 'U1 two sections sharing a DB are one row naming both'];
  for var Pg: string in ['docs\wiki\Impact-Blast-Radius-symbol.md', 'features\entries\impact-blast-radius-symbol.json'] do
    Result:= Result + ['W1 ' + Pg + ' documents --all-projects', 'W2 ' + Pg + ' does not claim it is automatic'];
end;

initialization
  TC4Registry.Add('T1ImpactAllCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4as1ImpactAllProjectsTest);

end.
