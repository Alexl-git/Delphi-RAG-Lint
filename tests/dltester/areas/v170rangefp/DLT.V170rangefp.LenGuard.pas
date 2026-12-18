unit DLT.V170rangefp.LenGuard;

/// <summary>INBOX-index-range-length-relation item 1 (dl-console Writes.pas StartsWithWords):
/// `if Length(A) < Length(B) then Exit; for I := 0 to High(B) do A[I]` is silent, also mirrored
/// (`Length(B) > Length(A)`). Positive controls: no guard, the guard the wrong way round and B rewritten
/// between the guard and the loop still fire.</summary>
/// <remarks>Fixture areas\v170rangefp\fixtures\uRange.txt; its lines are found by their // G1 .. markers
/// (each marker sits on the for line and the access line), never hard-coded. The engine runs in-process
/// (TTwinKit.Lint). Category v170rangefp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>index-possibly-out-of-range length-guard checks.</summary>
  [TestFixture]
  [Category('v170rangefp')]
  TDLTV170rangefpLenGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Lints the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure LenGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Paths,
  DLT.TwinKit;

const
  CFixture = 'tests\dltester\areas\v170rangefp\fixtures\uRange.txt';
  CRule = 'index-possibly-out-of-range';

/// <summary>How many findings of the rule sit on a fixture line carrying the marker pMarker.</summary>
function CountAt(const pText, pMarker: string; const pAll: TArray<TTwinFind>): Integer;
begin
  Result:= 0;
  var L: TStringList:= TStringList.Create;
  try
    L.Text:= pText;
    for var F: TTwinFind in pAll do
      if (F.Rule = CRule) and (F.Line >= 1) and (F.Line <= L.Count) and L[F.Line - 1].Contains(pMarker) then
        Inc(Result);
  finally
    L.Free;
  end;
end;

procedure TDLTV170rangefpLenGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v170rangefp');
  try
    var Txt: string:= TFile.ReadAllText(TDLPaths.Repo(CFixture), TEncoding.ASCII);
    Fx.Put('uRange.pas', Txt);
    var All: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint', Fx.P('uRange.pas'), '--rule', CRule]);
    var Det: string:= 'findings=' + IntToStr(Length(All));
    FRec.Add('G1 Length(A) < Length(B) then Exit guards A[I] up to High(B)', CountAt(Txt, '// G1', All) = 0, Det);
    FRec.Add('G2 mirrored Length(B) > Length(A) then Exit is a guard too', CountAt(Txt, '// G2', All) = 0, Det);
    FRec.Add('C1 control: no length guard still fires', CountAt(Txt, '// C1', All) = 1, Det);
    FRec.Add('C2 control: the guard the wrong way round still fires', CountAt(Txt, '// C2', All) = 1, Det);
    FRec.Add('C3 control: B rewritten after the guard still fires', CountAt(Txt, '// C3', All) = 1, Det);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV170rangefpLenGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV170rangefpLenGuardTest.LenGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('LenGuardCheck', ['G1 Length(A) < Length(B) then Exit guards A[I] up to High(B)',
    'G2 mirrored Length(B) > Length(A) then Exit is a guard too', 'C1 control: no length guard still fires',
    'C2 control: the guard the wrong way round still fires', 'C3 control: B rewritten after the guard still fires']);
  TDUnitX.RegisterTestFixture(TDLTV170rangefpLenGuardTest);

end.