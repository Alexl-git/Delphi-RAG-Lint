unit DLT.T2i1.SlzIdxFp;

/// <summary>index-possibly-out-of-range with --db: an index passed to another unit's routine that takes it BY VALUE stays proven (CountRuns in BvUse is silent), while the control CtlCountRuns (a VAR parameter) is reported.</summary>
/// <remarks>Twin of tests\autotest\run_v153_SLZ-IDXFP.ps1 (3 tests, same expectations). Fixture tests\lint\index-possibly-out-of-range-byval (two units) is copied into a scratch folder with a {} drag-lint.json and indexed; the finding lines are mapped to the function that owns them. The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v153_SLZ-IDXFP.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1SlzIdxFpTest = class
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
    procedure I1SlzIdxFpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T2i1.Common;

const
  Rule = 'index-possibly-out-of-range';

procedure TDLT2i1SlzIdxFpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2islz');
  try
    Fx.CopyFixture('tests\lint\index-possibly-out-of-range-byval');
    Fx.Put('drag-lint.json', '{}');
    var Db: string:= Fx.P('idxbv.sqlite');
    Fx.Index(Fx.Work, Db);
    var Unit_: string:= Fx.P('BvUse.pas');
    var Txt: string:= TT2i.Eng(Fx, ['lint', Unit_, '--db', Db, '--rule', Rule, '--json']).StdOut;
    var Found: TArray<string>:= TT2i.OfRule(TT2i.FoundOf(Txt), Rule);
    var Lines: TArray<string>:= TFile.ReadAllLines(Unit_);
    var Owner: TArray<string>:= nil;
    SetLength(Owner, Length(Lines) + 1);
    var Cur: string:= '';
    for var N: Integer:= 0 to High(Lines) do
    begin
      var M: TMatch:= TRegEx.Match(Lines[N], '^function\s+(\w+)');
      if M.Success then
        Cur:= M.Groups[1].Value;
      Owner[N + 1]:= Cur;
    end;
    var Hit: TArray<string>:= nil;
    for var F: string in Found do
    begin
      var Line: Integer:= StrToIntDef(F.Substring(F.IndexOf(':') + 1, F.IndexOf(' ') - F.IndexOf(':') - 1), 0);
      if (Line > 0) and (Line <= High(Lines) + 1) then
        Hit:= Hit + [Owner[Line]];
    end;
    FRec.Add('db', TFile.Exists(Db), 'the index was not read (no database): ' + TT2i.Join(Found));
    FRec.Add('silent', not TT2i.Has(Hit, 'CountRuns'), 'CountRuns is reported: ' + TT2i.Join(Hit));
    FRec.Add('control', TT2i.Has(Hit, 'CtlCountRuns'), 'CtlCountRuns is not reported: ' + TT2i.Join(Hit));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2i1SlzIdxFpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1SlzIdxFpTest.I1SlzIdxFpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('I1SlzIdxFpCheck', ['db', 'silent', 'control']);
  TDUnitX.RegisterTestFixture(TDLT2i1SlzIdxFpTest);

end.
