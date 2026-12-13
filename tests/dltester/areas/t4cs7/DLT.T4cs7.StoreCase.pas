unit DLT.T4cs7.StoreCase;

/// <summary>Twin of run_v167_STORE_CASE.ps1 (STORE-CASE): a binding lookup by name is Delphi-case-insensitive (`power(...)` binds to System.Math.Power-like CaseMath.Power although a parameter spelled `power` exists), without merging genuinely different routines, without changing the store contract for non-binding consumers (`query --name --exact`, `query typecat`), and without changing which of two case-twin symbols wins when the exact spelling decides (c9-c12).</summary>
/// <remarks>14 runner checks -> 14 tests, 1:1. Fixture tests\autotest\fixtures\v167-STORE-CASE (lib + proj) is copied to a scratch folder, lib indexed into lib.sqlite and proj into proj.sqlite with --library-db lib.sqlite; every engine call is a spawned process with --db on a scratch DB. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_STORE_CASE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7StoreCaseTest = class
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
    procedure T4cs7StoreCaseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs7.Common;

const
  ID_C1 = 'c1 power(...) under uses CaseMath -> CaseMath.Power';
  ID_C2 = 'c2 Power(...) asked after power(...) -> CaseMath.Power';
  ID_C3 = 'c3 positive control: power(...) under uses CaseOther -> CaseOther.power, not merged';
  ID_C4 = 'c4 POWER(...) under uses CaseOther -> CaseOther.power';
  ID_C5 = 'c5 the parameter power stays the parameter';
  ID_C6 = 'c6 query --name --exact unchanged: ''power'' lists CaseOther.power, not CaseMath.Power; ''Power'' lists CaseMath.Power';
  ID_C7 = 'c7 typecat shade -> enum';
  ID_C7B = 'c7b instrument: typecat Shade -> enum';
  // Delphi scope: last unit in uses wins (X10/X11 ruling, EXT169-RES-B 150-RB2-c)
  ID_C9 = 'c9 last unit wins: TWIN_YES beside CaseTwinB.twin_yes -> CaseTwinB.twin_yes';
  ID_C10 = 'c10 last unit wins: TwinRun beside CaseTwinB.twinrun -> CaseTwinB.twinrun';
  ID_C11 = 'c11 winner unchanged: ABox: TTwinBox beside CaseTwinB.ttwinbox -> CaseTwinA.TTwinBox.Go';
  ID_C12 = 'c12 winner unchanged through an alias: PSOCKADDR_X_LH(P)^.sin_x under uses CaseAliasA -> CaseAliasA.sockaddr_x.sin_x';
  ID_C8 = 'c8 TKid.dowork inherited -> TBase.DoWork: its facts equal the exact twin''s';
  ID_C8B = 'c8b instrument: the exact twin''s facts never say ancestor method outside this DB';

/// <summary>The runner's One: the target and symbol id of the single ref row at a file / enclosing routine / kind / name (name compared case-sensitively).</summary>
function OneRef(const pRefs: TTwinRows; const pFile, pEncl, pKind, pName: string; out pSymId: Int64): string;  // dl:ok data-clump@534b -- REVIEWED 2026-12-07 LINT168: test-helper signatures mirror the transcribed runner checks (record, query and name travel together by the 1:1 map to the runner); grouping them in a record would hide the map
begin
  var N: Integer:= 0;
  var Row: Integer:= -1;
  for var I: Integer:= 0 to pRefs.Count - 1 do
    if SameText(TPath.GetFileName(pRefs.Cell(I, 'path')), pFile) and SameText(pRefs.Cell(I, 'encl'), pEncl)
      and SameText(pRefs.Cell(I, 'kind'), pKind) and (pRefs.Cell(I, 'name') = pName) then
    begin
      Inc(N);
      Row:= I;
    end;
  pSymId:= -1;
  if N <> 1 then
    Exit('<' + IntToStr(N) + ' refs>');
  pSymId:= StrToInt64Def(pRefs.Cell(Row, 'sid'), 0);
  Result:= pRefs.Cell(Row, 'target');
end;

procedure TDLT4cs7StoreCaseTest.SetupFixture;  // dl:ok duplicate-code@ce28 -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7storecase');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v167-STORE-CASE\lib', 'lib');
    Fx.CopyFixture('tests\autotest\fixtures\v167-STORE-CASE\proj', 'proj');
    var Lib: string:= Fx.P('lib.sqlite');
    var Proj: string:= Fx.P('proj.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib]);
    TT3.Go(Fx, ['index', Fx.P('proj'), '--db', Proj, '--library-db', Lib]);
    var Refs: TTwinRows:= S7SqlDb(Fx, Proj, 'select s.name as encl, f.path as path, r.kind as kind, r.name_text as name, coalesce(r.external_target, '''') as target, coalesce(r.symbol_id, 0) as sid from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.enclosing_symbol_id where lower(r.name_text) = ''power''');
    var Sid: Int64;
    var T: string:= OneRef(Refs, 'uCaseUse.pas', 'Luminance', 'call', 'power', Sid);
    FRec.Add(ID_C1, T = 'CaseMath.Power', 'got ''' + T + '''');
    T:= OneRef(Refs, 'uCaseUse.pas', 'Brighten', 'call', 'Power', Sid);
    FRec.Add(ID_C2, T = 'CaseMath.Power', 'got ''' + T + '''');
    T:= OneRef(Refs, 'uCaseOtherUse.pas', 'Same', 'call', 'power', Sid);
    FRec.Add(ID_C3, T = 'CaseOther.power', 'got ''' + T + '''');
    T:= OneRef(Refs, 'uCaseOtherUse.pas', 'Loud', 'call', 'POWER', Sid);
    FRec.Add(ID_C4, T = 'CaseOther.power', 'got ''' + T + '''');
    T:= OneRef(Refs, 'uCaseUse.pas', 'Twice', 'read', 'power', Sid);
    FRec.Add(ID_C5, (Sid > 0) and (T = ''), 'symbol_id ' + IntToStr(Sid) + ', target ''' + T + '''');

    var Low: string:= TT3.Go(Fx, ['query', '--name', 'power', '--exact', '--db', Lib, '--quiet']).StdOut;
    var Up: string:= TT3.Go(Fx, ['query', '--name', 'Power', '--exact', '--db', Lib, '--quiet']).StdOut;
    FRec.Add(ID_C6, (not TRegEx.IsMatch(Low, 'CaseMath\.Power\b')) and TRegEx.IsMatch(Low, 'CaseOther\.power\b') and TRegEx.IsMatch(Up, 'CaseMath\.Power\b'), 'power: ' + Low + ' Power: ' + Up);
    var T1: string:= TT3.Go(Fx, ['query', 'typecat', '--name', 'shade', '--db', Lib, '--quiet']).StdOut;
    var T2: string:= TT3.Go(Fx, ['query', 'typecat', '--name', 'Shade', '--db', Lib, '--quiet']).StdOut;
    FRec.Add(ID_C7, TRegEx.IsMatch(T1, 'shade: enum', [roIgnoreCase]), 'got ''' + T1 + '''');
    FRec.Add(ID_C7B, TRegEx.IsMatch(T2, 'Shade: enum', [roIgnoreCase]), 'got ''' + T2 + '''');

    var Twins: TTwinRows:= S7SqlDb(Fx, Proj, 'select s.name as encl, r.kind as kind, r.name_text as name, coalesce(r.external_target, '''') as target from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.enclosing_symbol_id where f.path like ''%uCaseTwins.pas''');
    var Pick: TFunc<string, string, string, string>:=
      function(pEncl, pKind, pName: string): string
      begin
        Result:= '';
        for var I: Integer:= 0 to Twins.Count - 1 do
          if SameText(Twins.Cell(I, 'encl'), pEncl) and SameText(Twins.Cell(I, 'kind'), pKind) and SameText(Twins.Cell(I, 'name'), pName) then
            Result:= Twins.Cell(I, 'target');
      end;
    var T9: string:= Pick('AnswerYes', 'read', 'TWIN_YES');
    var T10: string:= Pick('AnswerRun', 'read', 'TwinRun');
    var T11: string:= Pick('AnswerGo', 'call', 'Go');
    FRec.Add(ID_C9, T9 = 'CaseTwinB.twin_yes', 'got ''' + T9 + '''');
    FRec.Add(ID_C10, T10 = 'CaseTwinB.twinrun', 'got ''' + T10 + '''');
    FRec.Add(ID_C11, T11 = 'CaseTwinA.TTwinBox.Go', 'got ''' + T11 + '''');
    var Al: TTwinRows:= S7SqlDb(Fx, Proj, 'select coalesce(r.external_target, '''') as target from refs r join files f on f.id = r.file_id where f.path like ''%uCaseAlias.pas'' and r.name_text = ''sin_x''');
    var T12: string:= (if Al.Count > 0 then Al.Cell(0, 'target') else '');
    FRec.Add(ID_C12, T12 = 'CaseAliasA.sockaddr_x.sin_x', 'got ''' + T12 + '''');

    var FRows: TTwinRows:= S7SqlDb(Fx, Proj, 'select s.qualified_name as q, coalesce(f.effect_summary, '''') as sm, coalesce(f.effect_witness, '''') as w from symbols s left join symbol_facts f on f.symbol_id = s.id where s.qualified_name like ''uCaseInherit.%''');
    var Facts: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
    try
      for var I: Integer:= 0 to FRows.Count - 1 do
        Facts.AddOrSetValue(FRows.Cell(I, 'q'), FRows.Cell(I, 'sm') + ' | ' + FRows.Cell(I, 'w'));
      var Kid: string:= '';
      var Twin: string:= '';
      Facts.TryGetValue('uCaseInherit.TKid.dowork', Kid);
      Facts.TryGetValue('uCaseInherit.TKidExact.DoWork', Twin);
      FRec.Add(ID_C8, (Kid <> '') and SameText(Kid, Twin), 'facts ''' + Kid + ''' vs the exact twin''s ''' + Twin + '''');
      FRec.Add(ID_C8B, (Twin <> '') and not Twin.Contains('ancestor method outside this DB'), 'the exact twin''s facts ''' + Twin + '''');
    finally
      Facts.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7StoreCaseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7StoreCaseTest.T4cs7StoreCaseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7StoreCaseCheck', [ID_C1, ID_C2, ID_C3, ID_C4, ID_C5, ID_C6, ID_C7, ID_C7B, ID_C9, ID_C10, ID_C11, ID_C12, ID_C8, ID_C8B]);
  TDUnitX.RegisterTestFixture(TDLT4cs7StoreCaseTest);

end.
