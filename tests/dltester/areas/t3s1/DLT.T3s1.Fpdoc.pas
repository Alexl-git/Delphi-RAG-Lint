unit DLT.T3s1.Fpdoc;

/// <summary>Twin of run_v162_FPDOC.ps1 (1.62 FP-DOC): missing-doc skips Get/Set accessors of an UNDOCUMENTED property (the property itself and an orphan accessor still fire; a public accessor of a PROTECTED property still fires); method-pascalcase skips a DFM-bound lowercase handler and a lowercase IDE handler of the lint fixture, but reports an unbound one and setPAR1.</summary>
/// <remarks>Same ten checks as the runner (SANITY, D1 x5, D3 x3, D2 -> 10 tests). The runner's D2 delegates to run_lint_tests.ps1 -Filter method-pascalcase-ide-handler*; the twin lints the fixture tests\lint\method-pascalcase-ide-handler.pas itself and judges its .expected directives (the same three directive kinds as DLT.Lint.Fixtures). The engine is the HERMETIC engine copy (the runner's Get-HermeticEngine), SPAWNED, with --library-db none as the runner. Fixtures kept as tests\dltester\areas\t3s1\fixtures\fpdoc_1.txt and fpdoc_2.txt. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_FPDOC.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1FpdocTest = class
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
    procedure T1FpdocCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  FixtureName = 'method-pascalcase-ide-handler.pas';

/// <summary>Findings of a rule on a line.</summary>
function CountAt(const pRows: TArray<TTwinFind>; const pRule: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pRows do
    if (F.Rule = pRule) and (F.Line = pLine) then
      Inc(Result);
end;

/// <summary>The .expected directives of a lint fixture that the findings break (empty = the fixture holds).</summary>
function Problems(const pRows: TArray<TTwinFind>; const pExpected: string): string;
begin
  Result:= '';
  var Directives: Integer:= 0;
  for var Raw: string in TFile.ReadAllLines(pExpected) do
  begin
    var T: string:= Raw.Trim;
    if (T = '') or T.StartsWith('#') then
      Continue;
    Inc(Directives);
    var Neg: Boolean:= T.StartsWith('!');
    var Parts: TArray<string>:= (if Neg then T.Substring(1).Trim else T).Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
    if T = 'none' then
    begin
      if Length(pRows) > 0 then
        Result:= Result + 'expected NO findings; ';  // dl:ok concat-in-loop@71ed -- REVIEWED 2026-12-05 DTEST3: a handful of short strings for a failure message or id list, not a hot path
    end
    else if (Length(Parts) >= 2) and (CountAt(pRows, Parts[0], StrToIntDef(Parts[1], -1)) > 0) = Neg then
      Result:= Result + (if Neg then 'should NOT fire: ' else 'missing: ') + T + '; ';
  end;
  if Directives = 0 then
    Result:= Result + 'no directive (vacuous fixture)';
end;

procedure TDLT3s1FpdocTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1fpdoc');
  try
    TT3.PutFix(Fx, 'fpdoc_1.txt', 'fpdoc162.pas');
    TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db, '--library-db', 'none'], True);
    var Rows: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Fx.Db, '--enable', 'missing-doc', '--library-db', 'none'], True);
    FRec.Add('SANITY: lint-all JSON parsed', Length(Rows) >= 1, 'no findings parsed');
    FRec.Add('D1: GetBare (accessor of undocumented property) not missing-doc', CountAt(Rows, 'missing-doc', 9) = 0);
    FRec.Add('D1: SetBare (accessor of undocumented property) not missing-doc', CountAt(Rows, 'missing-doc', 10) = 0);
    FRec.Add('D1+ CONTROL: the undocumented property Bare itself still missing-doc', CountAt(Rows, 'missing-doc', 12) >= 1);
    FRec.Add('D1+ CONTROL: GetOrphan (no property Orphan) still missing-doc', CountAt(Rows, 'missing-doc', 11) >= 1);
    FRec.Add('D1b: public GetHidden of a PROTECTED undocumented property still missing-doc (property never reported)', CountAt(Rows, 'missing-doc', 16) >= 1);

    TT3.PutFix(Fx, 'fpdoc_2.txt', 'dfm\dfmh.pas');
    Fx.Put('dfm\dfmh.dfm', 'object FrmX: TFrmX'#10'  Left = 0'#10'  OnClick = handleClick'#10'end'#10);
    var Db3: string:= Fx.P('dfmh.sqlite');
    TT3.Go(Fx, ['index', Fx.P('dfm'), '--db', Db3, '--library-db', 'none'], True);
    var Rows3: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db3, '--library-db', 'none'], True);
    FRec.Add('D3 SANITY: lint-all JSON parsed', Length(Rows3) >= 1, 'no findings parsed');
    FRec.Add('D3: DFM-bound handleClick (public section) not method-pascalcase', CountAt(Rows3, 'method-pascalcase', 6) = 0);
    FRec.Add('D3 CONTROL: unbound notBound(Sender: TObject) still method-pascalcase', CountAt(Rows3, 'method-pascalcase', 7) >= 1);

    var Path: string:= TDLPaths.Repo('tests\lint\' + FixtureName);
    var FixRows: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Path], True);
    var P: string:= Problems(FixRows, Path + '.expected');
    FRec.Add('D2: method-pascalcase IDE handler fixture (negatives + setPAR1 control)', P = '', P);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1FpdocTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1FpdocTest.T1FpdocCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpdocCheck', ['SANITY: lint-all JSON parsed', 'D1: GetBare (accessor of undocumented property) not missing-doc', 'D1: SetBare (accessor of undocumented property) not missing-doc',
    'D1+ CONTROL: the undocumented property Bare itself still missing-doc', 'D1+ CONTROL: GetOrphan (no property Orphan) still missing-doc',
    'D1b: public GetHidden of a PROTECTED undocumented property still missing-doc (property never reported)', 'D3 SANITY: lint-all JSON parsed',
    'D3: DFM-bound handleClick (public section) not method-pascalcase', 'D3 CONTROL: unbound notBound(Sender: TObject) still method-pascalcase',
    'D2: method-pascalcase IDE handler fixture (negatives + setPAR1 control)']);
  TDUnitX.RegisterTestFixture(TDLT3s1FpdocTest);

end.
