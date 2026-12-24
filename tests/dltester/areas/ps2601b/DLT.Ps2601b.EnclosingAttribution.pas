unit DLT.Ps2601b.EnclosingAttribution;

/// <summary>Twin of tests\lint-store\enclosing-attribution\verify.ps1 (v0.82 T1): the `dump-refs` diagnostic attributes each Helper call of sample.pas to the routine whose body contains it (Bar for the call in TThing.Bar, Outer for the call in Outer's body, never Helper).</summary>
/// <remarks>The 4 checks of the probe, one test case each (the ids are the probe's problem messages). The fixture folder tests\lint-store\enclosing-attribution is copied to a scratch folder, indexed into a throwaway DB, and `dump-refs sample.pas` is parsed (name|start_line|enclosing_symbol_id|enclosing_symbol_name, stdout only as the probe's 2>$null). Category ps2601b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>verify.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@5035 -- REVIEWED 2026-12-24 PS26-01B: DUnitX fixture shape: the runner calls SetupFixture, TearDownFixture and the provider test by RTTI, the recorder holds the verdicts
  [Category('ps2601b')]
  TDLPs2601bEnclosingAttributionTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Indexes the fixture and reads the refs once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per check of the probe.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1EnclosingAttributionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  ID_COUNT = 'expected >=2 Helper call refs';
  ID_BAR = 'Helper ref attributed to enclosing Bar';
  ID_OUTER = 'Helper ref attributed to enclosing Outer';
  ID_DISTINCT = 'the two Helper refs land in distinct routines';
  FIXTURE_REL = 'tests\lint-store\enclosing-attribution';
  REF_FIELDS = 4;
  HELPER = 'Helper';

type
  /// <summary>One dump-refs line.</summary>
  TRefLine = record
    Encl: string;
    EnclId: Integer;
  end;

/// <summary>The Helper call refs of a dump-refs output (lines that do not have 4 fields are skipped as the probe does).</summary>
function HelperRefs(const pOut: string): TArray<TRefLine>;
begin
  var Acc: TList<TRefLine>:= TList<TRefLine>.Create;
  try
    for var Line: string in pOut.Replace(#13#10, #10).Split([#10]) do
    begin
      var F: TArray<string>:= Line.Split(['|']);
      var Id: Integer:= 0;
      if (Length(F) >= REF_FIELDS) and SameText(F[0], HELPER) and TryStrToInt(F[2], Id) then
      begin
        var R: TRefLine;
        R.Encl:= F[3];
        R.EnclId:= Id;
        Acc.Add(R);
      end;
    end;
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

/// <summary>How many refs are attributed to the named routine with a real symbol id.</summary>
function InRoutine(const pRefs: TArray<TRefLine>; const pName: string): Integer;
begin
  Result:= 0;
  for var R: TRefLine in pRefs do
    if (R.Encl = pName) and (R.EnclId > 0) then
      Inc(Result);
end;

/// <summary>How many different enclosing routine names the refs carry.</summary>
function DistinctEncl(const pRefs: TArray<TRefLine>): Integer;
begin
  var Seen: TList<string>:= TList<string>.Create;
  try
    for var R: TRefLine in pRefs do
      if not Seen.Contains(R.Encl) then
        Seen.Add(R.Encl);
    Result:= Seen.Count;
  finally
    Seen.Free;
  end;
end;

procedure TDLPs2601bEnclosingAttributionTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1EnclosingAttributionCheck');
  var Fx: TC4Fx:= TC4Fx.Create('ps2601b-encl');
  try
    Fx.CopyFixture(FIXTURE_REL, 'case');
    TT3.Go(Fx, ['index', Fx.P('case'), '--db', Fx.Db]);
    var Dump: string:= TT3.Go(Fx, ['dump-refs', Fx.P('case\sample.pas'), '--db', Fx.Db]).StdOut;
    var Refs: TArray<TRefLine>:= HelperRefs(Dump);
    FRec.Add(ID_COUNT, Length(Refs) >= 2, 'helper refs=' + IntToStr(Length(Refs)) + ' out=' + Dump.Replace(#13#10, ' | '));
    FRec.Add(ID_BAR, InRoutine(Refs, 'Bar') >= 1, 'in Bar=' + IntToStr(InRoutine(Refs, 'Bar')));
    FRec.Add(ID_OUTER, InRoutine(Refs, 'Outer') >= 1, 'in Outer=' + IntToStr(InRoutine(Refs, 'Outer')));
    FRec.Add(ID_DISTINCT, (Length(Refs) < 2) or (DistinctEncl(Refs) >= 2), 'distinct=' + IntToStr(DistinctEncl(Refs)));
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2601bEnclosingAttributionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2601bEnclosingAttributionTest.T1EnclosingAttributionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EnclosingAttributionCheck', [ID_COUNT, ID_BAR, ID_OUTER, ID_DISTINCT]);
  TDUnitX.RegisterTestFixture(TDLPs2601bEnclosingAttributionTest);

end.