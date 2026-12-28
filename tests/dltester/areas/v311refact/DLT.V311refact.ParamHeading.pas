unit DLT.V311refact.ParamHeading;

/// <summary>2.11 REFACT311: `rename --kind param` started at a parameter in a heading (class, record, interface, interface section) gives
/// the same edits as started in the implementation.</summary>
/// <remarks>Category v311refact.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Each test asks for the edits as JSON; nothing is written but in the last one.</summary>
  [TestFixture]
  [Category('v311refact')]
  TDLV311ParamHeadingTest = class
  strict private
    FWork: string;
    FFile: string;
    function EditsFrom(const pPlace, pNewName: string; out pExit: Integer): string;
  public
    /// <summary>Writes the unit into a folder of its own.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The heading and the implementation give the same places.</summary>
    /// <param name="pHeading">Text of the heading; the place is the bar in it.</param>
    /// <param name="pBody">Text of the implementation, with its bar.</param>
    /// <param name="pPlaces">Number of places.</param>
    [Test]
    [TestCase('a method', 'procedure One(|Alpha: Integer);#procedure TPlain.One(|Alpha: Integer);#3', '#')]
    [TestCase('from the body', 'procedure One(|Alpha: Integer);#FSum:= |Alpha;#3', '#')]
    [TestCase('an overload with one parameter', 'procedure Two(|Beta: Integer); overload;#procedure TPlain.Two(|Beta: Integer);#3', '#')]
    [TestCase('its sibling', 'procedure Two(|Beta: string); overload;#procedure TPlain.Two(|Beta: string);#3', '#')]
    [TestCase('one of a group', 'procedure Three(const First, |Second: Integer; Last: Integer = 3);#procedure TPlain.Three(const First, |Second: Integer; Last: Integer);#3', '#')]
    [TestCase('a heading that is not repeated', 'function Four(|Gamma: Integer): Integer;#Result:= |Gamma * 2;#2', '#')]
    [TestCase('the implementing class', 'procedure Run(|Speed: Integer);  // the class#procedure TRunner.Run(|Speed: Integer);#3', '#')]
    [TestCase('a generic class', 'procedure Put(const |Item: T);#procedure TBag<T>.Put(const |Item: T);#3', '#')]
    [TestCase('a record', 'procedure Fill(|Level: Byte);#procedure TBox.Fill(|Level: Byte);#3', '#')]
    [TestCase('a nested class', 'procedure Deep(|Depth: Integer);#procedure TPlain.TInner.Deep(|Depth: Integer);#3', '#')]
    [TestCase('a routine of the unit', 'procedure Free1(|Delta: Integer); // the interface section#procedure Free1(|Delta: Integer);{impl}#3', '#')]
    [TestCase('a type written with its unit', 'procedure Lines(|Text: TStrings);#procedure TPlain.Lines(|Text: System.Classes.TStrings);#3', '#')]
    procedure BothWaysAreOne(const pHeading, pBody: string; pPlaces: Integer);
    /// <summary>A heading without an implementation: that one place.</summary>
    /// <param name="pHeading">Text of the heading with its bar.</param>
    [Test]
    [TestCase('an interface', 'procedure Run(|Speed: Integer);  // the interface')]
    [TestCase('an abstract method', 'procedure Later(|When: TDateTime); virtual; abstract;')]
    [TestCase('a procedural type', 'TNote = procedure(|Sender: TObject) of object;')]
    [TestCase('an index of a property', 'property Items[|Index: Integer]: Integer read GetItem;')]
    [TestCase('an external routine', 'function Beep2(|Kind: Cardinal): LongBool; stdcall; external')]
    procedure HeadingAloneIsOnePlace(const pHeading: string);
    /// <summary>A place that names no parameter gives nothing: the type, the routine, a field.</summary>
    /// <param name="pPlace">Text with its bar.</param>
    [Test]
    [TestCase('a type', 'procedure Put(const Item: |T);')]
    [TestCase('a routine', 'procedure |One(Alpha: Integer);')]
    [TestCase('a field', '|FSum: Integer;')]
    procedure OtherPlacesGiveNothing(const pPlace: string);
    /// <summary>A name that another parameter of the heading has is refused, with and without an implementation.</summary>
    /// <param name="pHeading">Text of the heading with its bar.</param>
    /// <param name="pTaken">The name of the other parameter.</param>
    [Test]
    [TestCase('a method', 'procedure Three(const First, |Second: Integer; Last: Integer = 3);#Last', '#')]
    [TestCase('an interface', 'procedure Walk(|Steps: Integer; Slow: Boolean);#Slow', '#')]
    procedure TakenNameIsRefused(const pHeading, pTaken: string);
    /// <summary>A text that is no name is refused with the reason.</summary>
    /// <param name="pName">The text.</param>
    [Test]
    [TestCase('two words', 'Neu Wert')]
    [TestCase('a digit first', '1st')]
    [TestCase('a reserved word', 'begin')]
    [TestCase('a dotted name', 'A.B')]
    procedure NoNameIsRefused(const pName: string);
    /// <summary>rename --kind symbol of a unit says that it renames no files, not that the index is old.</summary>
    [Test] procedure UnitIsRefusedWithTheReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA = 'v311refact';
  SOURCE = 'unit Heads;~interface~uses~  System.Classes;~type~  TNote = procedure(Sender: TObject) of object;~' +
    '  IRunner = interface~    procedure Run(Speed: Integer);  // the interface~    procedure Walk(Steps: Integer; Slow: Boolean);~  end;~' +
    '  TPlain = class~  public type~    TInner = class~      procedure Deep(Depth: Integer);~    end;~  private~    FSum: Integer;~' +
    '    function GetItem(Index: Integer): Integer;~  public~    procedure One(Alpha: Integer);~    procedure Two(Beta: Integer); overload;~' +
    '    procedure Two(Beta: string); overload;~    procedure Three(const First, Second: Integer; Last: Integer = 3);~' +
    '    function Four(Gamma: Integer): Integer;~    procedure Later(When: TDateTime); virtual; abstract;~    procedure Lines(Text: TStrings);~' +
    '    property Items[Index: Integer]: Integer read GetItem;~  end;~' +
    '  TRunner = class(TInterfacedObject, IRunner)~    FLast: Integer;~    procedure Run(Speed: Integer);  // the class~' +
    '    procedure Walk(Steps: Integer; Slow: Boolean);~  end;~' +
    '  TBag<T> = class~    FItem: T;~    procedure Put(const Item: T);~  end;~  TBox = record~    FLevel: Byte;~    procedure Fill(Level: Byte);~  end;~' +
    'procedure Free1(Delta: Integer); // the interface section~function Beep2(Kind: Cardinal): LongBool; stdcall; external ''user32.dll'' name ''MessageBeep'';~' +
    'var~  Total: Integer;~implementation~' +
    'procedure TPlain.TInner.Deep(Depth: Integer);~begin~  Total:= Depth;~end;~' +
    'function TPlain.GetItem(Index: Integer): Integer;~begin~  Result:= Index;~end;~procedure TPlain.One(Alpha: Integer);~begin~  FSum:= Alpha;~end;~' +
    'procedure TPlain.Two(Beta: Integer);~begin~  FSum:= Beta;~end;~procedure TPlain.Two(Beta: string);~begin~  FSum:= Length(Beta);~end;~' +
    'procedure TPlain.Three(const First, Second: Integer; Last: Integer);~begin~  FSum:= First - Second * Last;~end;~' +
    'function TPlain.Four;~begin~  Result:= Gamma * 2;~end;~procedure TPlain.Lines(Text: System.Classes.TStrings);~begin~  FSum:= Text.Count;~end;~' +
    'procedure TRunner.Run(Speed: Integer);~begin~  FLast:= Speed;~end;~procedure TRunner.Walk(Steps: Integer; Slow: Boolean);~begin~  if Slow then FLast:= Steps;~end;~' +
    'procedure TBag<T>.Put(const Item: T);~begin~  FItem:= Item;~end;~procedure TBox.Fill(Level: Byte);~begin~  FLevel:= Level;~end;~' +
    'procedure Free1(Delta: Integer);{impl}~begin~  Total:= Delta;~end;~end.~';
  NEW_NAME = 'Wanted';
  NO_EDITS = 'No edits computed';

procedure TDLV311ParamHeadingTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  FFile:= TPath.Combine(FWork, 'Heads.pas');
  TFile.WriteAllText(FFile, SOURCE.Replace('~', #13#10), TEncoding.ASCII);
end;

procedure TDLV311ParamHeadingTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The edits as `line:col ...`, sorted; pPlace has a bar before the name. }
function TDLV311ParamHeadingTest.EditsFrom(const pPlace, pNewName: string; out pExit: Integer): string;
begin
  var Text: string:= TFile.ReadAllText(FFile);
  var At: Integer:= Pos(pPlace.Replace('|', ''), Text);
  Assert.IsTrue(At > 0, 'the fixture has no ' + pPlace);
  At:= At + Pos('|', pPlace) - 1;
  var Before: TArray<string>:= Copy(Text, 1, At - 1).Split([#13#10]);
  var Run: TDLRunResult:= TDLEngine.Run(['rename', '--kind', 'param', '--in', FFile, '--line', IntToStr(Length(Before)),
    '--col', IntToStr(Length(Before[High(Before)]) + 1), '--to', pNewName, '--json'], FWork);
  pExit:= Run.ExitCode;
  if (Run.ExitCode <> 0) or Run.StdErr.Contains('refused') then Exit(Run.Both);
  Result:= '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut);
  try
    Assert.IsTrue(Doc is TJSONArray, Run.Both);
    var Places: TStringList:= TStringList.Create;
    try
      Places.Sorted:= True;
      for var Item: TJSONValue in TJSONArray(Doc) do Places.Add(Format('%.4d:%d', [Item.GetValue<Integer>('line'), Item.GetValue<Integer>('col')]));
      Result:= string.Join(' ', Places.ToStringArray);
    finally
      Places.Free;
    end;
  finally
    Doc.Free;
  end;
end;

procedure TDLV311ParamHeadingTest.BothWaysAreOne(const pHeading, pBody: string; pPlaces: Integer);
begin
  var HeadExit, BodyExit: Integer;
  var FromBody: string:= EditsFrom(pBody, NEW_NAME, BodyExit);
  Assert.AreEqual(0, BodyExit, FromBody);
  Assert.AreEqual<Integer>(pPlaces, Length(FromBody.Split([' '])), 'from the implementation: ' + FromBody);
  var FromHeading: string:= EditsFrom(pHeading, NEW_NAME, HeadExit);
  Assert.AreEqual(FromBody, FromHeading, 'from the heading');
end;

procedure TDLV311ParamHeadingTest.HeadingAloneIsOnePlace(const pHeading: string);
begin
  var ExitCode: Integer;
  var Places: string:= EditsFrom(pHeading, NEW_NAME, ExitCode);
  Assert.AreEqual(0, ExitCode, Places);
  Assert.AreEqual<Integer>(1, Length(Places.Split([' '])), Places);
end;

procedure TDLV311ParamHeadingTest.OtherPlacesGiveNothing(const pPlace: string);
begin
  var ExitCode: Integer;
  var Answer: string:= EditsFrom(pPlace, NEW_NAME, ExitCode);
  Assert.AreEqual(1, ExitCode, Answer);
  Assert.Contains(Answer, NO_EDITS);
end;

procedure TDLV311ParamHeadingTest.TakenNameIsRefused(const pHeading, pTaken: string);
begin
  var ExitCode: Integer;
  Assert.Contains(EditsFrom(pHeading, pTaken, ExitCode), 'refused');
end;

procedure TDLV311ParamHeadingTest.NoNameIsRefused(const pName: string);
begin
  var ExitCode: Integer;
  var Answer: string:= EditsFrom('procedure TPlain.One(|Alpha: Integer);', pName, ExitCode);
  Assert.AreEqual(2, ExitCode, Answer);
  Assert.Contains(Answer, pName);
end;

procedure TDLV311ParamHeadingTest.UnitIsRefusedWithTheReason;
begin
  var Db: string:= TPath.Combine(FWork, 'h.sqlite');
  var Run: TDLRunResult:= TDLEngine.Run(['index', FWork, '--db', Db], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Run:= TDLEngine.Run(['rename', '--kind', 'symbol', '--name', 'Heads', '--to', NEW_NAME, '--db', Db, '--apply'], FWork);
  Assert.AreEqual(2, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'rename does not rename files');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311ParamHeadingTest);

end.
