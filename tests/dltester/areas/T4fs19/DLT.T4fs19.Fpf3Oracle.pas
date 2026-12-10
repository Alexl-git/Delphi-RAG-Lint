unit DLT.T4fs19.Fpf3Oracle;

/// <summary>Twin of run_v167_FPF3_oracle.ps1 (1.67 lane FP-F3): the two F3 false-positive fixes that need the INDEX, on tests\fixtures\v167\fpf3\oracle (both rules are OFF by default, so every call passes --rule). prefer-case: a chain over a string-typed field / record member / string[1] alias, compared with string constants of another unit, stays silent, while an ordinal chain still reports. inherited-order: a destructor of a class whose TThread ancestry leaves the unit stays silent, while a plain class with the same shape still reports.</summary>
/// <remarks>Twin of run_v167_FPF3_oracle.ps1. The fixture folder is copied to a scratch folder and indexed into a private DB (`index &lt;src&gt; --db`); a line that must report carries "// FIRE &lt;rule&gt;"; for each rule the twin runs `lint-all --db --config {} --rule &lt;id&gt; --json` (stderr dropped) and asserts the runner's four kinds of check: the DB exists, every FIRE line fires, nothing else of that rule fires ("silent elsewhere"), and at least Min FIRE lines exist (positive control: 2 for prefer-case, 1 for inherited-order). 8 cases today, 1:1 with the runner's Check lines (the loop over FIRE lines is expanded: a changed fixture needs new ids below). Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_FPF3_oracle.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19Fpf3OracleTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One case per Check of the runner.</summary>
    /// <param name="pId">The runner's Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19Fpf3OracleCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common;

type
  /// <summary>One rule under test and its minimum of FIRE lines.</summary>
  TRuleRow = record
    Id: string;
    Min: Integer;
  end;

const
  RULES: array[0..1] of TRuleRow = (
    (Id: 'prefer-case'; Min: 2),
    (Id: 'inherited-order'; Min: 1));

/// <summary>The "file:line rule" keys of every FIRE line of one rule under a folder (the runner's Get-Wanted).</summary>
function Wanted(const pSrc, pRule: string): TArray<string>;
begin
  Result:= nil;
  var Files: TArray<string>:= TDirectory.GetFiles(pSrc, '*.pas', TSearchOption.soAllDirectories);
  for var F: string in Files do
  begin
    var Lines: TArray<string>:= TFile.ReadAllLines(F);
    for var N: Integer:= 0 to High(Lines) do
      if TRegEx.IsMatch(Lines[N], '// FIRE ' + pRule + '\b', [roIgnoreCase]) then
        Result:= Result + [TPath.GetFileName(F) + ':' + IntToStr(N + 1) + ' ' + pRule];
  end;
end;

procedure TDLT4fs19Fpf3OracleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-fpf3');
  try
    Fx.CopyFixture('tests\fixtures\v167\fpf3\oracle', 'src');
    Fx.Put('cfg.json', '{}');
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('oracle.sqlite');
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('fixture indexed', TFile.Exists(Db), 'no DB at ' + Db);
    for var R: TRuleRow in RULES do
    begin
      var Want: TArray<string>:= Wanted(Src, R.Id);
      var Found: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Fx.P('cfg.json'), '--rule', R.Id]);
      var Got: TList<string>:= TList<string>.Create;
      try
        for var F: TTwinFind in Found do
          Got.Add(F.FileName + ':' + IntToStr(F.Line) + ' ' + F.Rule);
        for var W: string in Want do
          FRec.Add('fires ' + W, MatchText(W, Got.ToArray), 'not reported');
        var Extra: string:= '';
        var ExtraCount: Integer:= 0;
        for var G: string in Got do
          if G.EndsWith(' ' + R.Id) and not MatchText(G, Want) then
          begin
            Inc(ExtraCount);
            Extra:= Extra + (if Extra = '' then '' else ', ') + G;
          end;
        FRec.Add(R.Id + ' silent elsewhere (' + IntToStr(Length(Want)) + ' FIRE line(s))', ExtraCount = 0, Extra);
        FRec.Add(R.Id + ' has firing controls (positive control)', Length(Want) >= R.Min, '(' + IntToStr(Length(Want)) + ', need ' + IntToStr(R.Min) + ')');
      finally
        Got.Free;
      end;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs19Fpf3OracleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19Fpf3OracleTest.T1S19Fpf3OracleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S19Fpf3OracleCheck', ['fixture indexed',
    'fires uFpf3Oracle.pas:69 prefer-case', 'fires uFpf3Oracle.pas:75 prefer-case',
    'prefer-case silent elsewhere (2 FIRE line(s))', 'prefer-case has firing controls (positive control)',
    'fires uFpf3Oracle.pas:45 inherited-order', 'inherited-order silent elsewhere (1 FIRE line(s))',
    'inherited-order has firing controls (positive control)']);
  TDUnitX.RegisterTestFixture(TDLT4fs19Fpf3OracleTest);

end.
