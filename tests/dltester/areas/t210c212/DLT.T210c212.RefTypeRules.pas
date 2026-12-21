unit DLT.T210c212.RefTypeRules;

/// <summary>Twin of tests\lint-project\ref-type-rules\run_ref_type_rules.ps1: the lint rules on index fact F1 (ref_types) are asserted line by line against fixture markers (a TRIGGER-RULE line fires, a CONTROL-RULE line stays silent, nothing else fires) for is-always-true, is-never-true (OFF by default, sealed class fact, absolute alias), upcast-then-downcast, with-on-temporary, interface-holder-of-non-refcounted, argument-narrows, redundant-cast and unsafe-typecast-without-is (OFF by default); a plain lint-all and lint of one file keep the ON rules firing; a DB copy without the ref_types table answers nothing.</summary>
/// <remarks>Same 37 checks as the runner (one test per Check line). The runner's engine folder carries a manifest, so TObject resolves from the platform library: every lint call here passes --library-db with that library (read only; without it the test passes with a SKIP text). The fixture tests\lint-project\ref-type-rules is copied into a scratch folder and indexed there. The runner's DlSqlite DROP TABLE is a FireDAC statement on a DB copy (TT5.Exec). Category t210c212.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ref_type_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c212')]
  TDLT210c212RefTypeRulesTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RefTypeRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common,
  DLT.T210c212.Common;

const
  TAGGED: array[0..7] of string = ('is-always-true', 'is-never-true', 'upcast-then-downcast', 'with-on-temporary', 'interface-holder-of-non-refcounted', 'argument-narrows', 'redundant-cast', 'unsafe-typecast-without-is');
  TAGS: array[0..7] of string = ('ALWAYS', 'NEVER', 'UPDOWN', 'WITH', 'HOLDER', 'NARROW', 'REDUNDANT', 'UNSAFE');
  ON_RULES: array[0..5] of string = ('is-always-true', 'upcast-then-downcast', 'with-on-temporary', 'interface-holder-of-non-refcounted', 'argument-narrows', 'redundant-cast');
  C_OFF_NEVER = 'a plain lint-all: is-never-true stays OFF';
  C_CATALOG = 'rules --json: is-never-true is default_enabled false';
  C_SEALED = 'the parser records sealed on the class symbol';
  C_ABSOLUTE = 'absolute: its target is one local, not a second one of the alias type';
  C_OPEN = 'and nothing on an open class';
  C_OFF_UNSAFE = 'a plain lint-all: unsafe-typecast-without-is stays OFF';
  C_GONE = 'the control DB really has no ref_types';
  C_OLD_ALWAYS = 'no ref_types table (an index older than 1.44): is-always-true answers nothing';
  C_OLD_NEVER = 'no ref_types table: is-never-true answers nothing';
  PLATFORM_LIB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@ffc3 -- REVIEWED 2026-12-20 R12: the platform library location is a fixed machine path every runner of this family probes (TESTCONVAG precedent)

// The rules this twin holds the positive controls of (read by DLT.T4ds4.RuleFixturePositiveControl: one marker line per rule id):
// positive-control: is-always-true
// positive-control: is-never-true
// positive-control: upcast-then-downcast
// positive-control: with-on-temporary
// positive-control: interface-holder-of-non-refcounted
// positive-control: argument-narrows
// positive-control: redundant-cast
// positive-control: unsafe-typecast-without-is

function FiresId(const pRule, pTag: string): string;
begin
  Result:= pRule + ' fires on exactly the TRIGGER-' + pTag + ' lines';
end;

function ControlId(const pRule: string): string;
begin
  Result:= pRule + ' has a trigger and a control in the fixture';
end;

/// <summary>The ids of the checks, in the runner's order (also used to register the test cases).</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(TAGGED) do
  begin
    Result:= Result + [FiresId(TAGGED[I], TAGS[I]), ControlId(TAGGED[I])];
    if I = 1 then
      Result:= Result + [C_OFF_NEVER, C_CATALOG, C_SEALED, C_ABSOLUTE, C_OPEN];
  end;
  Result:= Result + [C_OFF_UNSAFE];
  for var R: string in ON_RULES do
    Result:= Result + ['a plain lint-all: ' + R + ' ships ON'];
  for var R: string in ON_RULES do
    Result:= Result + ['lint <file> with an index: ' + R + ' fires'];
  Result:= Result + [C_GONE, C_OLD_ALWAYS, C_OLD_NEVER];
end;

/// <summary>Marker keys "file:line" of a prefix (the runner's MarkerLines pattern).</summary>
function Markers(const pDir, pPrefix: string): TArray<string>;
begin
  Result:= TT212.Marks(pDir, '// ' + pPrefix + '-[A-Z0-9-]+');
end;

/// <summary>The "file:line" keys of one rule's findings in the uRt* files of a lint-all on a DB.</summary>
function RuleLines(pFx: TC4Fx; const pDb, pRule: string): TArray<string>;
begin
  Result:= TT212.Keys(TT3.Finds(pFx, ['lint-all', '--db', pDb, '--library-db', PLATFORM_LIB, '--rule', pRule]), pRule, 'uRt');
end;

procedure TDLT210c212RefTypeRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TFile.Exists(PLATFORM_LIB) then
  begin
    FSkip:= 'SKIP: platform library ' + PLATFORM_LIB + ' absent (the runner reads it through the engine manifest)';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t210c212rt');
  try
    TT5.Stage(Fx, 'tests\lint-project\ref-type-rules', 'src');
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('rt.sqlite');
    TT3.Go(Fx, ['index', Src, '--db', Db]);

    for var I: Integer:= 0 to High(TAGGED) do
    begin
      var Got: TArray<string>:= RuleLines(Fx, Db, TAGGED[I]);
      var Want: TArray<string>:= Markers(Src, 'TRIGGER-' + TAGS[I]);
      FRec.Add(FiresId(TAGGED[I], TAGS[I]), TT212.J(Got) = TT212.J(Want), 'got [' + TT212.J(Got) + '] want [' + TT212.J(Want) + ']');
      FRec.Add(ControlId(TAGGED[I]), (Length(Want) > 0) and (Length(Markers(Src, 'CONTROL-' + TAGS[I])) > 0));
      if I = 1 then
      begin
        // is-never-true: OFF by default; two unrelated classes, and the sealed cases on the new fact.
        var OffNever: TArray<TTwinFind>:= TT212.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', PLATFORM_LIB]), 'is-never-true');
        FRec.Add(C_OFF_NEVER, Length(OffNever) = 0, IntToStr(Length(OffNever)) + ' finding(s)');
        var Count: Integer:= 0;
        var DefOn: Boolean:= True;
        var J: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['rules', '--json']).StdOut);
        try
          var Rs: TJSONValue:= (if J = nil then nil else J.FindValue('rules'));
          if Rs = nil then
            Rs:= J;
          if Rs is TJSONArray then
            for var E: TJSONValue in TJSONArray(Rs) do
              if C4Str(E, 'id') = 'is-never-true' then
              begin
                Inc(Count);
                DefOn:= E.FindValue('default_enabled') is not TJSONFalse;
              end;
        finally
          J.Free;
        end;
        FRec.Add(C_CATALOG, (Count = 1) and not DefOn, 'count=' + IntToStr(Count));
        // The fact itself, raw: column 0 of the only row.
        var Sealed: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT directives FROM symbols WHERE name = ''TRtSealed''');
        FRec.Add(C_SEALED, (Sealed.Count = 1) and (Sealed.Cell(0, 'directives') = 'sealed'), 'rows=' + IntToStr(Sealed.Count));
        var Abs: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT count(*) FROM symbols WHERE qualified_name LIKE ''%.NeverAbsolute.B''');
        FRec.Add(C_ABSOLUTE, (Abs.Count > 0) and (Length(Abs.Rows[0]) > 0) and (Abs.Rows[0][0] = '1'), 'rows=' + IntToStr(Abs.Count));
        var Open: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT directives FROM symbols WHERE name = ''TRtOpen''');
        FRec.Add(C_OPEN, (Open.Count = 1) and (Open.Cell(0, 'directives') = ''), 'rows=' + IntToStr(Open.Count));
      end;
    end;
    var OffUnsafe: TArray<TTwinFind>:= TT212.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', PLATFORM_LIB]), 'unsafe-typecast-without-is');
    FRec.Add(C_OFF_UNSAFE, Length(OffUnsafe) = 0, IntToStr(Length(OffUnsafe)) + ' finding(s)');

    var Plain: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', PLATFORM_LIB]);
    for var R: string in ON_RULES do
      FRec.Add('a plain lint-all: ' + R + ' ships ON', Length(TT212.OfRule(Plain, R)) > 0);
    var One: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fx.P('src\uRtUse.pas'), '--db', Db, '--library-db', PLATFORM_LIB]);
    for var R: string in ON_RULES do
      FRec.Add('lint <file> with an index: ' + R + ' fires', Length(TT212.OfRule(One, R)) > 0);

    var Old: string:= Fx.P('old.sqlite');
    TFile.Copy(Db, Old, True);
    TT5.Exec(Old, 'DROP TABLE ref_types');
    var Gone: string:= TT3.Go(Fx, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types'''], False).Both;
    FRec.Add(C_GONE, C4Rx(Gone, '\b0 row'), Gone);
    FRec.Add(C_OLD_ALWAYS, Length(RuleLines(Fx, Old, 'is-always-true')) = 0);
    FRec.Add(C_OLD_NEVER, Length(RuleLines(Fx, Old, 'is-never-true')) = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT210c212RefTypeRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c212RefTypeRulesTest.T1RefTypeRulesCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RefTypeRulesCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT210c212RefTypeRulesTest);

end.
