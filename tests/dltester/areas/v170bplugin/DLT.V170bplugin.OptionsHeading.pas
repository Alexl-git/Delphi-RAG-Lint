unit DLT.V170bplugin.OptionsHeading;

/// <summary>1.70 PLUGIN170B item 5 (OPTIONS-LINTER): no group heading of the Tools > Options drag-lint pages is cut at
/// the right edge. The Linter page is 460 px wide; its group "Doc generation (drag-lint.json -- project/manifest-scoped,
/// NOT a registry setting)" was 83 characters, about 500 px in the IDE's dialog font.</summary>
/// <remarks>Read from DragLint.Plugin.OptionsFrames.pas: every DLNewGroup caption fits in 60 characters, the width a
/// 460 px page holds at about 7 px a character after the group's margins. Category v170bplugin.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Every options group heading fits its page.</summary>
  [TestFixture]
  [Category('v170bplugin')]
  TDLV170bOptionsHeadingTest = class
  public
    /// <summary>All DLNewGroup captions are at most 60 characters; there are some (the scan is not empty).</summary>
    [Test] procedure GroupHeadingsFit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  { 460 px page - 2 x 8 px group margin - 2 x 8 px caption inset, at about 7 px a character }
  MAX_HEADING_CHARS = 60;

procedure TDLV170bOptionsHeadingTest.GroupHeadingsFit;
begin
  var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.OptionsFrames.pas'), TEncoding.ANSI);
  var Seen: Integer:= 0;
  var TooLong: string:= '';
  for var M in TRegEx.Matches(Src, 'DLNewGroup\(\s*\w+\s*,\s*''((?:[^'']|'''')*)''') do
  begin
    Inc(Seen);
    var Caption: string:= M.Groups[1].Value.Replace('''''', '''');
    if Length(Caption) > MAX_HEADING_CHARS then TooLong:= TooLong + ' [' + Caption + ']';
  end;
  Assert.IsTrue(Seen >= 4, 'group headings found: ' + Seen.ToString);
  Assert.AreEqual('', TooLong, 'headings wider than the page');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bOptionsHeadingTest);

end.
