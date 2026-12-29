unit DLT.V313codepage.SourcePage;

/// <summary>TSourcePage: what it answers for a file, by its bytes, the family that asks and the page of the PC.</summary>
/// <remarks>The bytes are made here, never written as letters: this file is ASCII.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The decider by itself, without an engine.</summary>
  [TestFixture]
  [Category('v313codepage')]
  TDLTV313SourcePageTest = class
  public
    /// <summary>The page of this PC again.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A mark, ASCII and valid UTF-8 are answered from the bytes, for both families alike.</summary>
    [Test] procedure TheBytesDecideFirst;
    /// <summary>Nothing decides: 1252 for the index, the page of the PC for the writers.</summary>
    [Test] procedure Undecided_IndexAndWritersKeepTheirAnswers;
    /// <summary>EnsureUtf8Bytes, DecodeText and EncodingOf give what they gave before 2.13, on this PC and on one with page 932.</summary>
    [Test] procedure TheReadersAnswerAsBefore;
    /// <summary>The stamp of a file is the one that indexes hold.</summary>
    [Test] procedure TheStampIsUnchanged;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Core.SourcePages,
  System.Hash,
  System.SysUtils;

const
  WESTERN  = 1252;
  JAPANESE = 932;

{ The six letters of a Russian word in 1251, no valid UTF-8. }
function RussianBytes: TBytes;
begin
  Result:= TBytes.Create($CF, $F0, $E8, $E2, $E5, $F2);
end;

procedure TDLTV313SourcePageTest.TearDown;
begin
  TSourcePage.SetMachinePage(0);
end;

procedure TDLTV313SourcePageTest.TheBytesDecideFirst;

  procedure Check(const pBytes: TBytes; pPage, pBom: Integer; pOrigin: TSourcePageOrigin);
  begin
    for var Family: TSourcePageFamily in [spfIndex, spfEdit] do
    begin
      var Page: TSourcePage:= TSourcePage.OfFile('c:\x\u.pas', pBytes, Family);
      Assert.AreEqual(pPage, Page.CodePage);
      Assert.AreEqual(pBom, Page.BomSize);
      Assert.AreEqual(Ord(pOrigin), Ord(Page.Origin));
    end;
  end;

const
  UTF16_LE = 1200;
  UTF16_BE = 1201;
begin
  Check(nil, 0, 0, spoAscii);
  Check(TBytes.Create($61, $0D, $0A), 0, 0, spoAscii);
  Check(TBytes.Create($EF, $BB, $BF, $61), CP_UTF8, 3, spoBom);
  Check(TBytes.Create($EF, $BB, $BF, $FC), CP_UTF8, 3, spoBom);
  Check(TBytes.Create($FF, $FE, $61, $00), UTF16_LE, 2, spoBom);
  Check(TBytes.Create($FE, $FF, $00, $61), UTF16_BE, 2, spoBom);
  Check(TBytes.Create($61, $C3, $A4), CP_UTF8, 0, spoUtf8);
end;

procedure TDLTV313SourcePageTest.Undecided_IndexAndWritersKeepTheirAnswers;
begin
  TSourcePage.SetMachinePage(JAPANESE);
  var Page: TSourcePage:= TSourcePage.OfFile('', RussianBytes, spfIndex);
  Assert.AreEqual(WESTERN, Page.CodePage);
  Assert.AreEqual(Ord(spoDefault), Ord(Page.Origin));
  Page:= TSourcePage.OfFile('', RussianBytes, spfEdit);
  Assert.AreEqual(JAPANESE, Page.CodePage);
  Assert.AreEqual(JAPANESE, Integer(Page.Encoding.CodePage));
  Page:= TSourcePage.OfFile('', TBytes.Create($61), spfEdit);
  Assert.AreEqual(JAPANESE, Page.TextPage, 'a letter put into an ASCII file');
  TSourcePage.SetMachinePage(0);
  Assert.IsTrue(TSourcePage.OfFile('', RussianBytes, spfEdit).Encoding = TEncoding.ANSI, 'the one object of the RTL, callers compare it');
end;

{ How family A decoded in 2.12, for bytes without a mark that are no UTF-8. }
function OldIndexText(const pBytes: TBytes): string;
begin
  var Page: TEncoding:= TEncoding.GetEncoding(WESTERN);
  try
    Result:= Page.GetString(pBytes);
  finally
    Page.Free;
  end;
end;

procedure TDLTV313SourcePageTest.TheReadersAnswerAsBefore;
var
  Bom: Integer;
begin
  var All: TBytes;
  SetLength(All, 256);
  for var I: Integer:= 0 to High(All) do All[I]:= I;
  Assert.AreEqual(OldIndexText(All), TEncoding.UTF8.GetString(EnsureUtf8Bytes(All, 'u.pas')), False);
  Assert.AreEqual(TEncoding.ANSI.GetString(All), TSourceFile.DecodeText(All, 'u.pas'), False);
  Assert.IsTrue(TSourceFile.EncodingOf(All, Bom) = TEncoding.ANSI);
  Assert.IsTrue(TSourceFile.EncodingOf(TBytes.Create($C3, $A4), Bom) = TEncoding.UTF8);
  Assert.AreEqual(OldIndexText(TBytes.Create($61, $FC)), TEncoding.UTF8.GetString(EnsureUtf8Bytes(TBytes.Create($EF, $BB, $BF, $61, $FC))), False);
  TSourcePage.SetMachinePage(JAPANESE);
  Assert.AreEqual(OldIndexText(All), TEncoding.UTF8.GetString(EnsureUtf8Bytes(All, 'u.pas')), False);
  Assert.AreEqual(1, Length(TSourceFile.DecodeText(TBytes.Create($88, $9F))), 'two bytes, one letter in 932');
end;

procedure TDLTV313SourcePageTest.TheStampIsUnchanged;
begin
  Assert.AreEqual(THashSHA2.GetHashString(TEncoding.ANSI.GetString(RussianBytes)), TSourcePage.Stamp(RussianBytes));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313SourcePageTest);

end.
