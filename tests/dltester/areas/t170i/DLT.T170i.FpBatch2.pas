unit DLT.T170i.FpBatch2;

/// <summary>Twin of run_v154_FPBATCH2.ps1 (v154 lane FPBATCH2: ORM3 false-positive classes, INBOX-orm3-server-153 batch 2): each class has a fixture in the
/// ORM3 shape that must stay quiet and a true-positive control in the same file that must still fire. A fixture line ending in `// TP` must carry a finding of
/// the rule and every other line none (exact set equality; `// TPNEXT` marks the line before the finding). Classes: 1 sql-injection-concat (digits-only splice
/// quiet, parameter / compound / direct splice fire), 4 used-before-assignment (arrays filled in a High() loop), 2 dataset-open-without-close (Active arm, needs
/// the ancestry index), 6 duplicate-global-decl wording (DECLARATIONS DIFFER vs identical), 3 read-never-assigned (a sibling project's store counts).</summary>
/// <remarks>All 16 checks of the runner, one test case each (the ids are the runner's messages). The nine fixture sources are the runner's here-strings,
/// kept verbatim in tests\dltester\areas\t170i\fixtures (fpb2_*.txt). The rules come from the worktree's rules folder as in the runner. Only a scratch
/// folder is written. Category t170i.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v154_FPBATCH2.ps1 twin.</summary>
  [TestFixture]
  [Category('t170i')]
  TDLT170iFpBatch2Test = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FpBatchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170i.Common;

type
  /// <summary>One finding of a lint JSON answer: rule, message, first line.</summary>
  TFpFind = record
    Rule: string;
    Msg: string;
    Line: Integer;
  end;

function Findings(const pText: string): TArray<TFpFind>;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('[');
  if B < 0 then
    Exit;
  var V: TJSONValue:= nil;
  try
    V:= TJSONObject.ParseJSONValue(pText.Substring(B));
  except
    on E: Exception do
      V:= nil;
  end;
  try
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
        if E is TJSONObject then
        begin
          var F: TFpFind;
          F.Rule:= TJSONObject(E).GetValue<string>('rule', '');
          F.Msg:= TJSONObject(E).GetValue<string>('message', '');
          F.Line:= TJSONObject(E).GetValue<Integer>('start_line', 0);
          Result:= Result + [F];
        end;
  finally
    V.Free;
  end;
end;

function LinesOf(const pFinds: TArray<TFpFind>; const pRule: string): string;
begin
  var L: TList<Integer>:= TList<Integer>.Create;
  try
    for var F: TFpFind in pFinds do
      if SameText(F.Rule, pRule) and not L.Contains(F.Line) then
        L.Add(F.Line);
    L.Sort;
    Result:= '';
    for var N: Integer in L do
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
  finally
    L.Free;
  end;
end;

function MarkerLines(const pFile, pMarker: string): TArray<Integer>;
begin
  Result:= nil;
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], '//\s*' + pMarker + '\b', [roIgnoreCase]) then
      Result:= Result + [I + 1];
end;

function WantLines(const pFile: string): string;
begin
  var All: TList<Integer>:= TList<Integer>.Create;
  try
    for var N: Integer in MarkerLines(pFile, 'TPNEXT') do
      All.Add(N + 1);
    for var N: Integer in MarkerLines(pFile, 'TP') do
      All.Add(N);
    All.Sort;
    Result:= '';
    for var N: Integer in All do
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
  finally
    All.Free;
  end;
end;

function LintFile(const pExe, pRules, pWork, pFile, pRule: string; const pExtra: array of string): string;
begin
  var A: TArray<string>:= ['lint', pFile, '--json', '--quiet', '--rules-dir', pRules, '--rule', pRule];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= LinesOf(Findings(TI17.Eng(pExe, A, pWork).Both), pRule);
end;

function DupFor(const pAll: TArray<TFpFind>; const pName: string): TArray<TFpFind>;
begin
  Result:= nil;
  for var F: TFpFind in pAll do
    if SameText(F.Rule, 'duplicate-global-decl') and TRegEx.IsMatch(F.Msg, '^' + TRegEx.Escape(pName) + '\b', [roIgnoreCase]) then
      Result:= Result + [F];
end;

function MsgJoin(const pFinds: TArray<TFpFind>; const pSep: string): string;
begin
  Result:= '';
  for var F: TFpFind in pFinds do
    Result:= Result + (if Result = '' then '' else pSep) + F.Msg;
end;

procedure TDLT170iFpBatch2Test.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1FpBatchCheck');
  var Work: string:= TDLWorkDir.New('fpbatch2');
  try
    var Exe: string:= TT3.Exe;
    var Rules: string:= TDLPaths.Repo('rules');
    // 1 sql-injection-concat
    var F1: string:= TPath.Combine(Work, 'uSql1.pas');
    TI17.PutFix(F1, 'fpb2_uSql1.pas.txt');
    var G1: string:= LintFile(Exe, Rules, Work, F1, 'sql-injection-concat', []);
    FRec.Add('sql-injection-concat (fires exactly on the TP lines)', G1 = WantLines(F1), 'want [' + WantLines(F1) + '] got [' + G1 + ']');

    // 4 used-before-assignment (arrays)
    var F4: string:= TPath.Combine(Work, 'uUba4.pas');
    TI17.PutFix(F4, 'fpb2_uUba4.pas.txt');
    var G4: string:= LintFile(Exe, Rules, Work, F4, 'used-before-assignment', []);
    FRec.Add('used-before-assignment arrays (fires exactly on the TP lines)', G4 = WantLines(F4), 'want [' + WantLines(F4) + '] got [' + G4 + ']');

    // 2 dataset-open-without-close (needs the ancestry index)
    var D2: string:= TPath.Combine(Work, 'c2');
    TI17.PutFix(TPath.Combine(D2, 'uDs2.pas'), 'fpb2_uDs2.pas.txt');
    var Db2: string:= TPath.Combine(Work, 'c2.sqlite');
    TI17.Eng(Exe, ['index', D2, '--db', Db2, '--quiet'], Work);
    FRec.Add('class 2 scratch index built', TFile.Exists(Db2));
    var CfgEmpty: string:= TPath.Combine(Work, 'empty.json');
    TFile.WriteAllText(CfgEmpty, '{}');
    var U2: string:= TPath.Combine(D2, 'uDs2.pas');
    var G2: string:= LintFile(Exe, Rules, Work, U2, 'dataset-open-without-close', ['--db', Db2, '--config', CfgEmpty, '--library-db', 'none']);
    FRec.Add('dataset-open-without-close (lint <file> with the index) (fires exactly on the TP lines)', G2 = WantLines(U2), 'want [' + WantLines(U2) + '] got [' + G2 + ']');

    // 6 duplicate-global-decl message
    var D6: string:= TPath.Combine(Work, 'c6');
    TI17.PutFix(TPath.Combine(D6, 'uDupA.pas'), 'fpb2_uDupA.pas.txt');
    TI17.PutFix(TPath.Combine(D6, 'uDupB.pas'), 'fpb2_uDupB.pas.txt');
    var Db6: string:= TPath.Combine(Work, 'c6.sqlite');
    TI17.Eng(Exe, ['index', D6, '--db', Db6, '--quiet'], Work);
    FRec.Add('class 6 scratch index built', TFile.Exists(Db6));
    var All6: TArray<TFpFind>:= Findings(TI17.Eng(Exe, ['lint-all', '--db', Db6, '--config', CfgEmpty, '--json', '--quiet', '--rules-dir', Rules, '--library-db', 'none'], Work).Both);
    var Tbl: TArray<TFpFind>:= DupFor(All6, 'TTableDiff');
    var Rec: TArray<TFpFind>:= DupFor(All6, 'TRecDiff');
    var Pl: TArray<TFpFind>:= DupFor(All6, 'TPlainArr');
    FRec.Add('TTableDiff is still reported', Length(Tbl) >= 1, 'got ' + IntToStr(Length(Tbl)));
    var TblMsg: string:= MsgJoin(Tbl, ' | ');
    FRec.Add('TTableDiff (names TRecDiff, Z14_MAX) says DECLARATIONS DIFFER, never identical', TblMsg.Contains('DECLARATIONS DIFFER') and not S8Match(TblMsg, 'identical,'), TblMsg);
    var RecMsg: string:= MsgJoin(Rec, ' | ');
    FRec.Add('TRecDiff (another member type per unit) says DECLARATIONS DIFFER, never identical', RecMsg.Contains('DECLARATIONS DIFFER') and not S8Match(RecMsg, 'identical,'), RecMsg);
    var Sz: TArray<TFpFind>:= DupFor(All6, 'TSizeArr');
    var SzMsg: string:= MsgJoin(Sz, ' | ');
    FRec.Add('CONTROL: TSizeArr (1..10 against 1..20) still says DECLARATIONS DIFFER', (Length(Sz) >= 1) and S8Match(SzMsg, 'DECLARATIONS DIFFER'), SzMsg);
    FRec.Add('CONTROL: TPlainArr (builtin element type, same text) still says identical',
      (Length(Pl) >= 1) and S8Match(MsgJoin(Pl, ' '), 'identical,') and not S8Match(MsgJoin(Pl, ' '), 'NOT compared'), MsgJoin(Pl, ' | '));

    // 3 read-never-assigned (sibling stores)
    var Sh: string:= TPath.Combine(Work, 'shared');
    var P1: string:= TPath.Combine(Work, 'P1');
    var P2: string:= TPath.Combine(Work, 'P2');
    TI17.PutFix(TPath.Combine(Sh, 'Shared.Cfg.pas'), 'fpb2_Shared.Cfg.pas.txt');
    TI17.PutFix(TPath.Combine(P1, 'P1Main.pas'), 'fpb2_P1Main.pas.txt');
    TI17.PutFix(TPath.Combine(P2, 'P2Main.pas'), 'fpb2_P2Main.pas.txt');
    var Projs: TArray<TArray<string>>:= [['P1', P1, 'P1Main'], ['P2', P2, 'P2Main']];
    for var Pj: TArray<string> in Projs do
    begin
      var N: string:= Pj[0];
      var Mu: string:= Pj[2];
      TI17.Put(TPath.Combine(Pj[1], N + '.dpr'), 'program ' + N + ';'#10'uses'#10'  Shared.Cfg in ''..\shared\Shared.Cfg.pas'','#10'  ' + Mu + ' in ''' + Mu + '.pas'';'#10'begin'#10'end.'#10);
      TI17.Put(TPath.Combine(Pj[1], N + '.dproj'),
        '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
        '  <PropertyGroup><MainSource>' + N + '.dpr</MainSource></PropertyGroup>'#10 +
        '  <ItemGroup>'#10 +
        '    <DelphiCompile Include="' + N + '.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
        '    <DCCReference Include="..\shared\Shared.Cfg.pas"/>'#10 +
        '    <DCCReference Include="' + Mu + '.pas"/>'#10 +
        '  </ItemGroup>'#10 +
        '</Project>'#10);
    end;
    var DbP1: string:= TPath.Combine(Work, 'P1.sqlite');
    var DbP2: string:= TPath.Combine(Work, 'P2.sqlite');
    var Manifest: string:= TPath.Combine(Work, 'drag-lint.json');
    TI17.Put(Manifest,
      '{'#10'  "settings": { "defaultPlatform": "Win64" },'#10'  "indexes": {'#10'    "outDir": "' + Work.Replace('\', '\\') + '",'#10'    "sections": ['#10 +
      '      { "name": "P1", "include": ["' + P1.Replace('\', '\\') + '"] },'#10'      { "name": "P2", "include": ["' + P2.Replace('\', '\\') + '"] }'#10'    ]'#10'  }'#10'}'#10);
    var R: TDLProcResult:= TI17.Eng(Exe, ['index', '--project', TPath.Combine(P1, 'P1.dproj'), '--db', DbP1, '--quiet'], Work);
    FRec.Add('index P1', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    R:= TI17.Eng(Exe, ['index', '--project', TPath.Combine(P2, 'P2.dproj'), '--db', DbP2, '--quiet'], Work);
    FRec.Add('index P2', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    var Out3: string:= TPath.Combine(Work, 'lintall3.txt');
    var O3: string:= TI17.Eng(Exe, ['lint-all', '--output', Out3, '--db', DbP1, '--config', Manifest, '--rules-dir', Rules, '--enable', 'read-never-assigned', '--quiet'], Work).Both;
    if TFile.Exists(Out3) then
      O3:= O3 + #10 + TFile.ReadAllText(Out3);
    var Rna: TArray<string>:= nil;
    for var Ln: string in TI17.Lines(O3) do
      if S8Match(Ln, 'read-never-assigned') then
        Rna:= Rna + [Ln];
    var RnaJoin: string:= string.Join(' | ', Rna);
    FRec.Add('POSITIVE CONTROL: GNeverWritten (written in no project) IS reported', S8Match(RnaJoin, 'GNeverWritten'), RnaJoin);
    FRec.Add('POSITIVE CONTROL: field FNeverWritten IS reported', S8Match(RnaJoin, 'FNeverWritten'), RnaJoin);
    FRec.Add('GWrittenInP2 (written only in sibling P2) is NOT reported', not S8Match(RnaJoin, 'GWrittenInP2'), RnaJoin);
    FRec.Add('FWrittenInP2 (written only in sibling P2) is NOT reported', not S8Match(RnaJoin, 'FWrittenInP2'), RnaJoin);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170iFpBatch2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170iFpBatch2Test.T1FpBatchCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpBatchCheck', ['sql-injection-concat (fires exactly on the TP lines)', 'used-before-assignment arrays (fires exactly on the TP lines)',
    'class 2 scratch index built', 'dataset-open-without-close (lint <file> with the index) (fires exactly on the TP lines)', 'class 6 scratch index built',
    'TTableDiff is still reported', 'TTableDiff (names TRecDiff, Z14_MAX) says DECLARATIONS DIFFER, never identical',
    'TRecDiff (another member type per unit) says DECLARATIONS DIFFER, never identical', 'CONTROL: TSizeArr (1..10 against 1..20) still says DECLARATIONS DIFFER',
    'CONTROL: TPlainArr (builtin element type, same text) still says identical', 'index P1', 'index P2',
    'POSITIVE CONTROL: GNeverWritten (written in no project) IS reported', 'POSITIVE CONTROL: field FNeverWritten IS reported',
    'GWrittenInP2 (written only in sibling P2) is NOT reported', 'FWrittenInP2 (written only in sibling P2) is NOT reported']);
  TDUnitX.RegisterTestFixture(TDLT170iFpBatch2Test);

end.
