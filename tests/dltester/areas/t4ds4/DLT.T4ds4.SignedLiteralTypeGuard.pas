unit DLT.T4ds4.SignedLiteralTypeGuard;

/// <summary>Twin of run_signed_literal_type_guard.ps1: a SIGNED numeric const literal still infers its type when a space follows the sign: `Spaced = - 1` is Integer, `NegFloat = - 1.5` Extended, `NegHex = - $1E5` Integer (the operand text is classified, not the whole value); `not True` and `1 + 1` stay untyped (only + and - over a literal qualify).</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1 (ids = the runner Check names without the leading numbers kept). Fixture unit written in Delphi; index and query --json are spawned engines. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_signed_literal_type_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4SignedLiteralTypeGuardTest = class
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
    procedure T1SignedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..6] of string = (
    '1. SANITY: the index exists',
    '1b. SANITY: the no-space form was ALWAYS typed',
    '2. `= - 1` infers Integer',
    '3. `= - 1.5` infers Extended',
    '4. POSITIVE CONTROL: `= - $1E5` is Integer, not Extended',
    '5. POSITIVE CONTROL: `not True` stays untyped',
    '6. POSITIVE CONTROL: `1 + 1` stays untyped');
  SRC_TEXT =
    'unit uConsts;'#10'interface'#10'const'#10'  Tight    = -2;'#10'  Spaced   = - 1;'#10'  NegFloat = - 1.5;'#10'  NegHex   = - $1E5;'#10 +
    '  NotTrue  = not True;'#10'  Sum      = 1 + 1;'#10'implementation'#10'end.'#10;

/// <summary>The runner's SigOf: the first "signature" value of `query --name pName --json`, or the text &lt;none&gt;.</summary>
function SigOf(pFx: TC4Fx; const pDb, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(TT3.Go(pFx, ['query', '--name', pName, '--db', pDb, '--json']).StdOut, '"signature"\s*:\s*"([^"]*)"');
  Result:= (if M.Success then M.Groups[1].Value else '<none>');
end;

/// <summary>PowerShell -like 'Integer*' (case-insensitive prefix).</summary>
function Typed(const pSig, pType: string): Boolean;
begin
  Result:= pSig.StartsWith(pType, True);
end;

/// <summary>The runner's untyped test: present and starting with '='.</summary>
function Untyped(const pSig: string): Boolean;
begin
  Result:= (pSig <> '<none>') and pSig.TrimLeft.StartsWith('=');
end;

procedure TDLT4ds4SignedLiteralTypeGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4signedlit');
  try
    TT4s4.Put(Fx.P('src\uConsts.pas'), SRC_TEXT);
    var Db: string:= Fx.P('c.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add(IDS[0], TFile.Exists(Db), '');
    var Tight: string:= SigOf(Fx, Db, 'Tight');
    FRec.Add(IDS[1], Typed(Tight, 'Integer'), 'Tight => ''' + Tight + '''');
    var Spaced: string:= SigOf(Fx, Db, 'Spaced');
    FRec.Add(IDS[2], Typed(Spaced, 'Integer'), 'Spaced => ''' + Spaced + '''');
    var NegF: string:= SigOf(Fx, Db, 'NegFloat');
    FRec.Add(IDS[3], Typed(NegF, 'Extended'), 'NegFloat => ''' + NegF + '''');
    var NegH: string:= SigOf(Fx, Db, 'NegHex');
    FRec.Add(IDS[4], Typed(NegH, 'Integer'), 'NegHex => ''' + NegH + '''');
    var NotT: string:= SigOf(Fx, Db, 'NotTrue');
    FRec.Add(IDS[5], Untyped(NotT), 'NotTrue => ''' + NotT + '''');
    var Sum: string:= SigOf(Fx, Db, 'Sum');
    FRec.Add(IDS[6], Untyped(Sum), 'Sum => ''' + Sum + '''');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4SignedLiteralTypeGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4SignedLiteralTypeGuardTest.T1SignedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SignedCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4SignedLiteralTypeGuardTest);

end.
