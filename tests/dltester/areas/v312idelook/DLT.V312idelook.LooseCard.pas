unit DLT.V312idelook.LooseCard;

/// <summary>The definition link of a hover card over a unit that is in no index.</summary>
/// <remarks>Category v312idelook.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DragLint.Plugin.HoverNote.OpenFileOfQname.</summary>
  [TestFixture]
  [Category('v312idelook')]
  TDLTV312LooseCardTest = class
  public
    /// <summary>The open file whose unit the name begins with is the place; the longest unit name wins, and part of a name is no unit.</summary>
    [Test]
    [TestCase('Loose', 'uLoose.TLoose.Step|C:\A\uLoose.pas', '|')]
    [TestCase('Case', 'ULOOSE.Twice|C:\A\uLoose.pas', '|')]
    [TestCase('Dotted', 'uLoose.Tools.Twice|C:\B\uLoose.Tools.pas', '|')]
    [TestCase('PartOfAName', 'uLooseEnd.Twice|', '|')]
    [TestCase('NotOpen', 'uOther.Twice|', '|')]
    procedure OpenFile(const pQname, pFile: string);
  end;

implementation

uses
  DragLint.Plugin.HoverNote;

procedure TDLTV312LooseCardTest.OpenFile(const pQname, pFile: string);
begin
  Assert.AreEqual(pFile, OpenFileOfQname(pQname, ['C:\A\uLoose.pas', 'C:\B\uLoose.Tools.pas', 'C:\A\uMain.dfm']));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312LooseCardTest);

end.
