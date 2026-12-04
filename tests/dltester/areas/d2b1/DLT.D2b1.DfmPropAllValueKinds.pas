unit DLT.D2b1.DfmPropAllValueKinds;

/// <summary>Every non-string DFM property value kind is searchable with `query --text --source dfm`
/// (number, boolean, identifier, set), the string kind still is, a binary blob is NOT indexed, and a
/// very long set value is truncated at the cap (head findable, tail absent) rather than dropped.</summary>
/// <remarks>Twin of tests\autotest\run_dfm_prop_all_value_kinds.ps1 (9 checks -> 9 tests, same
/// expectations; the .pas text is areas\d2b1\fixtures\uForm.pas.txt, the .dfm is built in code because
/// it embeds the 80-member long set). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_dfm_prop_all_value_kinds.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDfmValueKindsTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexCode: Integer;
    function CountText(const pPhrase: string): Integer;
  public
    /// <summary>Builds and indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>number: 'Left = 8' is findable by its value.</summary>
    [Test] procedure NumberFindable;
    /// <summary>boolean: 'False' is findable.</summary>
    [Test] procedure BooleanFindable;
    /// <summary>identifier: 'clZzTestColor' is findable.</summary>
    [Test] procedure IdentifierFindable;
    /// <summary>set: 'akZzLeft' is findable.</summary>
    [Test] procedure SetMemberFindable;
    /// <summary>CONTROL: the string value that already worked still does.</summary>
    [Test] procedure StringStillFindable;
    /// <summary>NEGATIVE: the binary blob hex is NOT in the text index.</summary>
    [Test] procedure BlobNotIndexed;
    /// <summary>CAP: the head of a long set is still findable (truncated, not dropped).</summary>
    [Test] procedure LongSetHeadFindable;
    /// <summary>CAP: the tail past the 256-char cap is absent.</summary>
    [Test] procedure LongSetTailAbsent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.D2b1.Common,
  DLT.Engine,
  DLT.FX,
  DLT.Misc,
  DLT.WorkDir;

const
  LONG_SET_MEMBERS = 80;  // the runner's 80-member set, far past the 256-char cap

function TDLD2bDfmValueKindsTest.CountText(const pPhrase: string): Integer;
begin
  Result:= 0;
  var Raw: string:= TDLEngine.Run(['query', '--text', pPhrase, '--source', 'dfm', '--db', FDb, '--json'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  if B < 0 then
    Exit;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(B));
  try
    if Root is TJSONArray then
      Result:= TJSONArray(Root).Count;
  finally
    Root.Free;
  end;
end;

procedure TDLD2bDfmValueKindsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD2b.Stage('dfmvaluekinds', ['uForm.pas.txt'], Src);
  var LongSet: string:= '';
  for var I: Integer:= 1 to LONG_SET_MEMBERS do
    LongSet:= LongSet + (if LongSet = '' then '' else ', ') + 'akZzMember' + IntToStr(I);
  TMisc.Put(TPath.Combine(Src, 'uForm.dfm'), TMisc.Crlf(['object Form1: TForm1', '  Left = 8', '  Visible = False',
    '  Color = clZzTestColor', '  Anchors = [akZzLeft, akZzTop]', '  Caption = ''ZzCaptionText''',
    '  Picture.Data = {0954506E67ZZBLOBTOKEN496D616765}', '  LongSet = [' + LongSet + ']', 'end']));
  FDb:= TPath.Combine(FWork, 'dfm.sqlite');
  FIndexCode:= TFX.Index(Src, FDb, FWork).ExitCode;
end;

procedure TDLD2bDfmValueKindsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDfmValueKindsTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
end;

procedure TDLD2bDfmValueKindsTest.NumberFindable;
begin
  Assert.IsTrue(CountText('8') >= 1, 'rows for 8');
end;

procedure TDLD2bDfmValueKindsTest.BooleanFindable;
begin
  Assert.IsTrue(CountText('False') >= 1, 'rows for False');
end;

procedure TDLD2bDfmValueKindsTest.IdentifierFindable;
begin
  Assert.IsTrue(CountText('clZzTestColor') >= 1, 'rows for clZzTestColor');
end;

procedure TDLD2bDfmValueKindsTest.SetMemberFindable;
begin
  Assert.IsTrue(CountText('akZzLeft') >= 1, 'rows for akZzLeft');
end;

procedure TDLD2bDfmValueKindsTest.StringStillFindable;
begin
  Assert.IsTrue(CountText('ZzCaptionText') >= 1, 'rows for ZzCaptionText');
end;

procedure TDLD2bDfmValueKindsTest.BlobNotIndexed;
begin
  Assert.AreEqual(0, CountText('ZZBLOBTOKEN'), 'rows for the blob token (a hit means every glyph is tokenised)');
end;

procedure TDLD2bDfmValueKindsTest.LongSetHeadFindable;
begin
  Assert.IsTrue(CountText('akZzMember1') >= 1, 'rows for akZzMember1');
end;

procedure TDLD2bDfmValueKindsTest.LongSetTailAbsent;
begin
  Assert.AreEqual(0, CountText('akZzMember80'), 'rows for akZzMember80');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDfmValueKindsTest);

end.
