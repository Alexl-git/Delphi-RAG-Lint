unit DLT.V311refact.ExtractOwner;

/// <summary>2.11 REFACT311: extract-method finds the type of the method whatever shape its declaration has.</summary>
/// <remarks>Category v311refact.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One unit with a method in each shape of type; the statement `Total:= Total + n;` of one of them is extracted.</summary>
  [TestFixture]
  [Category('v311refact')]
  TDLV311ExtractOwnerTest = class
  strict private
    FWork: string;
    FFile: string;
    procedure Extract(const pStatement: string; pExitCode: Integer; const pExpected: string);
  public
    /// <summary>Writes the unit.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The declaration of the new method stands in the type of the old one.</summary>
    /// <param name="pStatement">The statement to extract.</param>
    /// <param name="pExpected">Lines of the result, joined with ~.</param>
    [Test]
    [TestCase('a nested class', 'Total:= Total + 1;#    private~      FInner: Integer;~    procedure Taken;', '#')]
    [TestCase('a nested class of the same name', 'Total:= Total + 2;#    private~      FOther: Integer;~    procedure Taken;', '#')]
    [TestCase('a generic class', 'Total:= Total + 3;#    FItem: T;~    procedure Taken;', '#')]
    [TestCase('a record without a private section', 'Total:= Total + 4;#    procedure Fill;~  private~    procedure Taken;~  end;', '#')]
    [TestCase('a class without a private section', 'Total:= Total + 5;#    procedure Open;~  private~    procedure Taken;~  end;', '#')]
    [TestCase('a class helper', 'Total:= Total + 6;#    procedure Help;~  private~    procedure Taken;~  end;', '#')]
    procedure TypeOfAnyShape_IsFound(const pStatement, pExpected: string);
    /// <summary>A record with a variant part and no private section is refused: the variant part has to be the last.</summary>
    [Test] procedure VariantRecord_IsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA = 'v311refact';
  SOURCE = 'unit Own;~interface~type~  TOuter = class~  public type~    TIn = class~    private~      FInner: Integer;~    public~      procedure Go;~    end;~  end;~' +
    '  TOther = class~  public type~    TIn = class~    private~      FOther: Integer;~    public~      procedure Go;~    end;~  end;~' +
    '  TBag<T> = class~  private~    FItem: T;~  public~    procedure Put;~  end;~' +
    '  TBox = record~    Level: Integer;~    procedure Fill;~  end;~  TOpen = class~  public~    procedure Open;~  end;~' +
    '  THelp = class helper for TOpen~    procedure Help;~  end;~' +
    '  TMix = record~    procedure Mix;~    case Boolean of~      True: (A: Integer);~      False: (B: Single);~  end;~' +
    'var~  Total: Integer;~implementation~' +
    'procedure TOuter.TIn.Go;~begin~  Total:= Total + 1;~end;~procedure TOther.TIn.Go;~begin~  Total:= Total + 2;~end;~' +
    'procedure TBag<T>.Put;~begin~  Total:= Total + 3;~end;~procedure TBox.Fill;~begin~  Total:= Total + 4;~end;~' +
    'procedure TOpen.Open;~begin~  Total:= Total + 5;~end;~procedure THelp.Help;~begin~  Total:= Total + 6;~end;~procedure TMix.Mix;~begin~  Total:= Total + 7;~end;~end.~';
  EXIT_REFUSED = 2;

procedure TDLV311ExtractOwnerTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  FFile:= TPath.Combine(FWork, 'Own.pas');
  TFile.WriteAllText(FFile, SOURCE.Replace('~', #13#10), TEncoding.ASCII);
end;

procedure TDLV311ExtractOwnerTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV311ExtractOwnerTest.Extract(const pStatement: string; pExitCode: Integer; const pExpected: string);
begin
  var Text: string:= TFile.ReadAllText(FFile);
  var Line: string:= IntToStr(Length(Copy(Text, 1, Pos(pStatement, Text)).Split([#13#10])));
  var Run: TDLRunResult:= TDLEngine.Run(['extract-method', '--in', FFile, '--from-line', Line, '--to-line', Line, '--name', 'Taken', '--apply', '--no-compile-gate'], FWork);
  Assert.AreEqual(pExitCode, Run.ExitCode, Run.Both);
  if pExitCode = 0 then Assert.Contains(TFile.ReadAllText(FFile), pExpected.Replace('~', #13#10))
  else Assert.AreEqual(Text, TFile.ReadAllText(FFile));
end;

procedure TDLV311ExtractOwnerTest.TypeOfAnyShape_IsFound(const pStatement, pExpected: string);
begin
  Extract(pStatement, 0, pExpected);
end;

procedure TDLV311ExtractOwnerTest.VariantRecord_IsRefused;
begin
  Extract('Total:= Total + 7;', EXIT_REFUSED, '');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311ExtractOwnerTest);

end.
