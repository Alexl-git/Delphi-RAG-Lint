unit DLT.V313effects.Brackets;

/// <summary>2.13 EFFECTS313, stage S3. A call of a library routine gives the same answer with and without brackets: `R.Step`
/// and `R.Step()`, `Ticket` and `Ticket()`. The exemptions of side-effect-in-short-circuit and the walk of
/// heavy-initialization read the calls of a routine; a call without brackets inside an expression was not among them.</summary>
/// <remarks>RED on the engine before: fetch_bare, skip_bare, fill_bare, global_bare, init_bare, no_library_pure_bare (silent there),
/// pure_brackets, gap_brackets and helper_brackets (reported there although the library routine is proven free of effects, or is a function without
/// parameter and object in which no write is seen). The *_brackets checks are the positive controls.
/// no_library_*: without a library index nothing is proven free, both forms are reported. Category v313effects.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One fixture project against a fixture library, both rules run once.</summary>
  [TestFixture]
  [Category('v313effects')]
  TDLTV313effectsBracketsTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FApp: string;
    FLib: string;
    function HitLines(const pRule, pUnit, pLibrary: string): string;
    procedure CheckMarks(const pHits, pPrefix: string; const pMarks: array of string; pReported: Boolean);
  public
    /// <summary>Indexes the fixtures once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V313effectsBracketsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs5.Common;

const
  AREA = 'v313effects';
  FIXTURE = 'tests\dltester\areas\v313effects\fixture\';
  SWITCH = 'DRAGLINT_LIBRARY_EFFECTS';
  RULE_CIRCUIT = 'side-effect-in-short-circuit';
  RULE_INIT = 'heavy-initialization';
  USE_UNIT = 'BrUse.pas';
  INIT_BARE_UNIT = 'BrInitBare.pas';
  INIT_BRACKETS_UNIT = 'BrInitBrackets.pas';
  NONE = 'none';
  NO_LIBRARY = 'no_library_';
  { marks of the call sites in BrUse.pas }
  FIRES: array[0..7] of string = ('fetch_bare', 'fetch_brackets', 'skip_bare', 'skip_brackets', 'fill_bare', 'fill_brackets', 'global_bare', 'global_brackets');
  SILENT: array[0..12] of string = ('fetch_plain', 'gap_bare', 'gap_brackets', 'helper_bare', 'helper_brackets', 'fill_plain', 'fill_object', 'memo_object', 'memo_bare', 'memo_brackets', 'pure_bare',
    'pure_brackets', 'global_object');

{ ',n,m,': the lines of pUnit that pRule reports. }
function TDLTV313effectsBracketsTest.HitLines(const pRule, pUnit, pLibrary: string): string;
begin
  Result:= ',';
  for var Finding: TTwinFind in TT3.Finds(FFx, ['lint-all', '--db', FApp, '--library-db', pLibrary, '--rule', pRule]) do
    if SameText(Finding.Rule, pRule) and SameText(Finding.FileName, pUnit) then
      Result:= Result + IntToStr(Finding.Line) + ',';
end;

{ One check per mark: the line that ends in it is among pHits, or is not. A mark that is not in the fixture is red. }
procedure TDLTV313effectsBracketsTest.CheckMarks(const pHits, pPrefix: string; const pMarks: array of string; pReported: Boolean);
begin
  var Lines: TArray<string>:= FFx.Text('app\' + USE_UNIT).Replace(#13, '').Split([#10]);
  for var Mark: string in pMarks do
  begin
    var Line: Integer:= 0;
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].EndsWith('// ' + Mark) then Line:= I + 1;
    FRec.Add(pPrefix + Mark, (Line > 0) and (pHits.Contains(',' + IntToStr(Line) + ',') = pReported), Format('line %d, hits %s', [Line, pHits]));
  end;
end;

procedure TDLTV313effectsBracketsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create(AREA);
  var Saved: string:= GetEnvironmentVariable(SWITCH);
  try
    S5SetEnv(SWITCH, '');
    for var Folder: string in ['lib', 'app'] do FFx.CopyFixture(FIXTURE + Folder, Folder);
    FLib:= FFx.P('lib.sqlite');
    FApp:= FFx.P('app.sqlite');
    S5Go(FFx, FFx.Work, ['index', FFx.P('lib'), '--deep', '--db', FLib, '--library-db', NONE]);
    S5Go(FFx, FFx.Work, ['index', FFx.P('app'), '--deep', '--db', FApp, '--library-db', FLib]);
    var Hits: string:= HitLines(RULE_CIRCUIT, USE_UNIT, FLib);
    CheckMarks(Hits, '', FIRES, True);
    CheckMarks(Hits, '', SILENT, False);
    CheckMarks(HitLines(RULE_CIRCUIT, USE_UNIT, NONE), NO_LIBRARY, ['pure_bare', 'pure_brackets'], True);
    FRec.Add('init_bare', HitLines(RULE_INIT, INIT_BARE_UNIT, FLib) <> ',', INIT_BARE_UNIT);
    FRec.Add('init_brackets', HitLines(RULE_INIT, INIT_BRACKETS_UNIT, FLib) <> ',', INIT_BRACKETS_UNIT);
  finally
    FreeAndNil(FFx);
    S5RestoreEnv(SWITCH, Saved);
  end;
end;

procedure TDLTV313effectsBracketsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV313effectsBracketsTest.V313effectsBracketsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V313effectsBracketsCheck', ['fetch_bare', 'fetch_brackets', 'fetch_plain', 'skip_bare', 'skip_brackets', 'gap_bare',
    'gap_brackets', 'helper_bare', 'helper_brackets', 'fill_bare', 'fill_brackets', 'fill_plain',
    'fill_object', 'memo_object', 'memo_bare', 'memo_brackets', 'global_bare', 'global_brackets', 'global_object', 'pure_bare',
    'pure_brackets', 'no_library_pure_bare', 'no_library_pure_brackets', 'init_bare', 'init_brackets']);
  TDUnitX.RegisterTestFixture(TDLTV313effectsBracketsTest);

end.