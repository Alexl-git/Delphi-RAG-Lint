unit DLT.T4as4.UbaWitnessPairingProven;

/// <summary>Twin of run_uba_witness_pairing_proven.ps1: a may-unassigned read paired with a proven witness flag is silent only when all five clauses hold; each broken clause brings the finding back worded POSSIBLE, and controls keep the silence honest.</summary>
/// <remarks>Same 16 checks as the runner: one spawned text-mode `lint &lt;file&gt; --rules-dir` of the single fixture unit; severities and messages read with the runner's regex. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uba_witness_pairing_proven.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UbaWitnessPairingProvenTest = class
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
    procedure T4WitnessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T4as1.Common,
  DLT.T4as3.Common,
  DLT.T4as4.Fixtures;

type
  TStrPair = array[0..1] of string;

const
  PAIRS: array[0..5] of TStrPair = (
    ('clause 2  flag never initialised (stack garbage reads True)', 'xni'),
    ('clause 3  non-literal write (HaveX := HaveX or Retry)', 'xnl'),
    ('clause 3  flag passed to a call (var-param define)', 'xca'),
    ('clause 4  flag set from a NESTED routine', 'xnd'),
    ('clause 5  a stray ":= True" site that does not assign X', 'xss'),
    ('clause 1  the flag is a var PARAMETER', 'xvp'));

type
  TRow = record
    Sev: string;
    Msg: string;
  end;

function RowsFor(const pRows: TArray<TRow>; const pVar: string): TArray<TRow>;
begin
  Result:= nil;
  for var R: TRow in pRows do
    if R.Msg.ToLower.Contains('"' + pVar + '"') then
      Result:= Result + [R];
end;

procedure TDLT4as4UbaWitnessPairingProvenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4witness');
  try
    Fx.Put('uProven.pas', TT44Fix.UbaWitnessPairingProven1);
    var Out: string:= TT4.Go(Fx, ['lint', Fx.P('uProven.pas'), '--rules-dir', TT43.Rules]).Both;
    var Rows: TArray<TRow>:= nil;
    for var M: TMatch in TRegEx.Matches(Out, '\[(?<sev>\w+)\]\s+used-before-assignment:\s+(?<msg>[^\r\n]+)') do
    begin
      var R: TRow;
      R.Sev:= M.Groups['sev'].Value;
      R.Msg:= M.Groups['msg'].Value;
      Rows:= Rows + [R];
    end;
    FRec.Add('all five clauses hold -> SILENT', Length(RowsFor(Rows, 'xpv')) = 0, 'rows=' + IntToStr(Length(RowsFor(Rows, 'xpv'))));
    for var PI: Integer:= 0 to High(PAIRS) do
    begin
      var P: TStrPair:= PAIRS[PI];
      var R: TArray<TRow>:= RowsFor(Rows, P[1]);
      FRec.Add(P[0] + ' -> still reported', Length(R) >= 1, 'rows=' + IntToStr(Length(R)));
      FRec.Add(P[0] + ' -> and says POSSIBLE', (Length(R) >= 1) and R[0].Msg.Contains('POSSIBLE use before assignment'), 'rows=' + IntToStr(Length(R)));
    end;
    var Nw: TArray<TRow>:= RowsFor(Rows, 'xnw');
    FRec.Add('a may-unassigned read with NO witness flag is still reported', Length(Nw) = 1, 'rows=' + IntToStr(Length(Nw)));
    FRec.Add('and it does NOT say POSSIBLE (no pairing was recognised)', (Length(Nw) = 1) and not Nw[0].Msg.Contains('POSSIBLE'), 'rows=' + IntToStr(Length(Nw)));
    var Df: TArray<TRow>:= RowsFor(Rows, 'xdf');
    FRec.Add('a DEFINITE unassigned read is still an error', (Length(Df) = 1) and (Df[0].Sev = 'error'), 'rows=' + IntToStr(Length(Df)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4UbaWitnessPairingProvenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UbaWitnessPairingProvenTest.T4WitnessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4WitnessCheck', ['all five clauses hold -> SILENT',
    'clause 2  flag never initialised (stack garbage reads True) -> still reported', 'clause 2  flag never initialised (stack garbage reads True) -> and says POSSIBLE',
    'clause 3  non-literal write (HaveX := HaveX or Retry) -> still reported', 'clause 3  non-literal write (HaveX := HaveX or Retry) -> and says POSSIBLE',
    'clause 3  flag passed to a call (var-param define) -> still reported', 'clause 3  flag passed to a call (var-param define) -> and says POSSIBLE',
    'clause 4  flag set from a NESTED routine -> still reported', 'clause 4  flag set from a NESTED routine -> and says POSSIBLE',
    'clause 5  a stray ":= True" site that does not assign X -> still reported', 'clause 5  a stray ":= True" site that does not assign X -> and says POSSIBLE',
    'clause 1  the flag is a var PARAMETER -> still reported', 'clause 1  the flag is a var PARAMETER -> and says POSSIBLE',
    'a may-unassigned read with NO witness flag is still reported', 'and it does NOT say POSSIBLE (no pairing was recognised)', 'a DEFINITE unassigned read is still an error']);
  TDUnitX.RegisterTestFixture(TDLT4as4UbaWitnessPairingProvenTest);

end.
