unit DLT.T5bs1.EnumTypeMarker;

/// <summary>Twin of tests\lint-project\enum-type-marker\run_enum_type_marker.ps1: ONE type-level dl:ok enum-ordinal-cast on the declaration silences the rule for every cast of the type in another unit (file lint --db and lint-all), is not reported unused, and the casts fire again once the marker is removed.</summary>
/// <remarks>11 Checks -> 11 tests. Both fixture units are copied to scratch; the marker removal is a rewrite of the scratch copy WITHOUT a re-index (as the runner). Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_enum_type_marker.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1EnumTypeMarkerTest = class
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
    procedure T1EnumTypeMarkerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'enum-ordinal-cast';
  MARK = '// dl:ok enum-ordinal-cast -- REVIEWED 2026-10-28 ordinals mirror the wire protocol';
  IDS: array[0..10] of string = ('index exits 0', 'run 1 positive control: TFreeCmd(1) fires', 'run 1 TMarkedCmd(1) silenced by the type marker in another unit',
    'run 1 Ord(M) = 2 silenced by the type marker in another unit', 'run 2 type marker is NOT reported unused by a file-scoped run',
    'run 3 lint-all: TFreeCmd(1) fires', 'run 3 lint-all: TMarkedCmd casts silent', 'run 3 lint-all: type marker NOT reported unused',
    'fixture spells the marker', 'run 4 marker removed -> TMarkedCmd(1) fires', 'run 4 marker removed -> Ord(M) = 2 fires');

/// <summary>Number of findings in a leaf file at a line.</summary>
function CountAt(const pSet: TArray<TTwinFind>; const pLeaf: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pSet do
    if (F.FileName = pLeaf) and (F.Line = pLine) then
      Inc(Result);
end;

procedure TDLT5bs1EnumTypeMarkerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1enumtypemarker');
  try
    TT5.Stage(Fx, 'tests\lint-project\enum-type-marker', 'src');
    var Decl: string:= Fx.Text('src\uEnumDecl.pas');
    var Use: string:= Fx.Text('src\uEnumUse.pas');
    var TypeLine: Integer:= TT5.OneLine(Decl, 'TMarkedCmd = (');
    var MCast: Integer:= TT5.OneLine(Use, 'CONTROL-MARKED-CAST');
    var MOrd: Integer:= TT5.OneLine(Use, 'CONTROL-MARKED-ORD');
    var FCast: Integer:= TT5.OneLine(Use, 'TRIGGER-FREE-CAST');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    FRec.Add(IDS[0], Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var C1: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint', Fx.P('src\uEnumUse.pas'), '--db', Fx.Db]), RULE);
    FRec.Add(IDS[1], CountAt(C1, 'uEnumUse.pas', FCast) = 1, 'count=' + IntToStr(Length(C1)));
    FRec.Add(IDS[2], CountAt(C1, 'uEnumUse.pas', MCast) = 0);
    FRec.Add(IDS[3], CountAt(C1, 'uEnumUse.pas', MOrd) = 0);
    var R2: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint', Fx.P('src\uEnumDecl.pas'), '--db', Fx.Db]), 'review-marker-unused');
    FRec.Add(IDS[4], CountAt(R2, 'uEnumDecl.pas', TypeLine) = 0);
    var R3: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Fx.Db]);
    var C3: TArray<TTwinFind>:= TT5.OfRule(R3, RULE);
    FRec.Add(IDS[5], CountAt(C3, 'uEnumUse.pas', FCast) = 1, 'count=' + IntToStr(Length(C3)));
    FRec.Add(IDS[6], CountAt(C3, 'uEnumUse.pas', MCast) + CountAt(C3, 'uEnumUse.pas', MOrd) = 0);
    FRec.Add(IDS[7], CountAt(TT5.OfRule(R3, 'review-marker-unused'), 'uEnumDecl.pas', TypeLine) = 0);
    FRec.Add(IDS[8], Decl.Contains(MARK));
    Fx.Put('src\uEnumDecl.pas', Decl.Replace(MARK, '// marker removed'));  // dl:ok duplicate-code@aab9 -- REVIEWED 2026-12-07 DTEST5B: parallel check blocks mirror the runner step for step
    var C4: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint', Fx.P('src\uEnumUse.pas'), '--db', Fx.Db]), RULE);
    FRec.Add(IDS[9], CountAt(C4, 'uEnumUse.pas', MCast) = 1, 'count=' + IntToStr(Length(C4)));
    FRec.Add(IDS[10], CountAt(C4, 'uEnumUse.pas', MOrd) = 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1EnumTypeMarkerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1EnumTypeMarkerTest.T1EnumTypeMarkerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EnumTypeMarkerCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT5bs1EnumTypeMarkerTest);

end.
