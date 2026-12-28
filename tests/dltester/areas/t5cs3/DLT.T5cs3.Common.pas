unit DLT.T5cs3.Common;

/// <summary>Shared recorder of area t5cs3: the plugin test programs (tests\*Tests.dpr) ported into DLTester keep their own Check(name, ok) calls; each call is recorded in order as check C01, C02, ... and one DUnitX test case per recorded check asserts it.</summary>
/// <remarks>Why sequence ids and not the check names: several programs build names in loops or with Format, so a static name list would drift from the code. The check NAME is in the failure message, and every test also asserts the total count, so a program that gains or loses a check fails every case until the twin's expected count is updated. Not thread-safe: Check is called from the fixture thread only (the ported programs check after joining their workers).</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Ordered recorder of one ported test program's checks.</summary>
  TS3Rec = class
  strict private
    FExpected: Integer;
    FNames: TList<string>;
    FOk: TList<Boolean>;
  public
    /// <summary>Creates an empty recorder.</summary>
    /// <param name="pExpected">Number of checks the program makes when it runs to the end.</param>
    constructor Create(pExpected: Integer);
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Records the next check.</summary>
    /// <param name="pName">The program's check name (shown on failure).</param>
    /// <param name="pOk">The check verdict.</param>
    procedure Add(const pName: string; pOk: Boolean);
    /// <summary>Number of checks so far.</summary>
    /// <returns>The count.</returns>
    function Count: Integer;
    /// <summary>What is red from a position on.</summary>
    /// <param name="pFrom">Count before the first check to look at.</param>
    /// <returns>Their names, '' = all green.</returns>
    function RedFrom(pFrom: Integer): string;
    /// <summary>Takes back the checks from a position on, before they are made again.</summary>
    /// <param name="pCount">Number of checks that stay.</param>
    procedure CutTo(pCount: Integer);
    /// <summary>Asserts check pId (C01 ...) ran and passed, and that the program made exactly the expected number of checks.</summary>
    /// <param name="pId">Sequence id from S3Ids.</param>
    procedure AssertCheck(const pId: string);
  end;

/// <summary>The case ids C01 .. Cnn for TC4Registry.</summary>
/// <param name="pCount">Number of checks.</param>
/// <returns>The ids, two digits (three from 100).</returns>
function S3Ids(pCount: Integer): TArray<string>;

/// <summary>Records a check on the current recorder (GS3Rec); a no-op when no recorder is set.</summary>
/// <param name="pName">Check name.</param>
/// <param name="pOk">Verdict.</param>
procedure S3Check(const pName: string; pOk: Boolean);

/// <summary>Runs a group of checks that hold a time limit; on a full machine a red group is measured again with the same limits (DLT.UnderLoad).</summary>
/// <param name="pName">Name of the group, for the note.</param>
/// <param name="pGroup">Makes the checks through S3Check, always the same number of them.</param>
procedure S3Timed(const pName: string; const pGroup: TProc);

var
  /// <summary>Recorder the ported program's Check writes to; set by the fixture while its program runs.</summary>
  GS3Rec: TS3Rec = nil;  // dl:ok mutable-global-variable@69ea -- REVIEWED 2026-12-07 DTEST5C: the recorder / scratch folder of the ported program running now; set and cleared by its fixture only
  /// <summary>Scratch folder of the running ported program (a DLT.Temp test dir); stands in for the program's temp folder.</summary>
  GS3Temp: string = '';  // dl:ok mutable-global-variable@bc23 -- REVIEWED 2026-12-07 DTEST5C: the recorder / scratch folder of the ported program running now; set and cleared by its fixture only

implementation

uses
  DUnitX.TestFramework,
  DLT.UnderLoad;

const
  ID_PREFIX = 'C';
  ID_WIDE = 100;

function IdOf(pIndex: Integer): string;
begin
  Result:= ID_PREFIX + (if pIndex >= ID_WIDE then IntToStr(pIndex) else Format('%.2d', [pIndex]));
end;

function S3Ids(pCount: Integer): TArray<string>;
begin
  SetLength(Result, pCount);
  for var I: Integer:= 1 to pCount do
    Result[I - 1]:= IdOf(I);
end;

procedure S3Check(const pName: string; pOk: Boolean);
begin
  if Assigned(GS3Rec) then
    GS3Rec.Add(pName, pOk);
end;

procedure S3Timed(const pName: string; const pGroup: TProc);
begin
  if not Assigned(GS3Rec) then Exit;
  var From: Integer:= GS3Rec.Count;
  TDLUnderLoad.Measure(pName,  // dl:ok function-result-ignored@0000 -- REVIEWED 2026-12-27 TESTS311: the verdicts are in the recorder, AssertCheck reads them there
    function: string
    begin
      GS3Rec.CutTo(From);
      pGroup();
      Result:= GS3Rec.RedFrom(From);
    end);
end;

constructor TS3Rec.Create(pExpected: Integer);
begin
  inherited Create;
  FExpected:= pExpected;
  FNames:= TList<string>.Create;
  FOk:= TList<Boolean>.Create;
end;

destructor TS3Rec.Destroy;
begin
  FNames.Free;
  FOk.Free;
  inherited Destroy;
end;

procedure TS3Rec.Add(const pName: string; pOk: Boolean);
begin
  FNames.Add(pName);
  FOk.Add(pOk);
end;

function TS3Rec.Count: Integer;
begin
  Result:= FOk.Count;
end;

function TS3Rec.RedFrom(pFrom: Integer): string;
begin
  Result:= '';
  for var I: Integer:= pFrom to FOk.Count - 1 do
    if not FOk[I] then Result:= Result + '[' + FNames[I] + '] ';
end;

procedure TS3Rec.CutTo(pCount: Integer);
begin
  FNames.Count:= pCount;
  FOk.Count:= pCount;
end;

procedure TS3Rec.AssertCheck(const pId: string);
begin
  var N: Integer:= StrToIntDef(Copy(pId, Length(ID_PREFIX) + 1, MaxInt), 0);
  Assert.IsTrue((N >= 1) and (N <= FOk.Count), 'check ' + pId + ' never ran (the program stopped after ' + IntToStr(FOk.Count) + ' checks)');  // dl:ok manual-inrange@8d43 -- REVIEWED 2026-12-07 DTEST5C: reads as the never-ran guard it is
  Assert.IsTrue(FOk[N - 1], pId + ' [' + FNames[N - 1] + '] failed');
  Assert.AreEqual<Integer>(FExpected, FOk.Count, 'the program made ' + IntToStr(FOk.Count) + ' checks, the twin expects ' + IntToStr(FExpected));
end;

end.
