unit DLT.V290w41.Plugin;

/// <summary>Plugin units of W4-1 outside the IDE: the text of the caller note and the place of a pop-up beside another window.</summary>
/// <remarks>No window is created. Category v290w41.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>W4-1 checks that need no IDE.</summary>
  [TestFixture]
  [Category('v290w41')]
  TDLV290W41PluginTest = class
  public
    /// <summary>A reply of the server becomes the text behind the routine: a routine without a bound caller names the places
    /// that may call it and the events of its form; a bound count stands alone.</summary>
    [Test]
    [TestCase('bound', '{"line":3,"count":2}|[2 callers]', '|')]
    [TestCase('one', '{"line":3,"count":1}|[1 caller]', '|')]
    [TestCase('none', '{"line":3,"count":0}|[0 callers]', '|')]
    [TestCase('possible', '{"line":3,"count":0,"possible":3}|[0 callers, 3 possible]', '|')]
    [TestCase('event', '{"line":3,"count":0,"events":1}|[0 callers, 1 form event]', '|')]
    [TestCase('both', '{"line":3,"count":0,"possible":12,"events":2}|[0 callers, 12 possible, 2 form events]', '|')]
    procedure NoteOfAReply(const pItem, pNote: string);
    /// <summary>The pop-up goes below the other window, else above, else beside it; without a meeting or without room it stays.
    /// Rectangles are left,top,width,height; the work area is 0,0,1000,800.</summary>
    [Test]
    [TestCase('apart', '10,10,100,50|300,300,100,50|10,10', '|')]
    [TestCase('below', '100,100,200,100|150,150,200,100|100,254', '|')]
    [TestCase('above', '100,650,200,100|150,600,200,150|100,496', '|')]
    [TestCase('right', '100,50,200,700|50,60,200,680|254,50', '|')]
    [TestCase('left', '700,50,200,700|750,60,240,680|546,50', '|')]
    [TestCase('noroom', '0,0,1000,800|400,300,100,100|0,0', '|')]
    procedure PopupMovesOffAnotherWindow(const pPopup, pOther, pPlace: string);
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  System.Types,
  DragLint.Plugin.CodeLensCache,
  DragLint.Plugin.WindowFit;

procedure TDLV290W41PluginTest.NoteOfAReply(const pItem, pNote: string);
begin
  var Lines, Counts, Impls: TArray<Integer>;
  var Excs: TArray<string>;
  var Reply: TJSONValue:= TJSONObject.ParseJSONValue('{"counts":[' + pItem + ']}');
  try
    Assert.IsTrue(ParseCallerCountsReply(Reply, Lines, Counts, Impls, Excs), 'the reply was not read');
    Assert.AreEqual(1, Integer(Length(Lines)), 'one line');
    Assert.AreEqual(3, Lines[0], 'its number');
    Assert.AreEqual(pNote, CallerLensLabel(Counts[0], Impls[0], Excs[0]));
  finally
    Reply.Free;
  end;
end;

{ 'left,top,width,height' }
function RectOf(const pText: string): TRect;
begin
  var N: TArray<string>:= pText.Split([',']);
  Result:= Bounds(N[0].ToInteger, N[1].ToInteger, N[2].ToInteger, N[3].ToInteger);
end;

procedure TDLV290W41PluginTest.PopupMovesOffAnotherWindow(const pPopup, pOther, pPlace: string);
begin
  var Popup: TRect:= RectOf(pPopup);
  var Got: TRect:= MovedOff(Popup, RectOf(pOther), RectOf('0,0,1000,800'), 4);
  Assert.AreEqual(pPlace, Format('%d,%d', [Got.Left, Got.Top]));
  Assert.IsTrue((Got.Width = Popup.Width) and (Got.Height = Popup.Height), 'the size stays');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290W41PluginTest);

end.
