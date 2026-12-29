unit DLT.V313index.SameNameInterface;

/// <summary>A library class that implements the library's own ILog says nothing about the ILog of the project.</summary>
/// <remarks>Before 2.13 implementors counted it and change-signature refused the method (family-outside-index). Category v313index.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V313index.CommonUQ;

type
  /// <summary>One project with ILog, and libraries that hold an ILog too, or the same unit.</summary>
  [TestFixture]
  [Category('v313index')]
  TSameNameInterfaceTest = class(TIndexUQTest)
  strict private
    procedure IndexLibrary(const pUnit: string);
    function LibraryCount: string;
    function Change: string;
  public
    /// <summary>Writes and indexes the project.</summary>
    [Setup] procedure Setup; override;
    /// <summary>The library declares another ILog: none of its classes count.</summary>
    [Test] procedure OtherInterface_NotCounted;
    /// <summary>The method of the project's ILog can get a parameter then.</summary>
    [Test] procedure OtherInterface_SignatureCanChange;
    /// <summary>Control: the library holds the unit itself, so its class implements this ILog.</summary>
    [Test] procedure SameUnit_Counted;
    /// <summary>Control: then the method stays refused.</summary>
    [Test] procedure SameUnit_SignatureRefused;
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine;

const
  LOG_UNIT = 'unit %s;|interface|type|  ILog = interface|    procedure Say(pLevel: Integer);|  end;|  %s = class(TInterfacedObject, ILog)|' +
    '    procedure Say(pLevel: Integer);|  end;|implementation|procedure %1:s.Say(pLevel: Integer); begin end;|end.';

procedure TSameNameInterfaceTest.Setup;
begin
  inherited Setup;
  Write('src\uLog.pas', Format(LOG_UNIT, ['uLog', 'TFileLog']));
  Write('src\App.dpr', 'program App;|uses uLog in ''uLog.pas'';|begin|end.');
  Index('App.dpr');
end;

procedure TSameNameInterfaceTest.IndexLibrary(const pUnit: string);
begin
  Write('lib\' + pUnit + '.pas', Format(LOG_UNIT, [pUnit, 'TLibLog']));
  Assert.AreEqual(0, Run(['index', Path('lib'), '--db', Path('lib.sqlite'), '--library-db', 'none']).ExitCode);
end;

function TSameNameInterfaceTest.LibraryCount: string;
begin
  var Said: string:= Run(['implementors', '--target', 'uLog.ILog.Say', '--db', Path('idx.sqlite'), '--library-db', Path('lib.sqlite')]).StdOut;
  Result:= '';
  for var Line: string in Said.Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
    if Line.Contains('library implementors:') then Result:= Trim(Line);
end;

function TSameNameInterfaceTest.Change: string;
begin
  var Answer: TDLRunResult:= Run(['change-signature', '--name', 'uLog.ILog.Say', '--add', 'pMore: Integer=0', '--plan', '--db', Path('idx.sqlite'),
    '--library-db', Path('lib.sqlite')]);
  Result:= Answer.StdOut + Answer.StdErr;
end;

procedure TSameNameInterfaceTest.OtherInterface_NotCounted;
begin
  IndexLibrary('LibLog');
  Assert.AreEqual('library implementors: 0', LibraryCount);
end;

procedure TSameNameInterfaceTest.OtherInterface_SignatureCanChange;
begin
  IndexLibrary('LibLog');
  var Said: string:= Change;
  Assert.IsFalse(Said.Contains('family-outside-index'), Said);
  Assert.Contains(Said, 'edit uLog.pas:5:', 'the interface');
  Assert.Contains(Said, 'edit uLog.pas:8:', 'the class');
end;

procedure TSameNameInterfaceTest.SameUnit_Counted;
begin
  IndexLibrary('uLog');
  Assert.AreEqual('library implementors: 1', LibraryCount);
end;

procedure TSameNameInterfaceTest.SameUnit_SignatureRefused;
begin
  IndexLibrary('uLog');
  Assert.Contains(Change, 'family-outside-index');
end;

initialization
  TDUnitX.RegisterTestFixture(TSameNameInterfaceTest);

end.
