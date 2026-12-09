unit DLT.T4fs11.DocapplyY10ReindexFacts;

/// <summary>Twin of run_v1511_DOCAPPLY_y10_reindex_facts.ps1: `document --apply --reindex` leaves the index's symbol_facts as a plain `index --project` would (DOC-10: the in-process --reindex got the PRE-EDIT tree back from the parse cache and wrote every facts row empty).</summary>
/// <remarks>Twin of run_v1511_DOCAPPLY_y10_reindex_facts.ps1. 6 checks as the runner, same order and conditions (setup index, setup complexity, setup apply, CONTROL the apply edited uLib.pas, FACTS complexity unchanged, FIXED a dry run has nothing to document). The cyclomatic rows come from `sql --json` on the scratch DB (positional rows mapped as the runner does). Hermetic: a three-unit fixture project, scratch DB. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_DOCAPPLY_y10_reindex_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11DocapplyY10ReindexFactsTest = class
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
    procedure T1ReindexFactsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdIndex = 'setup: index built';
  IdCyc0 = 'setup: plain index computes the complexity';
  IdApply = 'setup: document --apply --reindex ran';
  IdControl = 'CONTROL the apply edited (shifted) uLib.pas';
  IdFacts = 'FACTS complexity survives the in-process --reindex';
  IdFixed = 'FIXED a dry run right after has nothing to document';
  CycloSql = 'select s.name, sf.cyclomatic from symbol_facts sf join symbols s on s.id = sf.symbol_id join files f on f.id = s.file_id '
    + 'where f.path like ''%uLib.pas'' and s.name in (''Classify'',''SumTo'') order by s.name';
  LibUnit: array[0..37] of string = (
    'unit uLib;', 'interface', '/// <summary>Rejects a large number.</summary>', 'procedure CheckN(const N: Integer);',
    '/// <summary>Classifies a number.</summary>', 'function Classify(const N: Integer): string;', '/// <summary>Sums to N.</summary>',
    'function SumTo(const N: Integer): Integer;', 'implementation', 'uses System.SysUtils;', 'procedure CheckN(const N: Integer);', 'begin',
    '  if N > 100 then raise EArgumentException.Create(''too big'');', 'end;',
    '{ The try..except makes the document pass read THIS file''s tree (exception',
    '  facts: TAstParseCache.Get on the caller''s unit) before the apply edits it. }', 'function Classify(const N: Integer): string;',
    'begin', '  try', '    CheckN(N);', '  except', '    on E: EConvertError do Result := ''?'';', '  end;', '  if N < 0 then',
    '    Result := ''neg''', '  else if N = 0 then', '    Result := ''zero''', '  else if N < 10 then', '    Result := ''small''', '  else',
    '    Result := ''big'';', 'end;', 'function SumTo(const N: Integer): Integer;', 'var', '  I: Integer;', 'begin', '  Result := 0;',
    '  for I := 1 to N do');
  LibTail: array[0..6] of string = ('    if Odd(I) then', '      Inc(Result, I)', '    else', '      Dec(Result);', 'end;', 'end.', '');
  UseUnit: array[0..9] of string = ('unit uUse;', 'interface', 'procedure Run;', 'implementation', 'uses uLib;', 'procedure Run;', 'begin',
    '  Writeln(Classify(SumTo(5)));', 'end;', 'end.');
  AppDpr: array[0..6] of string = ('program App;', 'uses', '  uLib in ''uLib.pas'',', '  uUse in ''uUse.pas'';', 'begin', '  Run;', 'end.');

function JoinCrLf(const pHead, pTail: array of string): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    for var L: string in pHead do
      B.Append(L).Append(#13#10);
    for var L: string in pTail do
      if L <> '' then
        B.Append(L).Append(#13#10);
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

{ The runner's Cyclo: `name=cyclomatic` pairs of the sql --json rows, joined by comma. }
function Cyclo(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= '';
  var Raw: string:= TT3.Go(pFx, ['sql', '--query', CycloSql, '--db', pDb, '--json']).StdOut;
  var I: Integer:= Raw.IndexOf('{');
  if I < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(I));
  try
    var Rows: TJSONValue:= (if J = nil then nil else J.FindValue('rows'));
    if Rows is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rows) do
        if R is TJSONArray then
          Result:= Result + (if Result = '' then '' else ',') + TJSONArray(R).Items[0].Value + '=' + TJSONArray(R).Items[1].Value;
  finally
    J.Free;
  end;
end;

procedure TDLT4fs11DocapplyY10ReindexFactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-y10facts');
  try
    TDirectory.CreateDirectory(Fx.P('app\_D-RAG'));
    TFile.WriteAllText(Fx.P('app\uLib.pas'), JoinCrLf(LibUnit, LibTail), TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('app\uUse.pas'), JoinCrLf(UseUnit, []), TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('app\App.dpr'), JoinCrLf(AppDpr, []), TEncoding.ASCII);
    var Db: string:= TT4fDb.Guard(Fx.P('app\_D-RAG\app.sqlite'));
    var Proj: string:= Fx.P('app\App.dpr');
    var Lib: string:= Fx.P('app\uLib.pas');

    var Ix: Integer:= TT3.Go(Fx, ['index', '--project', Proj, '--db', Db]).ExitCode;
    FRec.Add(IdIndex, Ix = 0, 'exit ' + IntToStr(Ix));
    var C0: string:= Cyclo(Fx, Db);
    FRec.Add(IdCyc0, TRegEx.IsMatch(C0, 'Classify=[2-9]', [roIgnoreCase]) and TRegEx.IsMatch(C0, 'SumTo=[2-9]', [roIgnoreCase]), C0);

    var Before: string:= TFile.ReadAllText(Lib, TEncoding.ASCII);
    var Doc: TDLProcResult:= TT3.Go(Fx, ['document', '--project', Proj, '--db', Db, '--apply', '--reindex', '--no-backup']);
    FRec.Add(IdApply, Doc.ExitCode = 0, Doc.Both);
    FRec.Add(IdControl, TFile.ReadAllText(Lib, TEncoding.ASCII) <> Before, 'uLib.pas unchanged by the apply');

    var C1: string:= Cyclo(Fx, Db);
    FRec.Add(IdFacts, C1 = C0, 'before=' + C0 + ' after=' + C1);

    var Dry: string:= TT3.Go(Fx, ['document', '--project', Proj, '--db', Db]).Both;
    FRec.Add(IdFixed, not TRegEx.IsMatch(Dry, '^File:', [roMultiLine]), Dry);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11DocapplyY10ReindexFactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11DocapplyY10ReindexFactsTest.T1ReindexFactsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReindexFactsCheck', [IdIndex, IdCyc0, IdApply, IdControl, IdFacts, IdFixed]);
  TDUnitX.RegisterTestFixture(TDLT4fs11DocapplyY10ReindexFactsTest);

end.
