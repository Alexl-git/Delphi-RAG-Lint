unit DLT.T4fs13.ResolveDbsLibraryContract;

/// <summary>Twin of run_resolve_dbs_library_contract.ps1 (PLAN-SESSION-44 T10): `resolve-dbs --platform P` names exactly one library index that agrees with the manifest's outDir and tracks --platform; a --config that does not exist exits non-zero with no path and says why (C1..C4); the never-built NOTE advises a command that works (N0..N5): the section name after --only, --platform for the library only, the same --config, and the advice run with --dry-run exits 0.</summary>
/// <remarks>Twin of run_resolve_dbs_library_contract.ps1, check for check: 25 labels in the runner's order. The runner's hermetic engine never has a drag-lint.json beside it, so (like the runner) the twin takes a private engine COPY with a fixture manifest (outDir fixture-dbs, section Library for Win32 and Win64); the N section uses a second engine copy with its own manifest and runs the advice with --dry-run. Every run is a spawned engine in scratch folders; no real DB is read. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolve_dbs_library_contract.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13ResolveDbsLibraryContractTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ResolveDbsLibraryContractCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.T3s1.Common,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

type
  /// <summary>One resolve-dbs run: merged output, exit code, the non-blank lines.</summary>
  TResolve = record
    Out: string;
    Code: Integer;
    Lines: TArray<string>;
  end;

const
  LabManifest = 'the manifest beside the engine exists (precondition, named not assumed)';
  LabC1 = 'C1 a --config that does not exist exits NON-ZERO';
  LabC2 = 'C2 ... and emits no path at all (not a blank line, not an empty JSON entry)';
  LabC2b = 'C2b ... and says WHY, naming the path it could not find';
  LabC3 = 'C3 positive control: the same call with the REAL --config succeeds';
  LabC4 = 'C4 --json does not emit [""] for a missing config';
  LabN0 = 'N0 precondition: neither fixture DB exists';
  LabN3 = 'N3 the library advice carries --platform (a library section is per-platform)';
  LabN4 = 'N4 the project advice carries no --platform (a project section has none)';
  LabN5Advice = 'N5 with --config, the advice names P-Alt and carries the same --config';
  LabN5Exit = 'N5 ... and that command, run with --dry-run, exits 0';
  NoteRx = '^NOTE: .* has never been built -- run: ';
  RunSep = ' -- run: ';
  DryRun = '--dry-run';
  FixtureDpr = 'program Foo;'#13#10#13#10'begin'#13#10'end.'#13#10;

function PlatId(const pPlat, pTail: string): string;
begin
  Result:= pPlat + ' : ' + pTail;
end;

function IdOne(const pPlat: string): string;
begin
  Result:= PlatId(pPlat, 'resolve-dbs names exactly ONE library index');
end;

function IdAgree(const pPlat: string): string;
begin
  Result:= PlatId(pPlat, 'it agrees with <outDir>\library-' + pPlat + '.sqlite, which is what the plugin re-derives');
end;

function IdOther(const pPlat, pOther: string): string;
begin
  Result:= PlatId(pPlat, 'and does NOT name the ' + pOther + ' library (the answer tracks --platform)');
end;

function IdNote(const pTag, pDb: string): string;
begin
  Result:= pTag + ' a never-built NOTE names ' + pDb;
end;

function IdOnly(const pTag, pOnly: string): string;
begin
  Result:= pTag + ' ... and advises --only ' + pOnly + ' (the SECTION name, not the file name)';
end;

function IdStarts(const pTag: string): string;
begin
  Result:= pTag + ' ... which starts with the engine name';
end;

function IdDry(const pTag: string): string;
begin
  Result:= pTag + ' ... and that command, run with --dry-run, exits 0';
end;

/// <summary>The runners' RunResolve.</summary>
function RunResolve(const pExe, pCwd: string; const pArgs: array of string): TResolve;
begin
  var Args: TArray<string>:= ['resolve-dbs'];
  for var A: string in pArgs do
    Args:= Args + [A];
  Result.Out:= TH12.Both(pExe, Args, pCwd, Result.Code);
  Result.Lines:= nil;
  for var L: string in TH12.Lines(Result.Out) do
    if L.Trim <> '' then
      Result.Lines:= Result.Lines + [L];
end;

/// <summary>The runners' LibPaths: the library paths of an answer, listed or named in the never-built NOTE.</summary>
function LibPaths(const pLines: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var L: string in pLines do
  begin
    var M: TMatch:= TRegEx.Match(L, '^NOTE:\s+(\S*library-[^\s]*\.sqlite)\s+is configured in the manifest but has never been built', [roIgnoreCase]);
    if M.Success then
      Result:= Result + [M.Groups[1].Value]
    else if TH12.Match(L, 'library-.*\.sqlite$') then
      Result:= Result + [L.Trim];
  end;
end;

/// <summary>PowerShell Join-Path of a manifest outDir (kept as written) and a file name.</summary>
function JoinPath(const pDir, pName: string): string;
begin
  Result:= pDir.Replace('/', '\').TrimRight(['\']) + '\' + pName;
end;

/// <summary>The command of a never-built NOTE line: the text after ' -- run: ', trimmed.</summary>
function AdviceOf(const pLine: string): string;
begin
  var P: Integer:= pLine.IndexOf(RunSep);
  Result:= (if P < 0 then '' else pLine.Substring(P + RunSep.Length).Trim);
end;

/// <summary>The runners' advice argv: the command without its leading 'drag-lint ', split into quoted or bare words, plus --dry-run.</summary>
function AdviceArgv(const pCmd: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(TRegEx.Replace(pCmd, '^drag-lint\s+', '', [roIgnoreCase]), '"[^"]*"|\S+') do
    Result:= Result + [M.Value.Trim(['"'])];
  Result:= Result + [DryRun];
end;

/// <summary>The lines of pLines matching pPattern (PowerShell -match).</summary>
function Grep(const pLines: TArray<string>; const pPattern: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pLines do
    if TH12.Match(L, pPattern) then
      Result:= Result + [L];
end;

procedure TDLT4fs13ResolveDbsLibraryContractTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Root: string:= TDLWorkDir.New('t4fs13-resdbs');
  try
    var Neutral: string:= TPath.Combine(Root, 'neutral');
    TDirectory.CreateDirectory(Neutral);
    // The runner's fixture engine + manifest (a freshly linked engine has no manifest beside it).
    var FixOut: string:= TPath.Combine(Root, 'fixture-dbs').Replace('\', '/');
    var Manifest: string:= '{ "indexes": { "outDir": "' + FixOut + '", "sections": [ { "name": "Library", "source": "registry-libraries", "db": "library-{platform}.sqlite", "platforms": ["Win32", "Win64"], "include": ["' + Root.Replace('\', '/') + '"] } ] } }';
    var Exe: string:= TH12.NewEngine(TT3.Exe, TPath.Combine(Root, 'fixture-engine'), Manifest);
    var ManifestPath: string:= TPath.Combine(TPath.GetDirectoryName(Exe), 'drag-lint.json');

    FRec.Add(LabManifest, TFile.Exists(ManifestPath), ManifestPath);
    var Mf: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(ManifestPath));
    var OutDir: string;
    try
      OutDir:= (Mf as TJSONObject).GetValue<string>('indexes.outDir', '');
    finally
      Mf.Free;
    end;

    for var Plat: string in ['Win32', 'Win64'] do
    begin
      var R: TResolve:= RunResolve(Exe, Neutral, ['--platform', Plat]);
      var Libs: TArray<string>:= LibPaths(R.Lines);
      var Derived: string:= JoinPath(OutDir, 'library-' + Plat + '.sqlite');
      FRec.Add(IdOne(Plat), Length(Libs) = 1, 'got ' + string.Join(', ', Libs));
      FRec.Add(IdAgree(Plat), (Length(Libs) = 1) and SameText(Libs[0], Derived), 'engine=' + string.Join(',', Libs) + '  plugin-shape=' + Derived);
      var Other: string:= (if Plat = 'Win32' then 'Win64' else 'Win32');
      FRec.Add(IdOther(Plat, Other), (Length(Libs) = 1) and (not TH12.Match(Libs[0], 'library-' + Other + '\.sqlite$')), string.Join(',', Libs));
    end;

    var Missing: string:= TPath.Combine(Root, 'nosuch-manifest.json');
    var Bad: TResolve:= RunResolve(Exe, Neutral, ['--platform', 'Win32', '--config', Missing]);
    FRec.Add(LabC1, Bad.Code <> 0, 'exit=' + Bad.Code.ToString + ' out=[' + Bad.Out.Trim + ']');
    FRec.Add(LabC2, Length(Grep(Bad.Lines, '\.sqlite')) = 0, 'lines=' + string.Join(' | ', Bad.Lines));
    FRec.Add(LabC2b, TH12.Match(Bad.Out, 'config file not found'), Bad.Out);
    var Good: TResolve:= RunResolve(Exe, Neutral, ['--platform', 'Win32', '--config', ManifestPath]);
    FRec.Add(LabC3, (Good.Code = 0) and (Length(Grep(LibPaths(Good.Lines), 'library-Win32\.sqlite$')) = 1), 'exit=' + Good.Code.ToString + ' lines=' + Length(Good.Lines).ToString);
    var BadJson: TResolve:= RunResolve(Exe, Neutral, ['--platform', 'Win32', '--config', Missing, '--json']);
    FRec.Add(LabC4, not TH12.Match(BadJson.Out, '\[\s*""\s*\]'), BadJson.Out);

    // N: the never-built NOTE advises a command that works.
    var NRoot: string:= TPath.Combine(Root, 'note');
    var NProj: string:= TPath.Combine(NRoot, 'proj');
    TDirectory.CreateDirectory(NProj);
    var NMf: string:= '{ "settings": { "defaultPlatform": "Win64", "maxJobs": 1 }, "indexes": { "sections": [' +
      ' { "name": "P-Foo", "include": ["..\\proj\\Foo.dpr"] },' +
      ' { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win64"] } ] } }';
    var NExe: string:= TH12.NewEngine(TT3.Exe, TPath.Combine(NRoot, 'eng'), NMf);
    TH12.Ascii(TPath.Combine(NProj, 'Foo.dpr'), FixtureDpr);
    var NR: TResolve:= RunResolve(NExe, NRoot, ['--platform', 'win64']);
    var Notes: TArray<string>:= Grep(NR.Lines, NoteRx);
    var FooDb: string:= TPath.Combine(NProj, '_D-RAG\Foo.sqlite');
    FRec.Add(LabN0, (not TFile.Exists(FooDb)) and (Length(TDirectory.GetFiles(NRoot, '*.sqlite', TSearchOption.soAllDirectories)) = 0), FooDb);

    var Cases: TArray<TArray<string>>:= [['N1', '\library-Win64.sqlite', 'Library'], ['N2', '\proj\_D-RAG\Foo.sqlite', 'P-Foo']];
    for var C: TArray<string> in Cases do
    begin
      var Line: TArray<string>:= nil;
      for var N: string in Notes do
        if N.Contains(C[1]) then
          Line:= Line + [N];
      FRec.Add(IdNote(C[0], C[1]), Length(Line) = 1, NR.Out);
      if Length(Line) <> 1 then
        Continue;
      var Cmd: string:= AdviceOf(Line[0]);
      FRec.Add(IdOnly(C[0], C[2]), TH12.Match(Cmd, '--only ' + TRegEx.Escape(C[2]) + '(\s|$)'), Cmd);
      FRec.Add(IdStarts(C[0]), TH12.Match(Cmd, '^drag-lint '), Cmd);
      var Code: Integer;
      var DOut: string:= TH12.Both(NExe, AdviceArgv(Cmd), NRoot, Code);
      FRec.Add(IdDry(C[0]), Code = 0, 'exit=' + Code.ToString + ' cmd=[' + Cmd + '] out=[' + DOut.Trim + ']');
    end;
    var LibNotes: Integer:= 0;
    var ProjNotes: Integer:= 0;
    for var N: string in Notes do
    begin
      if N.Contains('\library-Win64.sqlite') and TH12.Match(N, '--platform Win64(\s|$)') then
        Inc(LibNotes);
      if N.Contains('\proj\_D-RAG\Foo.sqlite') and (not TH12.Match(N, '--platform')) then
        Inc(ProjNotes);
    end;
    FRec.Add(LabN3, LibNotes = 1, string.Join(' | ', Notes));
    FRec.Add(LabN4, ProjNotes = 1, string.Join(' | ', Notes));

    // N5: resolve-dbs --config <m> read THAT manifest, so the advice must too.
    var CfgDir: string:= TPath.Combine(NRoot, 'cfgcwd');
    TDirectory.CreateDirectory(CfgDir);
    var CfgMf: string:= TPath.Combine(TPath.GetDirectoryName(NExe), 'alt.json');
    TH12.Ascii(CfgMf, '{ "settings": { "defaultPlatform": "Win64", "maxJobs": 1 }, "indexes": { "sections": [ { "name": "P-Alt", "include": ["..\\proj\\Foo.dpr"] } ] } }');
    var COut: TResolve:= RunResolve(NExe, CfgDir, ['--platform', 'win64', '--config', CfgMf]);
    var CLine: TArray<string>:= Grep(COut.Lines, '^NOTE: .*\\proj\\_D-RAG\\Foo\.sqlite .* -- run: ');
    var CCmd: string:= (if Length(CLine) = 1 then AdviceOf(CLine[0]) else '');
    FRec.Add(LabN5Advice, TH12.Match(CCmd, '--only P-Alt(\s|$)') and TH12.Match(CCmd, '--config "' + TRegEx.Escape(CfgMf) + '"'), 'cmd=[' + CCmd + '] out=[' + COut.Out.Trim + ']');
    var CCode: Integer;
    var CRun: string:= TH12.Both(NExe, AdviceArgv(CCmd), CfgDir, CCode);
    FRec.Add(LabN5Exit, CCode = 0, 'cmd=[' + CCmd + '] out=[' + CRun.Trim + ']');
  finally
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLT4fs13ResolveDbsLibraryContractTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13ResolveDbsLibraryContractTest.T1ResolveDbsLibraryContractCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [LabManifest];
  for var Plat: string in ['Win32', 'Win64'] do
  begin
    var Other: string:= (if Plat = 'Win32' then 'Win64' else 'Win32');
    Result:= Result + [IdOne(Plat), IdAgree(Plat), IdOther(Plat, Other)];
  end;
  Result:= Result + [LabC1, LabC2, LabC2b, LabC3, LabC4, LabN0];
  Result:= Result + [IdNote('N1', '\library-Win64.sqlite'), IdOnly('N1', 'Library'), IdStarts('N1'), IdDry('N1')];
  Result:= Result + [IdNote('N2', '\proj\_D-RAG\Foo.sqlite'), IdOnly('N2', 'P-Foo'), IdStarts('N2'), IdDry('N2')];
  Result:= Result + [LabN3, LabN4, LabN5Advice, LabN5Exit];
end;

initialization
  TC4Registry.Add('T1ResolveDbsLibraryContractCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs13ResolveDbsLibraryContractTest);

end.
