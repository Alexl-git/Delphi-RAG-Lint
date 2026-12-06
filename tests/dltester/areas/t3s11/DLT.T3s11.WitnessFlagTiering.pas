unit DLT.T3s11.WitnessFlagTiering;

/// <summary>Twin of run_witness_flag_tiering.ps1: an UNPROVABLE witness-flag pairing says POSSIBLE, never suppressed (the middle row of the used-before-assignment ladder; the provable top row belongs to run_uba_witness_pairing_proven). Fixture uWitness.pas: PWitness (a flag set by a non-literal write, so the pairing cannot be proven), PPlain (a may-unassigned read guarded by something that is NOT a witness flag; must STAY a warning) and PDefinite (a definite unassigned read; must STAY an error, the tiering lives only in the may arm). The discriminator is the MESSAGE: the witness case says POSSIBLE and names the flag, the plain case says neither.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner's Check names). The fixture text (tests\dltester\areas\t3s11\fixtures\uWitness.pas.txt, kept as .txt so the index never sees it) is written into a scratch folder and linted by a SPAWNED engine with --rules-dir pointing at the tree's rules folder, stdout and stderr merged as 2&gt;&amp;1; the rows are the `[severity] used-before-assignment: message` lines. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_witness_flag_tiering.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11WitnessFlagTieringTest = class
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
    procedure T1WitnessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common;

type
  /// <summary>One `[severity] used-before-assignment: message` row of the lint output.</summary>
  TRow = record
    Sev: string;
    Msg: string;
  end;

const
  ID_PLAIN_REPORTED = 'a non-witness may-unassigned read is reported';
  ID_PLAIN_WARNING = 'and it STAYS at warning';
  ID_DEF_REPORTED = 'a DEFINITE unassigned read is reported';
  ID_DEF_ERROR = 'and it STAYS an error (tiering never touches the must arm)';
  ID_WIT_REPORTED = 'the witness-flag read is STILL REPORTED (not suppressed)';
  ID_WIT_POSSIBLE = 'the witness-flag read says POSSIBLE, at warning';
  ID_PLAIN_NOT_POSSIBLE = 'the PLAIN may-case does NOT say POSSIBLE';
  ID_NAMES_FLAG = 'and its message NAMES the flag, so the pairing can be checked';

/// <summary>The rows whose message names a variable in double quotes (the runner's RowFor).</summary>
function RowFor(const pRows: TArray<TRow>; const pVar: string): TArray<TRow>;
begin
  Result:= nil;
  for var R: TRow in pRows do
    if C4Rx(R.Msg, '"' + pVar + '"') then
      Result:= Result + [R];
end;

function RowsText(const pRows: TArray<TRow>): string;
begin
  Result:= '';
  for var R: TRow in pRows do
    Result:= Result + (if Result = '' then '' else ' | ') + R.Sev + ' ' + R.Msg;
end;

procedure TDLT3s11WitnessFlagTieringTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11witness');
  try
    Fx.Put('uWitness.pas', TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t3s11\fixtures\uWitness.pas.txt'), TEncoding.ASCII).TrimRight([#13, #10]));
    var LintOut: string:= TT3.Go(Fx, ['lint', Fx.P('uWitness.pas'), '--rules-dir', TDLPaths.Repo('rules')]).Both;
    var Rows: TArray<TRow>:= nil;
    for var M: TMatch in TRegEx.Matches(LintOut, '\[(?<sev>\w+)\]\s+used-before-assignment:\s+(?<msg>[^\r\n]+)') do
    begin
      var R: TRow;
      R.Sev:= M.Groups['sev'].Value;
      R.Msg:= M.Groups['msg'].Value;
      Rows:= Rows + [R];
    end;

    var Plain: TArray<TRow>:= RowFor(Rows, 'XP');
    FRec.Add(ID_PLAIN_REPORTED, Length(Plain) = 1, 'rows=' + RowsText(Plain));
    FRec.Add(ID_PLAIN_WARNING, (Length(Plain) = 1) and SameText(Plain[0].Sev, 'warning'), 'sev=' + RowsText(Plain));
    var Def: TArray<TRow>:= RowFor(Rows, 'XD');
    FRec.Add(ID_DEF_REPORTED, Length(Def) = 1, 'rows=' + RowsText(Def));
    FRec.Add(ID_DEF_ERROR, (Length(Def) = 1) and SameText(Def[0].Sev, 'error'), 'sev=' + RowsText(Def));
    var Wit: TArray<TRow>:= RowFor(Rows, 'XW');
    FRec.Add(ID_WIT_REPORTED, Length(Wit) = 1, 'rows=' + RowsText(Wit));
    FRec.Add(ID_WIT_POSSIBLE, (Length(Wit) = 1) and SameText(Wit[0].Sev, 'warning') and C4Rx(Wit[0].Msg, 'POSSIBLE use before assignment'), 'got ' + RowsText(Wit));
    FRec.Add(ID_PLAIN_NOT_POSSIBLE, (Length(Plain) = 1) and not C4Rx(Plain[0].Msg, 'POSSIBLE'), 'msg=' + RowsText(Plain));
    FRec.Add(ID_NAMES_FLAG, (Length(Wit) = 1) and C4Rx(Wit[0].Msg, 'HaveXW'), 'msg=' + RowsText(Wit));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11WitnessFlagTieringTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11WitnessFlagTieringTest.T1WitnessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1WitnessCheck', [ID_PLAIN_REPORTED, ID_PLAIN_WARNING, ID_DEF_REPORTED, ID_DEF_ERROR, ID_WIT_REPORTED, ID_WIT_POSSIBLE, ID_PLAIN_NOT_POSSIBLE, ID_NAMES_FLAG]);
  TDUnitX.RegisterTestFixture(TDLT3s11WitnessFlagTieringTest);

end.
