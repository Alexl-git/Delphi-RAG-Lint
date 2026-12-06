unit DLT.T4bs2.PublicFieldRecords;

/// <summary>Twin of run_public_field_records.ps1 (DTEST4B slice 2, 1.68): public-field does not flag a public field of a record or packed record, and still flags one on a class and on an object.</summary>
/// <remarks>Spawned `lint <file> --rule public-field --rules-dir <repo rules>`; stdout only (the runner discards stderr). The runner takes its rules from the repo rules folder, so does the twin. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_public_field_records.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2PublicFieldRecordsTest = class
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
    procedure T1PublicFieldRecordsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs2.Common;

procedure TDLT4bs2PublicFieldRecordsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2pfrec');
  try
    TT4.PutFix(Fx, 'uPfRec.pas', 'uPfRec.pas');
    var R: TDLProcResult:= TT3.Go(Fx, ['lint', Fx.P('uPfRec.pas'), '--rule', 'public-field', '--rules-dir', TDLPaths.Repo('rules')]);
    var Hits: TArray<string>:= TT4.LinesMatching(R.StdOut, 'public-field:');
    FRec.Add('R1 a public field on a RECORD is not flagged', not TT4.AtLine(Hits, 8), string.Join(#10, Hits));  // dl:ok magic-literal@74f9 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('R2 a public field on a PACKED RECORD is not flagged', not TT4.AtLine(Hits, 13), string.Join(#10, Hits));  // dl:ok magic-literal@089d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('R3 CONTROL: a public field on a CLASS is flagged', TT4.AtLine(Hits, 18), string.Join(#10, Hits));  // dl:ok large-magic-number@90b1, magic-literal@90b1 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('R4 CONTROL: a public field on an OBJECT is flagged', TT4.AtLine(Hits, 23), string.Join(#10, Hits));  // dl:ok large-magic-number@2ce4, magic-literal@2ce4 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('R5 exactly two findings', Length(Hits) = 2, 'count=' + IntToStr(Length(Hits)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2PublicFieldRecordsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2PublicFieldRecordsTest.T1PublicFieldRecordsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1PublicFieldRecordsCheck', [
    'R1 a public field on a RECORD is not flagged', 'R2 a public field on a PACKED RECORD is not flagged', 'R3 CONTROL: a public field on a CLASS is flagged',
    'R4 CONTROL: a public field on an OBJECT is flagged', 'R5 exactly two findings']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2PublicFieldRecordsTest);

end.
