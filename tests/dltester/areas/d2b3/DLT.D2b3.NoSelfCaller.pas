unit DLT.D2b3.NoSelfCaller;

/// <summary>A class block keeps its genuine external user and excludes a self-reference, and is labelled Used by: not Called from: (run_doc_no_self_caller.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_no_self_caller.ps1 (8 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>document --qname on a class whose own method refers to it.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3NoSelfCallerTest = class
  strict private
    FWork: string;
    FExit: Integer;
    FClsFound: Boolean;
    FBlock: string;
  public
    /// <summary>Stages the fixture and documents the class once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>document --qname exit 0.</summary>
    [Test] procedure DocumentExitsZero;
    /// <summary>TThing class decl found.</summary>
    [Test] procedure ClassDeclFound;
    /// <summary>TThing has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure HasManagedBlock;
    /// <summary>TThing has a Used by: line.</summary>
    [Test] procedure HasUsedBy;
    /// <summary>Used by: names UseThing (real external caller kept).</summary>
    [Test] procedure UsedByNamesUseThing;
    /// <summary>Used by: does NOT name TThing.Add (self-reference excluded).</summary>
    [Test] procedure UsedByExcludesSelf;
    /// <summary>Used by: includes the unit-scope GThing reference.</summary>
    [Test] procedure UsedByKeepsUnitScopeRef;
    /// <summary>TThing has NO Called from: line.</summary>
    [Test] procedure NoCalledFrom;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  CFixture = '''
unit uNoSelfCaller;
interface
type
  TThing = class
  public
    procedure Add;
  end;
procedure UseThing;
implementation
var
  GThing: TThing;
procedure TThing.Add;
begin
end;
procedure UseThing;
var
  T: TThing;
begin
  T := TThing.Create;
  T.Add;
end;
end.
''';

procedure TDLD2b3NoSelfCallerTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b3noself');
  var Dir: string:= FWork + '\fx';
  TDirectory.CreateDirectory(Dir);
  var Fx: string:= Dir + '\uNoSelfCaller.pas';
  var Db: string:= Dir + '\fx.sqlite';
  TD1.Put(Fx, CFixture);
  TDLEngine.Run(['index', Dir, '--db', Db], Dir);
  FExit:= TD1.Spawn(['document', '--qname', 'uNoSelfCaller.TThing', '--db', Db, '--apply', '--no-backup'], Dir).ExitCode;
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Fx));
  FClsFound:= False;
  for var L: string in Lines do
    if TD1.M(L, 'TThing\s*=\s*class') then FClsFound:= True;
  FBlock:= TD1.BlockAbove(Lines, 'TThing\s*=\s*class');
end;

procedure TDLD2b3NoSelfCallerTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3NoSelfCallerTest.DocumentExitsZero;
begin
  Assert.AreEqual(0, FExit, 'exit');
end;

procedure TDLD2b3NoSelfCallerTest.ClassDeclFound;
begin
  Assert.IsTrue(FClsFound, 'class declaration not found');
end;

procedure TDLD2b3NoSelfCallerTest.HasManagedBlock;
begin
  Assert.IsTrue(TD1.M(FBlock, '<!-- drag-lint:auto BEGIN -->'), FBlock);
end;

procedure TDLD2b3NoSelfCallerTest.HasUsedBy;
begin
  Assert.IsTrue(TD1.M(FBlock, 'Used by:'), FBlock);
end;

procedure TDLD2b3NoSelfCallerTest.UsedByNamesUseThing;
begin
  Assert.IsTrue(TD1.M(FBlock, 'Used by:.*UseThing'), FBlock);
end;

procedure TDLD2b3NoSelfCallerTest.UsedByExcludesSelf;
begin
  Assert.IsFalse(TD1.M(FBlock, 'Used by:[^\r\n]*TThing\.Add\b'), FBlock);
end;

procedure TDLD2b3NoSelfCallerTest.UsedByKeepsUnitScopeRef;
begin
  Assert.IsTrue(TD1.M(FBlock, 'Used by:[^\r\n]*\bdeclaration\b'), FBlock);
end;

procedure TDLD2b3NoSelfCallerTest.NoCalledFrom;
begin
  Assert.IsFalse(TD1.M(FBlock, 'Called from:'), FBlock);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3NoSelfCallerTest);

end.
