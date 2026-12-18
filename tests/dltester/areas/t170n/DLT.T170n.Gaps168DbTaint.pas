unit DLT.T170n.Gaps168DbTaint;

/// <summary>Twin of run_v168_GAPS168_dbtaint.ps1 (1.68 GAPS168, G-73): database columns are taint sources ON by default. Fixture tests\lint-project\taint-db (a
/// stand-in Data.DB unit + uDbTaint.pas) indexed into a scratch DB. T1 default config: every HIT line carries exactly one taint-sql-injection finding, as a
/// weak-source warning; T2 the message names TField.AsString; T6 a DB column feeds SQL injection only (positive controls: the CMDHIT / PATHHIT lines still
/// fire); T3 taint.disable of the db-field rows silences them; T4 / T7 the catalogue rows; T5 library mode (Data.DB indexed as a library).</summary>
/// <remarks>All 15 checks of the runner, one test case each (the ids are the runner's messages). Only scratch folders are written. Spawned engine.
/// Category t170n.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_GAPS168_dbtaint.ps1 twin.</summary>
  [TestFixture]
  [Category('t170n')]
  TDLT170nGaps168DbTaintTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Gaps168DbTaintCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

/// <summary>The 1-based numbers of the fixture lines tagged `// <pTag>` (the runner's regex `//\s*TAG`; HIT must not match a CMDHIT line, as in the runner,
/// whose `//\s*HIT` needs the tag to follow the slashes).</summary>
function TaggedLines(const pLines: TArray<string>; const pTag: string): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pLines) do
  begin
    var P: Integer:= pLines[I].IndexOf('//');
    if P < 0 then
      Continue;
    if pLines[I].Substring(P + 2).TrimLeft.StartsWith(pTag) then
      Result:= Result + [I + 1];
  end;
end;

function JoinInts(const pLines: TArray<Integer>): string;
begin
  var S: TArray<string>:= nil;
  for var L: Integer in pLines do
    S:= S + [IntToStr(L)];
  Result:= string.Join(',', S);
end;

/// <summary>Sorted distinct start lines of the uDbTaint.pas findings of one taint rule (lint-all --library-db --config --rule --json --quiet, stdout only).</summary>
function TaintLines(pFx: TC4Fx; const pDb, pCfg, pLib, pRule: string): TArray<Integer>;
begin
  var L: TList<Integer>:= TList<Integer>.Create;
  try
    for var F: TTwinFind in TT3.Finds(pFx, ['lint-all', '--db', pDb, '--library-db', pLib, '--config', pCfg, '--rule', pRule, '--quiet']) do
      if (F.Rule = pRule) and SameText(F.FileName, 'uDbTaint.pas') and not L.Contains(F.Line) then
        L.Add(F.Line);
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>The uDbTaint.pas taint-sql-injection findings (needed whole: severity and message).</summary>
function TaintFinds(pFx: TC4Fx; const pDb, pCfg, pLib: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, ['lint-all', '--db', pDb, '--library-db', pLib, '--config', pCfg, '--rule', 'taint-sql-injection', '--quiet']) do
    if (F.Rule = 'taint-sql-injection') and SameText(F.FileName, 'uDbTaint.pas') then
      Result:= Result + [F];
end;

function Contains(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= TT3.Has(pLines, pLine);
end;

procedure TDLT170nGaps168DbTaintTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170ndbtaint');
  try
    var FxDir: string:= TDLPaths.Repo('tests\lint-project\taint-db');
    var Src: string:= Fx.P('src');
    var LibSrc: string:= Fx.P('libsrc');
    var PrjSrc: string:= Fx.P('prjsrc');
    TDirectory.CreateDirectory(Src);
    TDirectory.CreateDirectory(LibSrc);
    TDirectory.CreateDirectory(PrjSrc);
    for var F: string in TDirectory.GetFiles(FxDir, '*.pas') do
      TFile.Copy(F, TPath.Combine(Src, ExtractFileName(F)), True);
    var Db: string:= Fx.P('dbtaint.sqlite');
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('fixture index built', TFile.Exists(Db));
    var Lines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FxDir, 'uDbTaint.pas'));
    var Hit: TArray<Integer>:= TaggedLines(Lines, 'HIT');
    var Ctl: TArray<Integer>:= TaggedLines(Lines, 'CONTROL');
    FRec.Add('fixture names 3 HIT and 2 CONTROL lines', (Length(Hit) = 3) and (Length(Ctl) = 2),  // dl:ok magic-literal@f209 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
      'hit=' + IntToStr(Length(Hit)) + ' ctl=' + IntToStr(Length(Ctl)));
    Fx.Put('empty.json', '{}');
    var F1: TArray<TTwinFind>:= TaintFinds(Fx, Db, Fx.P('empty.json'), 'none');
    var Got: TArray<Integer>:= TaintLines(Fx, Db, Fx.P('empty.json'), 'none', 'taint-sql-injection');
    FRec.Add('T1 default config: exactly the HIT lines fire', JoinInts(Got) = JoinInts(Hit), 'got [' + JoinInts(Got) + '] want [' + JoinInts(Hit) + ']');
    var Weak: Boolean:= True;
    var Col: Integer:= 0;
    for var F: TTwinFind in F1 do
    begin
      if F.Severity <> 'warning' then
        Weak:= False;
      if F.Msg.Contains('from TField.AsString (read)') then
        Inc(Col);
    end;
    FRec.Add('T1 every finding is a weak source (warning)', Weak);
    FRec.Add('T2 FieldByName(..).AsString is reported as TField.AsString', Col = 1);
    var Cmd: TArray<Integer>:= TaintLines(Fx, Db, Fx.P('empty.json'), 'none', 'taint-command-injection');
    var Pth: TArray<Integer>:= TaintLines(Fx, Db, Fx.P('empty.json'), 'none', 'taint-path-traversal');
    var NoCmd: TArray<Integer>:= TaggedLines(Lines, 'NOCMD');
    var NoPth: TArray<Integer>:= TaggedLines(Lines, 'NOPATH');
    var CmdHit: TArray<Integer>:= TaggedLines(Lines, 'CMDHIT');
    var PthHit: TArray<Integer>:= TaggedLines(Lines, 'PATHHIT');
    var Names: Boolean:= (Length(NoCmd) = 1) and (Length(NoPth) = 1) and (Length(CmdHit) = 1) and (Length(PthHit) = 1);
    FRec.Add('T6 fixture names 1 NOCMD, 1 NOPATH, 1 CMDHIT, 1 PATHHIT line', Names);
    if not Names then
    begin
      NoCmd:= [0];
      NoPth:= [0];
      CmdHit:= [0];
      PthHit:= [0];
    end;
    FRec.Add('T6 DB column -> ShellExecute: no taint-command-injection finding', not Contains(Cmd, NoCmd[0]), 'a DB column reached a command sink');
    FRec.Add('T6 DB column -> file path: no taint-path-traversal finding', not Contains(Pth, NoPth[0]), 'a DB column reached a path sink');
    FRec.Add('T6 positive control: a non-DB source still reaches ShellExecute', Contains(Cmd, CmdHit[0]), 'the cmd rule is not firing at all');
    FRec.Add('T6 positive control: a non-DB source still reaches a file path', Contains(Pth, PthHit[0]), 'the path rule is not firing at all');
    Fx.Put('off.json', '{"taint": {"disable": ["db-field-asstring", "db-field-value", "db-field-aswidestring", "db-field-asansistring", "db-field-asvariant", ' +
      '"db-dataset-fieldvalues"]}}');
    var G: TArray<Integer>:= TaintLines(Fx, Db, Fx.P('off.json'), 'none', 'taint-sql-injection');
    FRec.Add('T3 opt-out: taint.disable of the db-field-* rows silences them', Length(G) = 0, IntToStr(Length(G)) + ' finding(s)');
    var Rows: Integer:= 0;
    var Disabled: Integer:= 0;
    var NotSql: Integer:= 0;
    var Cat: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('rules\taint-sources.json')));
    try
      var Srcs: TJSONArray:= (Cat as TJSONObject).GetValue<TJSONArray>('sources');
      for var S: TJSONValue in Srcs do
        if S.GetValue<string>('id', '').StartsWith('db-') then
        begin
          Inc(Rows);
          if (S.FindValue('enabled') <> nil) and (S.FindValue('enabled') is TJSONFalse) then
            Inc(Disabled);
          var Cats: TJSONArray:= S.GetValue<TJSONArray>('categories');
          if (Cats = nil) or (Cats.Count <> 1) or (Cats.Items[0].Value <> 'sql') then
            Inc(NotSql);
        end;
    finally
      Cat.Free;
    end;
    FRec.Add('T4 catalogue: 6 db-* rows, none "enabled": false', (Rows = 6) and (Disabled = 0), 'rows=' + IntToStr(Rows));  // dl:ok magic-literal@e221 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
    FRec.Add('T7 catalogue: every db-* row has categories [sql] only', NotSql = 0, 'a db-* row is not sql-only');
    TFile.Copy(TPath.Combine(FxDir, 'Data.DB.pas'), TPath.Combine(LibSrc, 'Data.DB.pas'), True);
    TFile.Copy(TPath.Combine(FxDir, 'uDbTaint.pas'), TPath.Combine(PrjSrc, 'uDbTaint.pas'), True);
    var Lib: string:= Fx.P('lib.sqlite');
    var Prj: string:= Fx.P('prj.sqlite');
    TT3.Go(Fx, ['index', LibSrc, '--db', Lib]);
    TT3.Go(Fx, ['index', PrjSrc, '--db', Prj, '--library-db', Lib]);
    var GotL: TArray<Integer>:= TaintLines(Fx, Prj, Fx.P('empty.json'), Lib, 'taint-sql-injection');
    FRec.Add('T5 library mode (refs.external_target): exactly the HIT lines fire', JoinInts(GotL) = JoinInts(Hit),
      'got [' + JoinInts(GotL) + '] want [' + JoinInts(Hit) + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT170nGaps168DbTaintTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170nGaps168DbTaintTest.T1Gaps168DbTaintCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Gaps168DbTaintCheck', [
    'fixture index built',
    'fixture names 3 HIT and 2 CONTROL lines',
    'T1 default config: exactly the HIT lines fire',
    'T1 every finding is a weak source (warning)',
    'T2 FieldByName(..).AsString is reported as TField.AsString',
    'T6 fixture names 1 NOCMD, 1 NOPATH, 1 CMDHIT, 1 PATHHIT line',
    'T6 DB column -> ShellExecute: no taint-command-injection finding',
    'T6 DB column -> file path: no taint-path-traversal finding',
    'T6 positive control: a non-DB source still reaches ShellExecute',
    'T6 positive control: a non-DB source still reaches a file path',
    'T3 opt-out: taint.disable of the db-field-* rows silences them',
    'T4 catalogue: 6 db-* rows, none "enabled": false',
    'T7 catalogue: every db-* row has categories [sql] only',
    'T5 library mode (refs.external_target): exactly the HIT lines fire']);
  TDUnitX.RegisterTestFixture(TDLT170nGaps168DbTaintTest);

end.
