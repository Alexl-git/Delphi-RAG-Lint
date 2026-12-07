unit DLT.T4ds6.UsagesAccessTag;

/// <summary>Twin of run_usages_access_tag.ps1: `usages` marks a readwrite / var site (Inc(C.F), C.Bump(C.F)) with its access mode in the JSON row and in the text row, and a plain read / write carries no tag.</summary>
/// <remarks>All 4 checks (1:1). Fixture uCnt.pas.txt indexed into a scratch DB; stdout only (the runner discards stderr). Spawned engine. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_usages_access_tag.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6UsagesAccessTagTest = class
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
    procedure T1UsagesAccessTagCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

procedure TDLT4ds6UsagesAccessTagTest.SetupFixture;
const
  CMinRows = 3;
  CMinUntagged = 2;
  CShow = 600;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6accesstag');
  try
    Fx.Put('uCnt.pas', TT46.Fix('uCnt.pas.txt'));
    TT46.IxMust(Fx);
    var Raw: string:= TT3.Go(Fx, ['usages', '--name', 'TCnt.FCount', '--db', Fx.Db, '--format', 'json']).StdOut;
    var J: TJSONValue:= TT46.Parse(Raw);
    var Rows: TArray<TJSONObject>:= C4Objs(J, 'reads') + C4Objs(J, 'writes') + C4Objs(J, 'calls');
    var Tagged: Integer:= 0;
    var Modes: string:= ',';
    for var R: TJSONObject in Rows do
      if R.FindValue('access') <> nil then
      begin
        Inc(Tagged);
        Modes:= Modes + C4Str(R, 'access') + ',';
      end;
    FRec.Add('1 control: the document carries rows for FCount', Length(Rows) >= CMinRows, Copy(Raw, 1, CShow));
    FRec.Add('2 an Inc / var-argument site carries "access" (readwrite or var)', Modes.Contains(',readwrite,') or Modes.Contains(',var,'), 'modes=' + Modes);
    FRec.Add('3 the plain write (C.FCount := 0) and the plain read carry NO access tag', (Length(Rows) - Tagged) >= CMinUntagged, Format('rows=%d tagged=%d', [Length(Rows), Tagged]));
    var T: string:= TT3.Go(Fx, ['usages', '--name', 'TCnt.FCount', '--db', Fx.Db, '--width', 'wide']).StdOut;
    FRec.Add('4 the text rows show [readwrite] or [var]', T.Contains('[readwrite]') or T.Contains('[var]'), T);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6UsagesAccessTagTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6UsagesAccessTagTest.T1UsagesAccessTagCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsagesAccessTagCheck', ['1 control: the document carries rows for FCount',
    '2 an Inc / var-argument site carries "access" (readwrite or var)',
    '3 the plain write (C.FCount := 0) and the plain read carry NO access tag',
    '4 the text rows show [readwrite] or [var]']);
  TDUnitX.RegisterTestFixture(TDLT4ds6UsagesAccessTagTest);

end.
