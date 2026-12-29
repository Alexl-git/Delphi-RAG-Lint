unit DLT.V312tails.HeldField;

/// <summary>field-could-be-local is silent for a field whose reference counts keep something alive: a local variable gives it up at the end
/// of the routine.</summary>
/// <remarks>The units are written by the test; without a library index. Category v312tails.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One unit for each type of field.</summary>
  [TestFixture]
  [Category('v312tails')]
  TDLTV312tailsHeldFieldTest = class
  strict private
    FWork: string;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The field is written and read in the constructor alone.</summary>
    /// <param name="pType">The type of the field.</param>
    /// <param name="pLast">A last statement of the constructor.</param>
    /// <param name="pFound">Is it reported?</param>
    [Test]
    [TestCase('Interface', 'ISource~~False', '~')]
    [TestCase('OtherName', 'Source~~False', '~')]
    [TestCase('Generic', 'IHolder<Integer>~~False', '~')]
    [TestCase('Array', 'TArray<ISource>~~False', '~')]
    [TestCase('Method', 'TProc~~False', '~')]
    [TestCase('OwnMethodType', 'TAct~~False', '~')]
    [TestCase('Record', 'TPair~~False', '~')]
    [TestCase('GivenUp', 'ISource~FHeld:= nil;~True', '~')]
    [TestCase('GivenUpSometimes', 'ISource~if FHeld = nil then FHeld:= nil;~False', '~')]
    [TestCase('Number', 'Integer~~True', '~')]
    [TestCase('PlainObject', 'TThing~~True', '~')]
    [TestCase('PlainRecord', 'TPoint2~~True', '~')]
    [TestCase('Text', 'string~~True', '~')]
    [TestCase('AddressKept', 'string~Place:= @FHeld[1];~False', '~')]
    procedure Field(const pType, pLast: string; pFound: Boolean);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  RULE = 'field-could-be-local';

procedure TDLTV312tailsHeldFieldTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312tails');
end;

procedure TDLTV312tailsHeldFieldTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV312tailsHeldFieldTest.Field(const pType, pLast: string; pFound: Boolean);
begin
  var Path:= TPath.Combine(FWork, 'uHeld.pas');
  var Db:= TPath.Combine(FWork, 'h.sqlite');
  TFile.WriteAllText(Path, string.Join(#13#10, ['unit uHeld;', 'interface', 'type', '  ISource = interface', '  end;', '  Source = interface', '  end;',
    '  IHolder<T> = interface', '  end;', '  TAct = reference to procedure;', '  TThing = class', '  end;', '  TPair = record', '    One: ISource;', '  end;',
    '  TPoint2 = record', '    X, Y: Integer;', '  end;', '  TKeeper = class', '  private', '    FHeld: ' + pType + ';', '  public',
    '    constructor Create(const pHeld: ' + (if pType.StartsWith('array') then 'ISource' else pType) + ');', '  end;',
    'implementation', 'constructor TKeeper.Create(const pHeld: ' + (if pType.StartsWith('array') then 'ISource' else pType) + ');', 'begin',
    '  FHeld' + (if pType.StartsWith('array') then '[0]' else '') + ':= pHeld;', '  Tell(FHeld);', '  ' + pLast, 'end;', 'end.', '']), TEncoding.ASCII);
  TDLEngine.Run(['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  var Said:= TDLEngine.Run(['lint', Path, '--db', Db, '--rule', RULE, '--library-db', 'none'], FWork).StdOut;
  Assert.AreEqual(pFound, Said.Contains('uHeld.pas:21:'), Said);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312tailsHeldFieldTest);

end.
