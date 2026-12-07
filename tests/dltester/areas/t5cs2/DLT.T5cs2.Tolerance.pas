unit DLT.T5cs2.Tolerance;

/// <summary>Twin of tests\preprocess\run_tolerance.ps1 (v1.2.1 preprocessor port change #5, the dcc-tolerance pass): the engine verb `preprocess-file --file F --tolerances` is spawned on each tests\preprocess\fixtures\tolerance\*.pas fixture and its bytes are compared with the frozen *.pas.expected snapshot.</summary>
/// <remarks>25 runner checks -> 25 tests, 1:1 (ids = the runner's check names): per fixture the offset-identity length check, the byte-identical-to-snapshot check and the edited / negative check, plus the opt-in check (no --tolerances = untouched). stdout is captured through cmd.exe /c ... > file (the runner's Run-Redirected) so the bytes are not re-decoded; every path of the call is free of spaces. Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_tolerance.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2ToleranceTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure ToleranceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

type
  TCase = record
    Name: string;
    Edited: Boolean;
  end;

const
  CASES: array[0..7] of TCase = (
    (Name: 'tol_a_spaces.pas'; Edited: True),
    (Name: 'tol_a_cr.pas'; Edited: True),
    (Name: 'tol_a_externalsym.pas'; Edited: True),
    (Name: 'tol_a_neg_continuation.pas'; Edited: False),
    (Name: 'tol_b_comment.pas'; Edited: True),
    (Name: 'tol_b_cr.pas'; Edited: True),
    (Name: 'tol_b_neg_follower.pas'; Edited: False),
    (Name: 'tol_scanner_neg.pas'; Edited: False));
  ID_OPT_IN = 'opt-in: WITHOUT --tolerances the fixture passes through untouched';

function IdLen(const pName: string): string;
begin
  Result:= pName + ': Length(out) == Length(in) [OFFSET-IDENTITY]';
end;

function IdSnap(const pName: string): string;
begin
  Result:= pName + ': byte-identical to frozen snapshot';
end;

function IdEdit(const pName: string; pEdited: Boolean): string;
begin
  if pEdited then  // dl:ok ifthen-to-if-expression@f9f1 -- REVIEWED 2026-12-07 DTEST5C-LINT: kept as a statement as ported from the legacy script
    Result:= pName + ': a '';'' replacement actually happened'
  else
    Result:= pName + ': negative case untouched';
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

/// <summary>The runner's Run-Pascal: preprocess-file redirected to a file, bytes read back.</summary>
function RunPascal(pFx: TC4Fx; const pFixture: string; pTolerances: Boolean): TBytes;
begin
  var OutFile: string:= pFx.P('out.bin');
  var A: TArray<string>:= ['/c', TT3.Exe, 'preprocess-file', '--file', pFixture];
  if pTolerances then
    A:= A + ['--tolerances'];
  A:= A + ['>', OutFile];
  TDLProcess.Run('cmd.exe', A, pFx.Work, 120000);  // dl:ok large-magic-number@3fa6 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  Result:= TFile.ReadAllBytes(OutFile);
end;

procedure TDLT5cs2ToleranceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs2tol');
  try
    var TolDir: string:= TDLPaths.Repo('tests\preprocess\fixtures\tolerance');
    for var C in CASES do
    begin
      var F: string:= TPath.Combine(TolDir, C.Name);
      var Inp: TBytes:= TFile.ReadAllBytes(F);
      var Expected: TBytes:= TFile.ReadAllBytes(F + '.expected');
      var Outp: TBytes:= RunPascal(Fx, F, True);
      FRec.Add(IdLen(C.Name), Length(Outp) = Length(Inp), Format('out %d in %d', [Length(Outp), Length(Inp)]));
      FRec.Add(IdSnap(C.Name), SameBytes(Outp, Expected), Format('out %d expected %d', [Length(Outp), Length(Expected)]));
      if C.Edited then
        FRec.Add(IdEdit(C.Name, True), not SameBytes(Outp, Inp))
      else
        FRec.Add(IdEdit(C.Name, False), SameBytes(Outp, Inp));
    end;
    var F2: string:= TPath.Combine(TolDir, 'tol_b_cr.pas');
    FRec.Add(ID_OPT_IN, SameBytes(RunPascal(Fx, F2, False), TFile.ReadAllBytes(F2)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5cs2ToleranceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs2ToleranceTest.ToleranceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure RegisterIds;
begin
  var Ids: TArray<string>:= nil;
  for var C in CASES do
    Ids:= Ids + [IdLen(C.Name), IdSnap(C.Name), IdEdit(C.Name, C.Edited)];
  Ids:= Ids + [ID_OPT_IN];
  TC4Registry.Add('ToleranceCheck', Ids);
end;

initialization
  RegisterIds;
  TDUnitX.RegisterTestFixture(TDLT5cs2ToleranceTest);

end.
