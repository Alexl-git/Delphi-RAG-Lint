unit DLT.T4cs3.OverwriteBeforeReadPretry;

/// <summary>Twin of run_overwrite_before_read_pretry.ps1: a nil-init guarding an exception path is not a dead store (deleting it, as the finding advised, crashes): ProtectedSingle, ProtectedMulti, ProtectedAcrossLoop (D15) and the 2026-08-29 shape F OverwrittenInBodyNowSilent are NOT reported by overwrite-before-read, while the positive controls GenuineDead, UnrelatedTry (the overwrite sits above the try) and LoopThenUnrelatedTry still fire.</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1 (ids = the runner Check names). The fixture is fixtures\obr_pretry.txt (extracted verbatim from the runner here-string); one spawned hermetic `lint <file>` call (2>&1). Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_overwrite_before_read_pretry.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3OverwriteBeforeReadPretryTest = class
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
    procedure T1OverwriteBeforeReadPretryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4cs3.Common;

const
  ID_SINGLE = 'ProtectedSingle: the nil-init before try..except is NOT reported';
  ID_MULTI = 'ProtectedMulti: NONE of the five inits before one shared try is reported';
  ID_SHAPEF = 'OverwrittenInBodyNowSilent: shape F, silent since the 2026-08-29 reversal';
  ID_LOOP = 'ProtectedAcrossLoop: inits separated from their try by an unrelated statement are NOT reported (D15)';
  ID_GEN = 'GenuineDead: an ordinary dead store STILL fires';
  ID_UNREL = 'UnrelatedTry: a store before a try that ignores it STILL fires';
  ID_LOOPCTL = 'LoopThenUnrelatedTry: an intervening statement does not excuse a handler that ignores the name (D15 control)';


procedure TDLT4cs3OverwriteBeforeReadPretryTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3obrpretry');
  try
    var Names: TArray<string>:= ['ProtectedSingle', 'ProtectedMulti', 'GenuineDead', 'UnrelatedTry', 'OverwrittenInBodyNowSilent', 'ProtectedAcrossLoop', 'LoopThenUnrelatedTry'];  // dl:ok duplicate-code@b5ea -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
    Fx.Put('uObrPretry.pas', TT4cs3.Fixture('obr_pretry.txt'));
    var Pas: string:= Fx.P('uObrPretry.pas');
    var Out1: string:= TT4cs3.Eng(Fx, ['lint', Pas]).Both;
    var Rows: TArray<string>:= TT4cs3.RowsByRoutine(Pas, Out1, Names, 'overwrite-before-read');
    if Length(Rows) <> Length(Names) then
      Exit;
    FRec.Add(ID_SINGLE, Rows[0] = '', 'rows=' + Rows[0]);
    FRec.Add(ID_MULTI, Rows[1] = '', 'rows=' + Rows[1]);
    FRec.Add(ID_SHAPEF, Rows[4] = '', 'rows=' + Rows[4]);
    FRec.Add(ID_LOOP, Rows[5] = '', 'rows=' + Rows[5]);
    FRec.Add(ID_GEN, Rows[2] <> '', 'rows=' + Rows[2]);
    FRec.Add(ID_UNREL, Rows[3] <> '', 'rows=' + Rows[3]);
    FRec.Add(ID_LOOPCTL, Rows[6] <> '', 'rows=' + Rows[6]);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3OverwriteBeforeReadPretryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3OverwriteBeforeReadPretryTest.T1OverwriteBeforeReadPretryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OverwriteBeforeReadPretryCheck', [
    ID_SINGLE,
    ID_MULTI,
    ID_SHAPEF,
    ID_LOOP,
    ID_GEN,
    ID_UNREL,
    ID_LOOPCTL]);
  TDUnitX.RegisterTestFixture(TDLT4cs3OverwriteBeforeReadPretryTest);

end.